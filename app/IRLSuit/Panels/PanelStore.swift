import Foundation
import IRLSuitCore
import Observation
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
    }

    func show(_ panel: Panel) {
        if view.pageZoom != panel.zoom { view.pageZoom = panel.zoom }
        guard panel.url != address else { return }
        address = panel.url
        load()
    }

    func load() {
        guard !address.isEmpty else { return change(to: .empty) }
        if let sample = Demo.page(address) {
            change(to: .loading)
            view.loadHTMLString(sample, baseURL: nil)
            return
        }
        guard let url = PanelLink.normalize(address) else { return change(to: .failed("Este enlace no es una página web.")) }
        change(to: .loading)
        view.load(URLRequest(url: url))
    }

    func goBack() { view.goBack() }

    func close() {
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
      const hush = element => { try { element.muted = true; element.volume = 0; } catch {} };
      media.play = function () { hush(this); return play.apply(this, arguments); };
      for (const type of ['play', 'volumechange', 'loadedmetadata'])
        document.addEventListener(type, event => { if (event.target instanceof HTMLMediaElement && !event.target.muted) hush(event.target); }, true);
      for (const name of ['AudioContext', 'webkitAudioContext']) {
        const context = window[name];
        if (context) context.prototype.resume = () => Promise.resolve();
      }
      if (window.speechSynthesis) window.speechSynthesis.speak = () => {};
    })();
    """
}

extension PanelPage: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        let scheme = action.request.url?.scheme?.lowercased() ?? ""
        return ["https", "http", "about", "blob", "data"].contains(scheme) ? .allow : .cancel
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation?) {
        canGoBack = webView.canGoBack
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

    func webView(_ webView: WKWebView, decideMediaCapturePermissionsFor origin: WKSecurityOrigin, initiatedBy frame: WKFrameInfo, type: WKMediaCaptureType) async -> WKPermissionDecision {
        .deny
    }
}
