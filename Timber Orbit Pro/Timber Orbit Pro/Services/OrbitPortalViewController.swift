//
//  OrbitPortalViewController.swift
//  Timber Orbit Pro
//
//  Full-screen WKWebView container for the Orbit Portal with `window.Ios` JS bridge.
//  Only presented when the backend enables `orbitMode == "portal"`.
//

import UIKit
import WebKit

@MainActor
final class OrbitPortalViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, OrbitBridgeServiceDelegate {
    private let initialURL: URL
    private let bridge: OrbitBridgeService
    private var webView: WKWebView!

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }

    init(url: URL, adJson: [String: String]? = nil) {
        self.initialURL = url
        self.bridge = OrbitBridgeService(adJson: adJson)
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: OrbitBridgeService.handlerName)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        let userContentController = WKUserContentController()
        userContentController.addUserScript(bridge.makeUserScript())
        userContentController.add(bridge, name: OrbitBridgeService.handlerName)

        let config = WKWebViewConfiguration()
        config.userContentController = userContentController
        config.allowsInlineMediaPlayback = true
        config.defaultWebpagePreferences.allowsContentJavaScript = true

        let wv = WKWebView(frame: .zero, configuration: config)
        wv.translatesAutoresizingMaskIntoConstraints = false
        wv.navigationDelegate = self
        wv.uiDelegate = self
        wv.allowsBackForwardNavigationGestures = true
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        view.addSubview(wv)

        NSLayoutConstraint.activate([
            wv.topAnchor.constraint(equalTo: view.topAnchor),
            wv.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            wv.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            wv.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        self.webView = wv
        bridge.webView = wv
        bridge.delegate = self
        OrbitSignalStore.shared.attach(webView: wv)

        wv.load(URLRequest(url: initialURL))
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        OrbitTelemetryService.shared.requestPermissionIfNeeded { [weak self] _ in
            self?.bridge.refreshTrackingIdentifiers()
        }
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        bridge.syncStateToWebView()
        OrbitSignalStore.shared.dispatchSignalIfAvailable()
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url,
              let scheme = url.scheme?.lowercased() else {
            decisionHandler(.allow)
            return
        }
        if scheme != "http" && scheme != "https" && scheme != "about" {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    // MARK: - WKUIDelegate

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }

    // MARK: - OrbitBridgeServiceDelegate

    func orbitBridge(_ bridge: OrbitBridgeService, didRequestOpenExternalURL url: URL) {
        UIApplication.shared.open(url)
    }

    func orbitBridge(_ bridge: OrbitBridgeService, didRequestOpenWebViewURL url: URL) {
        let child = OrbitPortalViewController(url: url)
        present(child, animated: true)
    }

    func orbitBridgeDidRequestCloseWebView(_ bridge: OrbitBridgeService) {
        dismiss(animated: true)
    }
}
