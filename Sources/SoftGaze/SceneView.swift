import AppKit
import WebKit

/// A web view showing one scene. It reports once when the scene has loaded or failed.
final class SceneView: WKWebView, WKNavigationDelegate {
    var onLoaded: ((_ error: String?) -> Void)?

    fileprivate func finish(_ error: String?) {
        onLoaded?(error)
        onLoaded = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        finish(nil)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        finish(error.localizedDescription)
    }

    func webView(
        _ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error
    ) {
        finish(error.localizedDescription)
    }
}

/// The seed lets every display show the same variation of a scene.
@MainActor func makeSceneView(frame: NSRect, scenesDir: URL, seed: UInt32) -> SceneView {
    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = .nonPersistent()
    configuration.userContentController.addUserScript(WKUserScript(
        source: "window.softGaze = { seed: \(seed) };",
        injectionTime: .atDocumentStart, forMainFrameOnly: true))
    let view = SceneView(frame: frame, configuration: configuration)
    view.underPageBackgroundColor = .black
    view.navigationDelegate = view
    return view
}

/// Loads a scene with the network blocked. If it can't be blocked, nothing loads.
@MainActor func loadScene(_ name: String, in view: SceneView, scenesDir: URL) {
    let file = scenesDir.appending(path: "\(name).html")
    guard FileManager.default.fileExists(atPath: file.path) else {
        view.finish("no scene at \(file.path)")
        return
    }
    let rules = """
        [{"trigger": {"url-filter": "^https?://"}, "action": {"type": "block"}},
         {"trigger": {"url-filter": "^wss?://"}, "action": {"type": "block"}}]
        """
    WKContentRuleListStore.default().compileContentRuleList(
        forIdentifier: "no-network", encodedContentRuleList: rules
    ) { list, error in
        guard let list else {
            view.finish("couldn't block the network: \(error?.localizedDescription ?? "unknown error")")
            return
        }
        view.configuration.userContentController.add(list)
        view.loadFileURL(file, allowingReadAccessTo: scenesDir)
    }
}

/// The scenes folder of the repo the app was built from, or ./scenes when run from a terminal.
func builtInScenesDir() -> String {
    Bundle.main.object(forInfoDictionaryKey: "SoftGazeScenesDir") as? String
        ?? FileManager.default.currentDirectoryPath + "/scenes"
}
