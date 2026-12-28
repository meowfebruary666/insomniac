import AVFoundation
import UIKit
import WebKit

/// Drives players.html, which holds YouTube's and SoundCloud's own players.
@MainActor
final class Engine: NSObject {
    enum Event { case playing, paused, blocked, time(Double, Double?), ended, refused, failed(String) }

    var onEvent: (Event) -> Void = { _ in }
    let web: WKWebView
    private var number = 0
    private var loaded = false
    private var waiting: [() -> Void] = []

    override init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        // Songs start after the embedded player has loaded, too late to count as part of the tap.
        config.mediaTypesRequiringUserActionForPlayback = []
        web = WKWebView(frame: CGRect(x: 0, y: 0, width: 200, height: 200), configuration: config)
        super.init()
        config.userContentController.add(Weak(self), name: "player")
        web.navigationDelegate = self
        web.uiDelegate = self
        web.scrollView.isScrollEnabled = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.isOpaque = false
        web.backgroundColor = .black
        open()
    }

    private func open() {
        loaded = false
        let page = Bundle.main.url(forResource: "players", withExtension: "html").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        // YouTube asks an app to identify itself with its bundle ID as the address of the page.
        let home = "https://\((Bundle.main.bundleIdentifier ?? "app.insomniac.player").lowercased())"
        web.loadHTMLString(page, baseURL: URL(string: home))
    }

    func load(_ track: Track) {
        number += 1
        try? AVAudioSession.sharedInstance().setCategory(.playback)
        try? AVAudioSession.sharedInstance().setActive(true)
        call("players.load(n, source, ref)", ["n": number, "source": track.source.rawValue, "ref": track.ref])
    }
    func warm(_ track: Track) { call("players.warm(source, ref)", ["source": track.source.rawValue, "ref": track.ref]) }
    func play() { call("players.play()") }
    func pause() { call("players.pause()") }
    func seek(_ seconds: Double) { call("players.seek(s)", ["s": seconds]) }

    /// Values travel as arguments, never as part of the script.
    private func call(_ script: String, _ arguments: [String: Any] = [:]) {
        let run = { [weak self] in
            guard let self else { return }
            web.callAsyncJavaScript(script, arguments: arguments, in: nil, in: .page, completionHandler: nil)
        }
        if loaded { run() } else { waiting.append(run) }
    }

    fileprivate func receive(_ body: Any) {
        guard let body = body as? [String: Any], body["n"] as? Int == number else { return }
        if let why = body["failed"] as? String { onEvent(.failed(why)) }
        else if body["refused"] != nil { onEvent(.refused) }
        else if body["ended"] != nil { onEvent(.ended) }
        else if body["blocked"] != nil { onEvent(.blocked) }
        else if let state = body["state"] as? String { onEvent(state == "playing" ? .playing : .paused) }
        else if let time = body["time"] as? Double { onEvent(.time(time, body["duration"] as? Double)) }
    }

    /// The web view keeps its message handler alive, so it must not hold the engine itself.
    private final class Weak: NSObject, WKScriptMessageHandler {
        weak var engine: Engine?
        init(_ engine: Engine) { self.engine = engine }
        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame else { return }
            engine?.receive(message.body)
        }
    }
}

extension Engine: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loaded = true
        waiting.forEach { $0() }
        waiting = []
    }
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        guard action.targetFrame?.isMainFrame == true, action.navigationType == .linkActivated else { return decisionHandler(.allow) }
        leave(action.request.url)
        decisionHandler(.cancel)
    }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        leave(action.request.url)
        return nil
    }
    private func leave(_ url: URL?) {
        if let url, url.scheme == "https" { UIApplication.shared.open(url) }
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        open()
        onEvent(.failed("stopped, the player had to restart"))
    }
}
