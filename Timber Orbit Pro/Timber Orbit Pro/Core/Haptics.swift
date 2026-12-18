//
//  Haptics.swift
//  Timber Orbit Pro
//

import UIKit

enum Haptics {
    private static let light = UIImpactFeedbackGenerator(style: .light)
    private static let medium = UIImpactFeedbackGenerator(style: .medium)
    private static let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private static let notification = UINotificationFeedbackGenerator()
    private static let selectionGenerator = UISelectionFeedbackGenerator()

    private static var enabled: Bool { GameStore.shared.profile.settings.haptics }

    static func prepare() {
        guard enabled else { return }
        light.prepare()
        heavy.prepare()
    }

    /// Button presses.
    static func tap() {
        guard enabled else { return }
        light.impactOccurred()
    }

    /// The thump when a tree is felled.
    static func thump(intensity: CGFloat = 1) {
        guard enabled else { return }
        heavy.impactOccurred(intensity: intensity)
    }

    /// Running into a rock.
    static func bump() {
        guard enabled else { return }
        medium.impactOccurred(intensity: 0.7)
    }

    static func success() {
        guard enabled else { return }
        notification.notificationOccurred(.success)
    }

    static func warning() {
        guard enabled else { return }
        notification.notificationOccurred(.warning)
    }

    static func selection() {
        guard enabled else { return }
        selectionGenerator.selectionChanged()
    }
}
