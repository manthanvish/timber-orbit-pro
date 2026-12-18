//
//  OrbitBridgeService.swift
//  Timber Orbit Pro
//
//  Implements the iOS JS Bridge (`window.Ios` / `window.jsBridge`) over `ShellBridge`
//  for Orbit Portal WebViews, keeping the standard game untouched.
//

import Foundation
import UIKit
import WebKit
#if canImport(FirebaseMessaging)
import FirebaseMessaging
#endif

extension Notification.Name {
    static let orbitBridgeEvent = Notification.Name("TimberOrbit.OrbitBridgeEvent")
    static let orbitBridgeAuthRequest = Notification.Name("TimberOrbit.OrbitBridgeAuthRequest")
}

protocol OrbitBridgeServiceDelegate: AnyObject {
    func orbitBridge(_ bridge: OrbitBridgeService, didRequestOpenExternalURL url: URL)
    func orbitBridge(_ bridge: OrbitBridgeService, didRequestOpenWebViewURL url: URL)
    func orbitBridgeDidRequestCloseWebView(_ bridge: OrbitBridgeService)
}

@MainActor
final class OrbitBridgeService: NSObject, WKScriptMessageHandler {
    static let handlerName = "ShellBridge"
    private static let installUUIDKey = "com.timberorbit.installUUID"

    weak var delegate: OrbitBridgeServiceDelegate?
    weak var webView: WKWebView?

    private let adJson: [String: String]
    private var currentFcmToken: String = ""

    init(adJson: [String: String]? = nil) {
        self.adJson = adJson ?? [:]
        super.init()
        OrbitEventTracker.shared.configure(adJson: self.adJson)
        refreshFcmToken()
    }

    // MARK: - Device & Attribution Values

    var deviceId: String {
        if let existing = UserDefaults.standard.string(forKey: Self.installUUIDKey), !existing.isEmpty {
            return existing
        }
        let created = UUID().uuidString
        UserDefaults.standard.set(created, forKey: Self.installUUIDKey)
        return created
    }

    func refreshTrackingIdentifiers() {
        OrbitEventTracker.shared.refreshAdid { [weak self] _ in
            self?.syncStateToWebView()
        }
        refreshFcmToken()
        syncStateToWebView()
    }

    private func refreshFcmToken() {
        #if canImport(FirebaseMessaging)
        Messaging.messaging().token { [weak self] token, _ in
            Task { @MainActor in
                guard let self, let token, !token.isEmpty else { return }
                self.currentFcmToken = token
                self.syncStateToWebView()
            }
        }
        #endif
    }

    // MARK: - WKUserScript Injection

    func makeUserScript() -> WKUserScript {
        let initialState = serializedBridgeState()
        let source = """
        (function() {
          window.__iosBridgeState = \(initialState);
          function post(method, args) {
            try {
              if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.\(Self.handlerName)) {
                window.webkit.messageHandlers.\(Self.handlerName).postMessage({
                  method: method,
                  args: Array.prototype.slice.call(args || [])
                });
              }
            } catch (_) {}
          }
          function resolveSyncOrCallback(value, cb) {
            if (typeof cb === "function") {
              try { cb(value); } catch (_) {}
            } else if (typeof cb === "string" && cb && typeof window[cb] === "function") {
              try { window[cb](value); } catch (_) {}
            }
            return value;
          }
          var bridge = {
            getMyDeviceId: function(cb) {
              var val = String((window.__iosBridgeState && window.__iosBridgeState.deviceId) || "");
              return resolveSyncOrCallback(val, cb);
            },
            getGoogleAdsId: function(cb) {
              var val = String((window.__iosBridgeState && window.__iosBridgeState.gaid) || "");
              return resolveSyncOrCallback(val, cb);
            },
            getAdid: function(cb) {
              var val = String((window.__iosBridgeState && window.__iosBridgeState.adid) || "");
              return resolveSyncOrCallback(val, cb);
            },
            getIdfa: function(cb) {
              var val = String((window.__iosBridgeState && window.__iosBridgeState.idfa) || "");
              return resolveSyncOrCallback(val, cb);
            },
            getFcmToken: function(cb) {
              var val = String((window.__iosBridgeState && window.__iosBridgeState.fcmToken) || "");
              if (cb) { post("getFcmToken", [typeof cb === "string" ? cb : ""]); }
              return resolveSyncOrCallback(val, cb);
            },
            openAndroid: function(url) { post("openURL", [url]); },
            openURL: function(url) { post("openURL", [url]); },
            openUrl: function(url) { post("openURL", [url]); },
            openWebView: function(url) { post("openWebView", [url]); },
            closeWebView: function() { post("closeWebView", []); },
            eventTracker: function(eventName, payload) { post("eventTracker", [eventName, payload]); },
            adjustEvent: function(eventName) { post("adjustEvent", [eventName]); },
            googleLogin: function(cb) { post("googleLogin", [typeof cb === "string" ? cb : ""]); },
            facebookLogin: function(cb) { post("facebookLogin", [typeof cb === "string" ? cb : ""]); },
            postMessage: function(key, data) { post("postMessage", [key, data]); },
            bgBiEvent: function(key, data) { post("bgBiEvent", [key, data]); },
            onEvent: function(jsonString) { post("onEvent", [jsonString]); },
            sendEventCustom: function(key, data) { post("sendEventCustom", [key, data]); },
            triggerFunction: function(data) { post("triggerFunction", [data]); }
          };
          window.Ios = bridge;
          window.jsBridge = bridge;
        })();
        """
        return WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: false)
    }

    func syncStateToWebView() {
        guard let webView else { return }
        let js = "window.__iosBridgeState = \(serializedBridgeState());"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    private func serializedBridgeState() -> String {
        let dict: [String: String] = [
            "deviceId": deviceId,
            "gaid": "",
            "adid": OrbitEventTracker.shared.currentAdid,
            "idfa": OrbitTelemetryService.shared.currentIDFA(),
            "fcmToken": currentFcmToken
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: dict),
              let json = String(data: data, encoding: .utf8) else {
            return "{\"deviceId\":\"\",\"gaid\":\"\",\"adid\":\"\",\"idfa\":\"\",\"fcmToken\":\"\"}"
        }
        return json
    }

    private func invokeCallback(_ callbackName: String?, with stringValue: String) {
        guard let webView,
              let name = callbackName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty,
              let escapedData = try? JSONSerialization.data(withJSONObject: [stringValue]),
              let escapedArray = String(data: escapedData, encoding: .utf8) else {
            return
        }
        let js = """
        (function() {
          var args = \(escapedArray);
          if (typeof window[\(jsonLiteral(name))] === "function") {
            window[\(jsonLiteral(name))](args[0]);
          }
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    private func jsonLiteral(_ value: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]),
              let arr = String(data: data, encoding: .utf8),
              arr.count >= 2 else {
            return "\"\""
        }
        return String(arr.dropFirst().dropLast())
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == Self.handlerName,
              let body = message.body as? [String: Any] else {
            return
        }
        let method = (body["method"] as? String) ?? (body["action"] as? String) ?? ""
        let args = body["args"] as? [Any] ?? []

        switch method {
        case "openURL", "openUrl", "openAndroid":
            if let raw = args.first as? String, let url = validatedWebURL(raw) {
                delegate?.orbitBridge(self, didRequestOpenExternalURL: url)
            }
        case "openWebView":
            if let raw = args.first as? String, let url = validatedWebURL(raw) {
                delegate?.orbitBridge(self, didRequestOpenWebViewURL: url)
            }
        case "closeWebView":
            delegate?.orbitBridgeDidRequestCloseWebView(self)
        case "getFcmToken":
            let cb = (args.first as? String) ?? (body["callback"] as? String)
            invokeCallback(cb, with: currentFcmToken)
        case "googleLogin", "facebookLogin":
            let cb = (args.first as? String) ?? (body["callback"] as? String)
            NotificationCenter.default.post(
                name: .orbitBridgeAuthRequest,
                object: self,
                userInfo: ["provider": method, "callback": cb ?? ""]
            )
        case "eventTracker":
            let eventName = (args.first as? String) ?? (body["eventName"] as? String) ?? ""
            let payload = args.count > 1 ? args[1] : body["parameters"]
            handleEventTracker(eventName: eventName, rawPayload: payload)
        case "adjustEvent":
            let eventName = (args.first as? String) ?? (body["eventName"] as? String) ?? ""
            OrbitEventTracker.shared.trackAdjustOnly(eventName: eventName)
        case "postMessage":
            let key = (args.first as? String) ?? ""
            let data = args.count > 1 ? args[1] : nil
            handleKeyedBridgeMessage(key: key, data: data)
        case "sendEventCustom":
            let key = (args.first as? String) ?? ""
            let data = args.count > 1 ? args[1] : nil
            handleSendEventCustom(key: key, data: data)
        case "bgBiEvent":
            let key = (args.first as? String) ?? ""
            let data = args.count > 1 ? args[1] : nil
            handleEventTracker(eventName: key, rawPayload: data)
        case "onEvent":
            if let jsonString = args.first as? String, let parsed = parseJSONDictionary(jsonString) {
                let name = (parsed["eventName"] as? String) ?? (parsed["event"] as? String) ?? (parsed["key"] as? String) ?? ""
                handleEventTracker(eventName: name, rawPayload: parsed)
            }
        case "triggerFunction":
            if let data = args.first {
                handleTriggerFunction(data)
            }
        default:
            break
        }
    }

    // MARK: - Event & URL Dispatch

    private func handleEventTracker(eventName: String, rawPayload: Any?) {
        let trimmedName = eventName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }

        let payload = parsePayloadObject(rawPayload) ?? [:]
        if trimmedName == "downloadApp",
           let rawURL = (payload["url"] as? String) ?? (payload["downloadUrl"] as? String),
           let url = validatedWebURL(rawURL) {
            delegate?.orbitBridge(self, didRequestOpenExternalURL: url)
        }

        let revenue = extractRevenue(from: payload)
        let currency = extractCurrency(from: payload)
        let dedupeKey = extractDedupeKey(from: payload)

        OrbitEventTracker.shared.trackMarketingEvent(
            eventName: trimmedName,
            payload: payload,
            revenue: revenue,
            currency: currency,
            dedupeKey: dedupeKey
        )

        NotificationCenter.default.post(
            name: .orbitBridgeEvent,
            object: self,
            userInfo: [
                "eventName": trimmedName,
                "payload": payload,
                "revenue": revenue as Any,
                "currency": currency
            ]
        )
    }

    private func handleKeyedBridgeMessage(key: String, data: Any?) {
        let normalized = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized.caseInsensitiveCompare("openWindow") == .orderedSame ||
           normalized.caseInsensitiveCompare("depositurl") == .orderedSame {
            if let url = extractURL(from: data) {
                delegate?.orbitBridge(self, didRequestOpenExternalURL: url)
            }
            return
        }
        handleEventTracker(eventName: normalized, rawPayload: data)
    }

    private func handleSendEventCustom(key: String, data: Any?) {
        let normalized = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized.caseInsensitiveCompare("openUrl") == .orderedSame,
           let raw = data as? String,
           let url = validatedWebURL(raw) {
            delegate?.orbitBridge(self, didRequestOpenExternalURL: url)
            return
        }
        handleKeyedBridgeMessage(key: normalized, data: data)
    }

    private func handleTriggerFunction(_ data: Any) {
        let dict = parsePayloadObject(data) ?? [:]
        let type = ((dict["type"] as? String) ?? (dict["action"] as? String) ?? "").uppercased()
        if type == "EXTERNAL" || type == "OPENWINDOW" {
            if let url = extractURL(from: dict) {
                delegate?.orbitBridge(self, didRequestOpenExternalURL: url)
            }
            return
        }
        if let eventName = (dict["eventName"] as? String) ?? (dict["event"] as? String) {
            handleEventTracker(eventName: eventName, rawPayload: dict)
        }
    }

    // MARK: - Parsing Helpers

    private var defaultCurrency: String {
        let configured = adJson["currency"]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return configured.isEmpty ? "USD" : configured
    }

    private func extractRevenue(from payload: [String: Any]) -> Double? {
        for key in ["af_revenue", "revenue", "value", "amount", "money"] {
            if let num = payload[key] as? NSNumber {
                return num.doubleValue
            }
            if let str = payload[key] as? String, let val = Double(str.trimmingCharacters(in: .whitespacesAndNewlines)) {
                return val
            }
        }
        return nil
    }

    private func extractCurrency(from payload: [String: Any]) -> String {
        for key in ["currency", "af_currency"] {
            if let str = payload[key] as? String {
                let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
            }
        }
        return defaultCurrency
    }

    private func extractDedupeKey(from payload: [String: Any]) -> String? {
        for key in ["orderId", "transactionId", "txId", "eventId"] {
            if let str = payload[key] as? String, !str.isEmpty { return str }
            if let num = payload[key] as? NSNumber { return num.stringValue }
        }
        return nil
    }

    private func parsePayloadObject(_ raw: Any?) -> [String: Any]? {
        if let dict = raw as? [String: Any] {
            return dict
        }
        if let str = raw as? String {
            return parseJSONDictionary(str)
        }
        return nil
    }

    private func parseJSONDictionary(_ text: String) -> [String: Any]? {
        guard let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        return obj
    }

    private func extractURL(from data: Any?) -> URL? {
        if let str = data as? String {
            if let direct = validatedWebURL(str) { return direct }
            if let dict = parseJSONDictionary(str) { return extractURL(from: dict) }
            return nil
        }
        if let dict = data as? [String: Any] {
            for key in ["url", "link", "href", "targetUrl", "depositUrl"] {
                if let str = dict[key] as? String, let url = validatedWebURL(str) {
                    return url
                }
            }
        }
        return nil
    }

    private func validatedWebURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              !trimmed.lowercased().contains("file:///"),
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            return nil
        }
        return url
    }
}
