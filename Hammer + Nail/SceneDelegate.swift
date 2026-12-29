//
//  SceneDelegate.swift
//  Hammer + Nail
//

import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        // Window and root GameViewController come from Main.storyboard via the scene configuration.
        DesignChrome.applyAppAppearance(to: window)
    }
}
