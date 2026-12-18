//
//  OrbitTelemetryService.swift
//  Timber Orbit Pro
//
//  Manages App Tracking Transparency (ATT) authorization and IDFA retrieval
//  without re-prompting on every JS getIdfa() call.
//

import AdSupport
import AppTrackingTransparency
import Foundation

@MainActor
final class OrbitTelemetryService {
    static let shared = OrbitTelemetryService()
    private var hasRequestedAuthorization = false

    private init() {}

    /// Returns IDFA only if tracking is authorized; never fabricates an IDFA.
    func currentIDFA() -> String {
        if #available(iOS 14, *) {
            guard ATTrackingManager.trackingAuthorizationStatus == .authorized else {
                return ""
            }
        } else {
            guard ASIdentifierManager.shared().isAdvertisingTrackingEnabled else {
                return ""
            }
        }
        let value = ASIdentifierManager.shared().advertisingIdentifier.uuidString
        return value == "00000000-0000-0000-0000-000000000000" ? "" : value
    }

    /// Requests ATT permission at most once when status is `.notDetermined`.
    func requestPermissionIfNeeded(completion: @escaping @MainActor (String) -> Void) {
        if #available(iOS 14, *) {
            let status = ATTrackingManager.trackingAuthorizationStatus
            guard status == .notDetermined, !hasRequestedAuthorization else {
                completion(currentIDFA())
                return
            }
            hasRequestedAuthorization = true
            ATTrackingManager.requestTrackingAuthorization { [weak self] _ in
                Task { @MainActor in
                    completion(self?.currentIDFA() ?? "")
                }
            }
        } else {
            completion(currentIDFA())
        }
    }
}
