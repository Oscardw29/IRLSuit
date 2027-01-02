import Foundation
import IRLSuitCore
import Observation
import UIKit
import WebKit

/// Guarda vivas las páginas de los paneles mientras la transmisión está abierta:
/// cambiar de pestaña, de globo a pantalla dividida o girar no las recarga.
@MainActor
final class PanelStore {
    private var pages: [UUID: PanelPage] = [:]

    func page(for panel: Panel) -> PanelPage {
        let page = pages[panel.id] ?? PanelPage()
        pages[panel.id] = page
        page.show(panel)
        return page
    }

    /// Cierra las páginas de los paneles que ya no están.
    func keep(only panels: [Panel]) {
        let ids = Set(panels.map(\.id))
        for id in pages.keys where !ids.contains(id) { pages.removeValue(forKey: id)?.close() }
    }

    func closeAll() { keep(only: []) }

    /// Con poca memoria, iOS cierra la app entera: mejor soltar las páginas que no se ven.
    func release(except visible: [UUID]) {
        for id in pages.keys where !visible.contains(id) { pages.removeValue(forKey: id)?.close() }
    }
}

/// Una página web sin sonido ni permisos, que se recupera sola si iOS la cierra.
@MainActor @Observable
final class PanelPage: NSObject {
    enum State: Equatable { case empty, loading, ready, failed(String) }

    private(set) var state = State.empty
    private(set) var canGoBack = false
    /// Enlace abierto encima. La página de debajo sigue viva, así el chat no se pierde.
    private(set) var link: PanelPage?

    @ObservationIgnored let view: WKWebView
    @ObservationIgnored private var address = ""
    @ObservationIgnored private let isLink: Bool
    @ObservationIgnored private var onClose: (() -> Void)?
    @ObservationIgnored private var offsetWatch: NSKeyValueObservation?
    @ObservationIgnored private var lastCrash = Date.distantPast
    @ObservationIgnored private var retry: Task<Void, Never>?
    @ObservationIgnored private var backWatch: NSKeyValueObservation?

    /// - Parameter popup: configuración que entrega la propia página al abrir una ventana, como la de iniciar sesión.
    init(popup: WKWebViewConfiguration? = nil, isLink: Bool = false) {
        self.isLink = isLink
        let configuration = popup ?? WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        if popup == nil {
            configuration.userContentController.addUserScript(
                WKUserScript(source: Self.silence, injectionTime: .atDocumentStart, forMainFrameOnly: false))
            configuration.userContentController.addUserScript(
                WKUserScript(source: Self.noZoomOnFocus, injectionTime: .atDocumentEnd, forMainFrameOnly: false))
        }
        view = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        view.navigationDelegate = self
        view.uiDelegate = self
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.underPageBackgroundColor = .clear
        view.allowsBackForwardNavigationGestures = true
        // El panel ya se acomoda sobre el teclado. Si la página además se sube sola, deja un hueco negro.
        for name in [UIResponder.keyboardWillShowNotification, UIResponder.keyboardDidShowNotification, UIResponder.keyboardWillHideNotification,
                     UIResponder.keyboardWillChangeFrameNotification, UIResponder.keyboardDidChangeFrameNotification] {
            NotificationCenter.default.removeObserver(view, name: name, object: nil)
        }
        view.scrollView.contentInsetAdjustmentBehavior = .never
        offsetWatch = view.scrollView.observe(\.contentOffset, options: .new) { scroll, _ in
            MainActor.assumeIsolated {
                let end = max(scroll.contentSize.height - scroll.bounds.height, 0)
                // Nunca más allá del final de la página, salvo mientras el dedo la estira.
                if !scroll.isTracking, !scroll.isDecelerating, scroll.contentOffset.y > end + 1 { scroll.contentOffset.y = end }
            }
        }
        backWatch = view.observe(\.canGoBack, options: .new) { [weak self] view, _ in
            Task { @MainActor in if self?.canGoBack != view.canGoBack { self?.canGoBack = view.canGoBack } }
        }
    }

    func show(_ panel: Panel) {
        if view.pageZoom != panel.zoom { view.pageZoom = panel.zoom }
        guard panel.url != address else { return }
        address = panel.url
        load()
    }

    func load() {
        retry?.cancel()
        if isLink {
            change(to: .loading)
            view.reload()
            return
        }
        guard !address.isEmpty else { return change(to: .empty) }
        if let sample = Demo.page(address) {
            change(to: .loading)
            view.loadHTMLString(sample, baseURL: URL(string: "https://ejemplo.test/"))
            return
        }
        guard let url = PanelLink.normalize(address) else { return change(to: .failed("Este enlace no es una página web.")) }
        change(to: .loading)
        view.load(URLRequest(url: url))
    }

    /// Retrocede, o cierra el enlace que se abrió encima.
    func goBack() {
        if let link { link.canGoBack ? link.view.goBack() : closeLink() } else { view.goBack() }
    }

    var showsBack: Bool { link != nil || canGoBack }

    func closeLink() {
        // Si se inició sesión en el mismo sitio, la página de debajo tiene que enterarse.
        let isSameSite = link?.view.url?.host() != nil && link?.view.url?.host() == view.url?.host()
        link?.close()
        link = nil
        if isSameSite { view.reload() }
    }

    private func openLink(_ request: URLRequest) {
        let page = PanelPage(isLink: true)
        show(page)
        page.view.load(request)
    }

    private func show(_ page: PanelPage) {
        link?.close()
        page.state = .loading
        page.onClose = { [weak self] in self?.closeLink() }
        link = page
    }

    func close() {
        link?.close()
        retry?.cancel()
        view.stopLoading()
        view.loadHTMLString("", baseURL: nil)
        view.removeFromSuperview()
    }

    private func change(to new: State) {
        // Puede llamarse mientras SwiftUI dibuja; se cambia después.
        Task { @MainActor in if state != new { state = new } }
    }

    /// iOS acerca la página al escribir en campos de letra pequeña, y después no la devuelve.
    private static let noZoomOnFocus = """
    (() => {
      const style = document.createElement('style');
      style.textContent = 'input,textarea,select{font-size:max(16px,1em)!important}';
      document.head?.append(style);
    })();
    """

    /// El altavoz entraría por el micrófono, y abrir audio podría quitárselo a la transmisión.
    private static let silence = """
    (() => {
      const media = HTMLMediaElement.prototype, play = media.play;
      const muted = Object.getOwnPropertyDescriptor(media, 'muted');
      Object.defineProperty(media, 'muted', { configurable: true, get() { return muted.get.call(this); }, set() { muted.set.call(this, true); } });
      media.play = function () { this.muted = true; return play.apply(this, arguments); };
      for (const type of ['play', 'loadedmetadata'])
        document.addEventListener(type, event => { if (event.target instanceof HTMLMediaElement) event.target.muted = true; }, true);
      for (const name of ['AudioContext', 'webkitAudioContext']) {
        const Original = window[name];
        if (!Original) continue;
        window[name] = class extends Original {
          constructor(...options) { super(...options); super.suspend().catch(() => {}); }
          resume() { return Promise.resolve(); }
        };
      }
      if (window.speechSynthesis) window.speechSynthesis.speak = () => {};
    })();
    """
}

extension PanelPage: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        let scheme = action.request.url?.scheme?.lowercased() ?? ""
        guard ["https", "http", "about", "blob", "data"].contains(scheme) else { return .cancel }
        guard scheme.hasPrefix("http"), action.targetFrame?.isMainFrame != false else { return .allow }
        // Tocar un enlace puede abrir la app de YouTube o Twitch, y iOS apagaría la cámara.
        // Se cargan desde aquí, encima del chat, también los que piden una pestaña nueva.
        if action.navigationType == .linkActivated {
            if isLink { webView.load(action.request) } else { openLink(action.request) }
            return .cancel
        }
        // Permitir sin buscar una app para el enlace: es «permitir» más dos, y cubre los que se abren con código.
        return WKNavigationActionPolicy(rawValue: WKNavigationActionPolicy.allow.rawValue + 2) ?? .allow
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
        if !address.isEmpty || isLink { change(to: .ready) }
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation?, withError error: Error) { failed(error) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation?, withError error: Error) { failed(error) }

    private func failed(_ error: Error) {
        let error = error as NSError
        // Cancelar una carga para empezar otra no es un fallo.
        if error.domain == NSURLErrorDomain, error.code == NSURLErrorCancelled { return }
        if error.domain == "WebKitErrorDomain", error.code == 102 { return }
        change(to: .failed(error.code == NSURLErrorNotConnectedToInternet ? "No hay conexión a internet." : "No se pudo abrir esta página."))
        // En la calle la señal va y viene: se reintenta sin que nadie toque nada.
        retry?.cancel()
        retry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled, let self else { return }
            if isLink { view.reload() } else { load() }
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // iOS cierra páginas cuando falta memoria. Una vez se recarga sola; si insiste, se pregunta.
        let isRepeated = Date.now.timeIntervalSince(lastCrash) < 60
        lastCrash = .now
        if isRepeated { change(to: .failed("iOS cerró esta página por falta de memoria.")) } else { load() }
    }

    /// Las ventanas emergentes, como las de iniciar sesión, se abren encima del panel.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        let page = PanelPage(popup: configuration, isLink: true)
        show(page)
        return page.view
    }

    func webViewDidClose(_ webView: WKWebView) { onClose?() }

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType, decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void) {
        decisionHandler(.deny)
    }

    /// Preguntas de la página, como confirmar antes de banear a alguien.
    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor (Bool) -> Void) {
        ask(webView, message, [("Cancelar", false), ("Aceptar", true)], completionHandler, otherwise: false)
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping @MainActor () -> Void) {
        ask(webView, message, [("Aceptar", true)], { _ in completionHandler() }, otherwise: true)
    }

    private func ask(_ view: WKWebView, _ message: String, _ answers: [(String, Bool)], _ reply: @escaping @MainActor (Bool) -> Void, otherwise: Bool) {
        var top = view.window?.rootViewController
        while let next = top?.presentedViewController { top = next }
        // WebKit cierra la app si no se le contesta.
        guard let top, !top.isBeingDismissed else { return reply(otherwise) }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        for (title, value) in answers { alert.addAction(UIAlertAction(title: title, style: value ? .default : .cancel) { _ in reply(value) }) }
        top.present(alert, animated: true)
    }
}
