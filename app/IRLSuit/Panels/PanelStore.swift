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
}

/// Una página web sin sonido ni permisos, que se recupera sola si iOS la cierra.
@MainActor @Observable
final class PanelPage: NSObject {
    enum State: Equatable { case empty, loading, ready, failed(String) }

    private(set) var state = State.empty
    private(set) var canGoBack = false

    @ObservationIgnored let view: WKWebView
    @ObservationIgnored private var address = ""
    @ObservationIgnored private var lastCrash = Date.distantPast
    @ObservationIgnored private var retry: Task<Void, Never>?
    @ObservationIgnored private var backWatch: NSKeyValueObservation?

    override init() {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        configuration.userContentController.addUserScript(
            WKUserScript(source: Self.silence, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        view = WKWebView(frame: .zero, configuration: configuration)
        super.init()
        view.navigationDelegate = self
        view.uiDelegate = self
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.underPageBackgroundColor = .clear
        view.allowsBackForwardNavigationGestures = true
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

    func goBack() { view.goBack() }

    func close() {
        retry?.cancel()
        view.stopLoading()
        view.loadHTMLString("", baseURL: nil)
        view.removeFromSuperview()
    }

    private func change(to new: State) {
        // Puede llamarse mientras SwiftUI dibuja; se cambia después.
        Task { @MainActor in if state != new { state = new } }
    }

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
        // Al tocar un enlace, iOS puede abrir la app de Twitch o YouTube y apagar la cámara.
        // Cargarlo desde aquí lo deja dentro del panel.
        if action.navigationType == .linkActivated, action.targetFrame?.isMainFrame == true, scheme.hasPrefix("http") {
            webView.load(action.request)
            return .cancel
        }
        return .allow
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
        if !address.isEmpty { change(to: .ready) }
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
            if !Task.isCancelled { self?.load() }
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        // iOS cierra páginas cuando falta memoria. Una vez se recarga sola; si insiste, se pregunta.
        let isRepeated = Date.now.timeIntervalSince(lastCrash) < 60
        lastCrash = .now
        if isRepeated { change(to: .failed("iOS cerró esta página por falta de memoria.")) } else { load() }
    }

    /// Las ventanas emergentes, como las de iniciar sesión, se abren en la misma página.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        webView.load(action.request)
        return nil
    }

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
