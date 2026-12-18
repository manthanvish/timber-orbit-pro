//
//  Theme.swift
//  Timber Orbit Pro
//
//  "Candy cosmos 3D" design tokens: gradients, colours, type and spacing.
//

import UIKit

enum Theme {

    // MARK: Gradient tokens (start → end)

    static let aurora  = [UIColor(hex: 0x7F5AF0), UIColor(hex: 0x2CB1FF)]
    static let sunset  = [UIColor(hex: 0xFF6CAB), UIColor(hex: 0xFF9A44)]
    static let mint    = [UIColor(hex: 0x00F5A0), UIColor(hex: 0x00D9F5)]
    static let gold    = [UIColor(hex: 0xFFE259), UIColor(hex: 0xFFA751)]
    static let sprout  = [UIColor(hex: 0xA8E063), UIColor(hex: 0x56AB2F)]
    static let dune    = [UIColor(hex: 0xF6D365), UIColor(hex: 0xFDA085)]
    static let frost   = [UIColor(hex: 0xA1C4FD), UIColor(hex: 0xC2E9FB)]
    static let ember   = [UIColor(hex: 0x6A11CB), UIColor(hex: 0xFC2C77)]

    /// Neutral "glass" gradient used for secondary and disabled buttons.
    static let glass   = [UIColor(hex: 0x4A4580), UIColor(hex: 0x37336A)]

    // MARK: Solid colours

    static let spaceBase = UIColor(hex: 0x0F0C29)
    static let text      = UIColor.white
    static let caption   = UIColor(hex: 0xB9B4E8)
    static let goldSolid = UIColor(hex: 0xFFC94F)
    static let mintSolid = UIColor(hex: 0x00E8C6)
    static let pinkSolid = UIColor(hex: 0xFF6CAB)
    static let track     = UIColor(white: 1, alpha: 0.12)

    // MARK: Ink for the cream boards and the yellow top bar

    /// Titles and numbers on boards and bars.
    static let ink       = UIColor(hex: 0x5A2E0C)
    /// Captions on boards and bars.
    static let inkSoft   = UIColor(hex: 0x9A6436)
    /// Progress tracks and dividers on boards and bars.
    static let inkTrack  = UIColor(hex: 0x9A6436, alpha: 0.24)
    /// Highlights that read on cream and yellow.
    static let inkOrange = UIColor(hex: 0xE0601A)
    static let inkTeal   = UIColor(hex: 0x0E8F72)
    static let inkRed    = UIColor(hex: 0xD32F45)
    static let inkBlue   = UIColor(hex: 0x1F6FD1)

    // MARK: Metrics

    static let cornerRadius: CGFloat = 22

    // MARK: Type (SF Rounded)

    static func rounded(_ size: CGFloat, _ weight: UIFont.Weight = .semibold) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }

    /// Heavy rounded type for titles.
    static func title(_ size: CGFloat) -> UIFont { rounded(size, .heavy) }

    /// Rounded type with monospaced digits for every number.
    static func number(_ size: CGFloat, _ weight: UIFont.Weight = .bold) -> UIFont {
        let base = UIFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }

    // MARK: Generated images

    /// The shared screen background from Assets.xcassets (`bg`). Loaded once and
    /// reused by every screen and both game scenes.
    static let backgroundImage: UIImage? = UIImage(named: "bg")

    private static var starImageCache: [String: UIImage] = [:]

    /// A glossy gold (or dim) 3D-looking star rendered from the SF Symbol.
    /// `onLight` makes empty stars visible on the cream boards.
    static func starImage(size: CGFloat, filled: Bool, onLight: Bool = false) -> UIImage {
        let key = "\(size)-\(filled)-\(onLight)"
        if let cached = starImageCache[key] { return cached }
        let config = UIImage.SymbolConfiguration(pointSize: size, weight: .black)
        guard let symbol = UIImage(systemName: "star.fill", withConfiguration: config) else { return UIImage() }
        let lip: CGFloat = filled ? max(1, size * 0.08) : 0
        let canvas = CGSize(width: symbol.size.width, height: symbol.size.height + lip)
        let rect = CGRect(origin: .zero, size: symbol.size)
        // Gradient face: white symbol, then the gold gradient composited "source-in".
        let face = UIGraphicsImageRenderer(size: symbol.size).image { ctx in
            let cg = ctx.cgContext
            symbol.withTintColor(.white, renderingMode: .alwaysOriginal).draw(in: rect)
            cg.setBlendMode(.sourceIn)
            let colors = gold.map { $0.cgColor } as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: rect.height), options: [])
            }
            cg.setBlendMode(.sourceAtop)
            cg.setFillColor(UIColor(white: 1, alpha: 0.3).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: rect.width, height: rect.height * 0.45))
        }
        let image = UIGraphicsImageRenderer(size: canvas).image { _ in
            if filled {
                // Darker lip underneath gives the raised look.
                symbol.withTintColor(UIColor(hex: 0xC2701A), renderingMode: .alwaysOriginal)
                    .draw(in: rect.offsetBy(dx: 0, dy: lip))
                face.draw(in: rect)
            } else {
                let empty = onLight ? inkSoft.withAlphaComponent(0.32) : UIColor(white: 1, alpha: 0.2)
                symbol.withTintColor(empty, renderingMode: .alwaysOriginal).draw(in: rect)
            }
        }
        starImageCache[key] = image
        return image
    }
}
