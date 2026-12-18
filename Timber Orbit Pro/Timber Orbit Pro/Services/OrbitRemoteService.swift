//
//  OrbitRemoteService.swift
//  Timber Orbit Pro
//
//  Fetches remote Orbit Portal and More Games configuration from the backend.
//  Falls back silently to offline standard game mode when unconfigured or unreachable.
//

import Foundation
import UIKit

struct OrbitRemoteConfig: Decodable {
    struct RelatedGame: Decodable {
        let title: String
        let appStoreURL: String
    }

    let bundleId: String
    let orbitMode: String
    let portalPath: String?
    let portalURL: String?
    let adJson: [String: String]?
    let relatedGame: RelatedGame?

    private enum CodingKeys: String, CodingKey {
        case bundleId, orbitMode, portalPath, portalURL, adJson, relatedGame
        case ad_json
        // Field names used by the Cloudflare "Sawmill Trail" backend.
        case trail, sawmillPath, sawmillLink
    }

    /// Accepts both backend formats:
    /// - `orbitMode` ("standard"/"portal"), `portalPath`, `portalURL`
    /// - `trail` ("grove"/"sawmill"), `sawmillPath`, `sawmillLink`
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        bundleId = try c.decodeIfPresent(String.self, forKey: .bundleId) ?? ""
        if let mode = try c.decodeIfPresent(String.self, forKey: .orbitMode) {
            orbitMode = mode
        } else if let trail = try c.decodeIfPresent(String.self, forKey: .trail) {
            orbitMode = trail.lowercased() == "sawmill" ? "portal" : "standard"
        } else {
            orbitMode = "standard"
        }
        portalPath = try c.decodeIfPresent(String.self, forKey: .portalPath)
            ?? c.decodeIfPresent(String.self, forKey: .sawmillPath)
        portalURL = try c.decodeIfPresent(String.self, forKey: .portalURL)
            ?? c.decodeIfPresent(String.self, forKey: .sawmillLink)
        if let rawAd = (try? c.decodeIfPresent([String: AnyDecodableString].self, forKey: .ad_json))
            ?? (try? c.decodeIfPresent([String: AnyDecodableString].self, forKey: .adJson)) {
            adJson = rawAd.mapValues(\.stringValue)
        } else {
            adJson = nil
        }
        relatedGame = try? c.decodeIfPresent(RelatedGame.self, forKey: .relatedGame)
    }
}

private struct AnyDecodableString: Decodable {
    let stringValue: String

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let str = try? container.decode(String.self) {
            stringValue = str
        } else if let intVal = try? container.decode(Int.self) {
            stringValue = String(intVal)
        } else if let doubleVal = try? container.decode(Double.self) {
            stringValue = String(doubleVal)
        } else if let boolVal = try? container.decode(Bool.self) {
            stringValue = String(boolVal)
        } else {
            stringValue = ""
        }
    }
}

@MainActor
final class OrbitRemoteService {
    static let shared = OrbitRemoteService()

    private(set) var latestConfig: OrbitRemoteConfig?
    private var hasCheckedLaunchPortal = false

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 4
        config.timeoutIntervalForResource = 6
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        return URLSession(configuration: config)
    }()

    private init() {}

    /// Base URL read from Info.plist (`GAME_LINK_API_BASE_URL`), if configured.
    var apiBaseURL: URL? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "GAME_LINK_API_BASE_URL") as? String else {
            return nil
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            return nil
        }
        return url
    }

    /// Fetches `/api/config?bundleId=...` from the configured backend.
    @discardableResult
    func fetchConfig() async -> OrbitRemoteConfig? {
        guard let baseURL = apiBaseURL,
              let bundleId = Bundle.main.bundleIdentifier,
              !bundleId.isEmpty,
              var components = URLComponents(url: baseURL.appendingPathComponent("api/config"), resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.queryItems = [URLQueryItem(name: "bundleId", value: bundleId)]
        guard let requestURL = components.url else { return nil }

        var request = URLRequest(url: requestURL)
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }
            let decoded = try JSONDecoder().decode(OrbitRemoteConfig.self, from: data)
            latestConfig = decoded
            return decoded
        } catch {
            return nil
        }
    }

    /// Resolves the active Orbit Portal destination when `orbitMode == "portal"`.
    func activePortalURL(from config: OrbitRemoteConfig) -> URL? {
        guard config.orbitMode.lowercased() == "portal" else { return nil }
        if let rawURL = config.portalURL?.trimmingCharacters(in: .whitespacesAndNewlines),
           !rawURL.isEmpty,
           !rawURL.lowercased().contains("file:///"),
           let url = URL(string: rawURL),
           let scheme = url.scheme?.lowercased(),
           let host = url.host?.lowercased(),
           (scheme == "https" && (host.contains(".") || host == "localhost")) ||
           (scheme == "http" && (host == "localhost" || host == "127.0.0.1")) {
            return url
        }
        if let path = config.portalPath?.trimmingCharacters(in: .whitespacesAndNewlines),
           !path.isEmpty,
           let baseURL = apiBaseURL {
            let cleanPath = path.hasPrefix("/") ? String(path.dropFirst()) : path
            return baseURL.appendingPathComponent(cleanPath)
        }
        return nil
    }

    /// Checks the backend once per launch and opens the Orbit Portal (with `window.Ios` JS bridge) when active.
    func checkAndPresentPortalIfNeeded(from presenter: UIViewController) {
        guard !hasCheckedLaunchPortal else { return }
        hasCheckedLaunchPortal = true

        Task { @MainActor [weak presenter] in
            guard let config = await fetchConfig(),
                  let targetURL = activePortalURL(from: config) else {
                return
            }
            let targetPresenter: UIViewController?
            if let presenter, presenter.view.window != nil {
                targetPresenter = presenter
            } else {
                targetPresenter = UIApplication.shared.connectedScenes
                    .compactMap { $0 as? UIWindowScene }
                    .flatMap(\.windows)
                    .first(where: \.isKeyWindow)?
                    .rootViewController
            }
            guard let host = targetPresenter,
                  host.presentedViewController == nil else {
                return
            }
            let portalVC = OrbitPortalViewController(url: targetURL, adJson: config.adJson)
            host.present(portalVC, animated: true)
        }
    }

    /// Validated App Store URL for the optional "More Games" card, if configured.
    var approvedRelatedGame: (title: String, url: URL)? {
        guard let game = latestConfig?.relatedGame,
              !game.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let url = URL(string: game.appStoreURL),
              url.scheme?.lowercased() == "https",
              url.host?.lowercased() == "apps.apple.com",
              isApprovedAppStorePath(url.path) else {
            return nil
        }
        return (game.title, url)
    }

    private func isApprovedAppStorePath(_ path: String) -> Bool {
        let parts = path.split(separator: "/").map(String.init)
        if parts.count >= 2 && parts[0].lowercased() == "app" { return true }
        if parts.count >= 3 && parts[0].count == 2 && parts[1].lowercased() == "app" { return true }
        return false
    }
}
