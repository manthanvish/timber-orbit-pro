//
//  OrbitSignalStore.swift
//  Timber Orbit Pro
//
//  Stores Adjust attribution fields and delivers them to H5 via `window.onAdjustAttribution(data)`.
//  Omits `clickLabel` unless actually present in the attribution response.
//

import Foundation
import WebKit

struct OrbitSignalPayload: Equatable {
    let network: String
    let campaign: String
    let adgroup: String
    let creative: String
    let clickLabel: String?

    func toDictionary() -> [String: String] {
        var dict: [String: String] = [
            "network": network,
            "campaign": campaign,
            "adgroup": adgroup,
            "creative": creative
        ]
        if let clickLabel = clickLabel?.trimmingCharacters(in: .whitespacesAndNewlines),
           !clickLabel.isEmpty {
            dict["clickLabel"] = clickLabel
        }
        return dict
    }

    func toJSONString() -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: toDictionary()),
              let json = String(data: data, encoding: .utf8) else {
            return nil
        }
        return json
    }
}

@MainActor
final class OrbitSignalStore {
    static let shared = OrbitSignalStore()

    private(set) var latestSignal: OrbitSignalPayload?
    private weak var activeWebView: WKWebView?

    private init() {}

    func attach(webView: WKWebView) {
        activeWebView = webView
        dispatchSignalIfAvailable()
    }

    func updateSignal(_ signal: OrbitSignalPayload) {
        latestSignal = signal
        dispatchSignalIfAvailable()
    }

    func dispatchSignalIfAvailable() {
        guard let webView = activeWebView,
              let json = latestSignal?.toJSONString() else {
            return
        }
        let js = """
        (function() {
          if (typeof window.onAdjustAttribution === "function") {
            window.onAdjustAttribution(\(json));
          }
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }
}
