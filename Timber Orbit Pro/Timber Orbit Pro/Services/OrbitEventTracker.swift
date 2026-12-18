//
//  OrbitEventTracker.swift
//  Timber Orbit Pro
//
//  Manages Adjust SDK initialization from `ad_json.ad_key`, ADID retrieval,
//  attribution callbacks, and deduplicated event tracking (Adjust + AppsFlyer).
//

import Foundation
#if canImport(AdjustSdk)
import AdjustSdk
#endif
#if canImport(AppsFlyerLib)
import AppsFlyerLib
#endif

@MainActor
final class OrbitEventTracker: NSObject {
    static let shared = OrbitEventTracker()

    private static let cachedAdidKey = "com.timberorbit.adjustAdid"

    private(set) var currentAdid: String
    private var adJson: [String: String] = [:]
    private var initializedAppToken: String?
    private var recentEventKeys: Set<String> = []

    private override init() {
        self.currentAdid = UserDefaults.standard.string(forKey: Self.cachedAdidKey) ?? ""
        super.init()
    }

    func configure(adJson: [String: String]?) {
        self.adJson = adJson ?? [:]
        #if canImport(AdjustSdk)
        guard let appToken = self.adJson["ad_key"]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !appToken.isEmpty,
              initializedAppToken != appToken else {
            return
        }
        initializedAppToken = appToken
        let config = ADJConfig(appToken: appToken, environment: ADJEnvironmentProduction)
        config?.delegate = self
        Adjust.initSdk(config)
        refreshAdid()
        #endif
    }

    func refreshAdid(completion: (@MainActor (String) -> Void)? = nil) {
        #if canImport(AdjustSdk)
        Adjust.adid { [weak self] adid in
            Task { @MainActor in
                guard let self else { return }
                if let adid, !adid.isEmpty {
                    self.currentAdid = adid
                    UserDefaults.standard.set(adid, forKey: Self.cachedAdidKey)
                }
                completion?(self.currentAdid)
            }
        }
        #else
        completion?(currentAdid)
        #endif
    }

    func trackAdjustOnly(eventName: String, dedupeKey: String? = nil) {
        let trimmed = eventName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, shouldTrack(eventName: trimmed, dedupeKey: dedupeKey) else { return }

        #if canImport(AdjustSdk)
        guard let token = adJson[trimmed]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !token.isEmpty,
              let event = ADJEvent(eventToken: token) else {
            return
        }
        Adjust.trackEvent(event)
        #endif
    }

    func trackMarketingEvent(
        eventName: String,
        payload: [String: Any],
        revenue: Double?,
        currency: String,
        dedupeKey: String? = nil
    ) {
        let trimmed = eventName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, shouldTrack(eventName: trimmed, dedupeKey: dedupeKey) else { return }

        #if canImport(AdjustSdk)
        if let token = adJson[trimmed]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !token.isEmpty,
           let event = ADJEvent(eventToken: token) {
            if let revenue {
                event.setRevenue(revenue, currency: currency)
            }
            Adjust.trackEvent(event)
        }
        #endif

        #if canImport(AppsFlyerLib)
        var afValues = payload
        if let revenue {
            afValues[AFEventParamRevenue] = revenue
            afValues[AFEventParamCurrency] = currency
        }
        AppsFlyerLib.shared().logEvent(trimmed, withValues: afValues)
        #else
        _ = (payload, revenue, currency)
        #endif
    }

    private func shouldTrack(eventName: String, dedupeKey: String?) -> Bool {
        guard let dedupeKey = dedupeKey?.trimmingCharacters(in: .whitespacesAndNewlines),
              !dedupeKey.isEmpty else {
            return true
        }
        let composite = "\(eventName)::\(dedupeKey)"
        if recentEventKeys.contains(composite) {
            return false
        }
        if recentEventKeys.count > 200 {
            recentEventKeys.removeAll()
        }
        recentEventKeys.insert(composite)
        return true
    }
}

#if canImport(AdjustSdk)
extension OrbitEventTracker: AdjustDelegate {
    nonisolated func adjustAttributionChanged(_ attribution: ADJAttribution?) {
        guard let attribution else { return }
        let data = OrbitSignalPayload(
            network: attribution.network ?? "",
            campaign: attribution.campaign ?? "",
            adgroup: attribution.adgroup ?? "",
            creative: attribution.creative ?? "",
            clickLabel: attribution.clickLabel
        )
        Task { @MainActor in
            OrbitSignalStore.shared.updateSignal(data)
        }
    }
}
#endif
