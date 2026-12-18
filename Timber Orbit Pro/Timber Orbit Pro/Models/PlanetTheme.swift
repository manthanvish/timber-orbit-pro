//
//  PlanetTheme.swift
//  Timber Orbit Pro
//

import UIKit

enum PlanetTheme: Int, CaseIterable {
    case sprout = 1, dune, frost, ember

    var name: String {
        switch self {
        case .sprout: return "Sprout"
        case .dune: return "Dune"
        case .frost: return "Frost"
        case .ember: return "Ember"
        }
    }

    var look: String {
        switch self {
        case .sprout: return "Lime meadow, round green trees"
        case .dune: return "Peach sand, cacti and palms"
        case .frost: return "Icy blue, snowy pines"
        case .ember: return "Violet rock, glowing crystal trees"
        }
    }

    var twist: String {
        switch self {
        case .sprout: return "Learn to chop, haul and replant"
        case .dune: return "Sand slows the truck by 15%"
        case .frost: return "Ice drift: steering lags behind the stick"
        case .ember: return "Most rocks; crystal trees give 2 wood"
        }
    }

    var twistIcon: String {
        switch self {
        case .sprout: return "leaf.fill"
        case .dune: return "tortoise.fill"
        case .frost: return "snow"
        case .ember: return "sparkles"
        }
    }

    /// Card gradient token.
    var gradient: [UIColor] {
        switch self {
        case .sprout: return Theme.sprout
        case .dune: return Theme.dune
        case .frost: return Theme.frost
        case .ember: return Theme.ember
        }
    }

    // MARK: Driving physics

    /// Dune sand slows the truck by 15%.
    var speedFactor: Float { self == .dune ? 0.85 : 1 }

    /// How fast the effective steering catches up with the stick (lower = more lag).
    var steerResponse: Float { self == .frost ? 2.2 : 14 }

    /// How fast the direction of travel follows the heading (lower = more drift).
    var grip: Float { self == .frost ? 2.6 : 60 }

    // MARK: Palette for the low-poly world

    var groundColors: [UIColor] {
        switch self {
        case .sprout: return [UIColor(hex: 0x9BDB4D), UIColor(hex: 0x8CCF3F), UIColor(hex: 0xA6E35A), UIColor(hex: 0x86C93C)]
        case .dune: return [UIColor(hex: 0xF7C59F), UIColor(hex: 0xF2B48A), UIColor(hex: 0xFAD0AE), UIColor(hex: 0xEDB085)]
        case .frost: return [UIColor(hex: 0xCFE8FF), UIColor(hex: 0xBCDDFB), UIColor(hex: 0xE3F2FF), UIColor(hex: 0xB2D6F7)]
        case .ember: return [UIColor(hex: 0x5B3A8C), UIColor(hex: 0x4E3179), UIColor(hex: 0x6B45A0), UIColor(hex: 0x46296E)]
        }
    }

    var tuftColors: [UIColor] {
        switch self {
        case .sprout: return [UIColor(hex: 0x5FAE3A), UIColor(hex: 0x74C043), UIColor(hex: 0xC7F07A)]
        case .dune: return [UIColor(hex: 0xE59D6A), UIColor(hex: 0xF0B07E), UIColor(hex: 0xD9895A)]
        case .frost: return [UIColor(hex: 0xFFFFFF), UIColor(hex: 0x9CC9F0), UIColor(hex: 0xD6ECFF)]
        case .ember: return [UIColor(hex: 0xFC2C77), UIColor(hex: 0xB14CFF), UIColor(hex: 0x3A2458)]
        }
    }

    var trunkColor: UIColor {
        switch self {
        case .sprout: return UIColor(hex: 0x8B5A2B)
        case .dune: return UIColor(hex: 0xB07A47)
        case .frost: return UIColor(hex: 0x6B4F3A)
        case .ember: return UIColor(hex: 0x2E1D42)
        }
    }

    var canopyColors: [UIColor] {
        switch self {
        case .sprout: return [UIColor(hex: 0x4CAF50), UIColor(hex: 0x66C24A), UIColor(hex: 0x3E9E3E)]
        case .dune: return [UIColor(hex: 0x5DAA68), UIColor(hex: 0x4B9157), UIColor(hex: 0x6FBF4A)]
        case .frost: return [UIColor(hex: 0x2E7D74), UIColor(hex: 0x3A8F85), UIColor(hex: 0x276B63)]
        case .ember: return [UIColor(hex: 0x8E44AD), UIColor(hex: 0xA55BC7), UIColor(hex: 0x7A3A99)]
        }
    }

    /// Glow colour of the "big" tree variant (Ember crystals).
    var crystalColor: UIColor { UIColor(hex: 0xFF4FA3) }

    var rockColor: UIColor {
        switch self {
        case .sprout: return UIColor(hex: 0x9E9AA8)
        case .dune: return UIColor(hex: 0xC98B62)
        case .frost: return UIColor(hex: 0x8FA3B8)
        case .ember: return UIColor(hex: 0x3A2A4F)
        }
    }

    var stumpColor: UIColor { trunkColor.mixed(with: UIColor(hex: 0xE8C39E), 0.35) }

    var ambientColor: UIColor {
        switch self {
        case .sprout: return UIColor(hex: 0x9C95D8)
        case .dune: return UIColor(hex: 0xB69AC8)
        case .frost: return UIColor(hex: 0x93A9E0)
        case .ember: return UIColor(hex: 0xA57BD6)
        }
    }
}
