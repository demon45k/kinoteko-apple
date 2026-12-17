import SwiftUI
import WebKit

struct KinotekoPortalWebView: UIViewRepresentable {
    let reloadTrigger: UUID
    let onLoadingChanged: (Bool) -> Void
    let onError: (Bool) -> Void
    let onNativePlay: (PlaybackRequest) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onLoadingChanged: onLoadingChanged,
            onError: onError,
            onNativePlay: onNativePlay
        )
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.allowsPictureInPictureMediaPlayback = true
        config.allowsAirPlayForMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let prefs = WKWebpagePreferences()
        prefs.allowsContentJavaScript = true
        config.defaultWebpagePreferences = prefs

        let controller = WKUserContentController()
        controller.add(context.coordinator, name: "kinotekoNative")

        // Inject lightweight native helper script:
        // 1) Signals to hybrid_plugin.js that we are running inside Kinoteko iOS native app
        // 2) Allows optional native AVPlayer playback via window.KinotekoIOS.play(url, title)
        let bridgeJS = """
        (function() {
          window.KinotekoIOS = {
            version: '1.0.0',
            play: function(url, title, resumeKey) {
              try {
                window.webkit.messageHandlers.kinotekoNative.postMessage({
                  action: 'play',
                  url: String(url || ''),
                  title: String(title || 'Kinoteko'),
                  resumeKey: resumeKey ? String(resumeKey) : ''
                });
              } catch (e) {}
            }
          };
          document.documentElement.style.backgroundColor = '#09090c';
        })();
        """
        let userScript = WKUserScript(source: bridgeJS, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        controller.addUserScript(userScript)
        config.userContentController = controller

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 9/255, green: 9/255, blue: 12/255, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        webView.allowsBackForwardNavigationGestures = false

        // Left-edge swipe triggers Lampa.Controller.back() just like Kinoteko.apk
        let swipeBack = UIScreenEdgePanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleSwipeBack(_:)))
        swipeBack.edges = .left
        webView.addGestureRecognizer(swipeBack)

        context.coordinator.webView = webView
        context.coordinator.lastReloadTrigger = reloadTrigger
        webView.load(URLRequest(url: KinotekoConfig.portalURL, cachePolicy: .useProtocolCachePolicy, timeoutInterval: 30))
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if context.coordinator.lastReloadTrigger != reloadTrigger {
            context.coordinator.lastReloadTrigger = reloadTrigger
            uiView.load(URLRequest(url: KinotekoConfig.portalURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30))
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        let onLoadingChanged: (Bool) -> Void
        let onError: (Bool) -> Void
        let onNativePlay: (PlaybackRequest) -> Void
        weak var webView: WKWebView?
        var lastReloadTrigger: UUID = UUID()
        private var initialLoadDone = false

        init(
            onLoadingChanged: @escaping (Bool) -> Void,
            onError: @escaping (Bool) -> Void,
            onNativePlay: @escaping (PlaybackRequest) -> Void
        ) {
            self.onLoadingChanged = onLoadingChanged
            self.onError = onError
            self.onNativePlay = onNativePlay
        }

        @objc func handleSwipeBack(_ gesture: UIScreenEdgePanGestureRecognizer) {
            guard gesture.state == .recognized else { return }
            let js = """
            (function(){
              try {
                if (window.Lampa && Lampa.Controller) {
                  Lampa.Controller.back();
                  return true;
                }
              } catch(e) {}
              return false;
            })();
            """
            webView?.evaluateJavaScript(js, completionHandler: nil)
        }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "kinotekoNative",
                  let body = message.body as? [String: Any],
                  let action = body["action"] as? String else { return }

            if action == "play", let rawURL = body["url"] as? String,
               let playURL = KinotekoConfig.playableURL(from: rawURL) {
                let title = (body["title"] as? String) ?? "Kinoteko"
                let resumeKey = (body["resumeKey"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                // Sync WKWebView cookies to shared HTTPCookieStorage before AVPlayer starts
                webView?.configuration.websiteDataStore.httpCookieStore.getAllCookies { cookies in
                    for c in cookies { HTTPCookieStorage.shared.setCookie(c) }
                    DispatchQueue.main.async {
                        self.onNativePlay(PlaybackRequest(title: title, url: playURL, resumeKey: resumeKey))
                    }
                }
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            if !initialLoadDone {
                initialLoadDone = true
                DispatchQueue.main.async {
                    self.onError(false)
                    self.onLoadingChanged(false)
                }
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            let nsErr = error as NSError
            if nsErr.code == NSURLErrorCancelled { return }
            DispatchQueue.main.async {
                self.onLoadingChanged(false)
                self.onError(true)
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            let scheme = (url.scheme ?? "").lowercased()
            // Open Telegram (@Kinoteko_Bot) or external players (vlc://, infuse://) in native apps
            if scheme == "tg" || scheme == "vlc" || scheme == "vlc-x-callback" || scheme == "infuse" || url.host == "t.me" {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                if url.host == "t.me" || (url.scheme ?? "") == "tg" {
                    UIApplication.shared.open(url)
                } else {
                    webView.load(navigationAction.request)
                }
            }
            return nil
        }
    }
}
