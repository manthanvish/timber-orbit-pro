//
//  SceneDelegate.swift
//  Timber Orbit Pro
//

import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(_ scene: UIScene,
               willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        window.overrideUserInterfaceStyle = .dark   // dark mode is forced so colours stay consistent
        window.backgroundColor = Theme.spaceBase
        // The start screen comes first; Play swaps straight to Home (no transition).
        let start = StartViewController()
        start.onPlay = { [weak window] in
            window?.rootViewController = RootViewController()
        }
        window.rootViewController = start
        window.makeKeyAndVisible()
        self.window = window
    }

    func sceneWillResignActive(_ scene: UIScene) {
        GameStore.shared.save()
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        GameStore.shared.save()
    }
}
