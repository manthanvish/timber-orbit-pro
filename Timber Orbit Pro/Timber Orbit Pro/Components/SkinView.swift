//
//  SkinView.swift
//  Timber Orbit Pro
//
//  Draws the UI images from Assets.xcassets (button, iconCircle, topBar and
//  the three boards) at any size without distorting their rounded ends or
//  frames. Each source image is downsampled once per scale and cached, then
//  9-slice stretched.
//

import UIKit

enum SkinAsset: String {
    /// Glossy blue pill button.
    case button
    /// Glossy blue round button.
    case iconCircle
    /// Yellow pill bar.
    case topBar
    /// Cream board with an orange frame, wide.
    case landscapeBoard = "landscapeBoard1"
    /// Cream board, square.
    case squareBoard
    /// Cream board, tall.
    case verticalBoard

    fileprivate enum Fit {
        /// Image height matches the view height; only the middle stretches sideways.
        case height
        /// Uniform scale to a square.
        case square
        /// The frame keeps a fixed thickness; corners never stretch.
        case frame
    }

    fileprivate var fit: Fit {
        switch self {
        case .button, .topBar: return .height
        case .iconCircle: return .square
        case .landscapeBoard, .squareBoard, .verticalBoard: return .frame
        }
    }

    /// Stretch caps in source pixels.
    fileprivate var capsPx: UIEdgeInsets {
        switch self {
        case .button: return UIEdgeInsets(top: 0, left: 240, bottom: 0, right: 240)
        case .topBar: return UIEdgeInsets(top: 0, left: 280, bottom: 0, right: 280)
        case .iconCircle: return .zero
        case .landscapeBoard, .squareBoard, .verticalBoard:
            return UIEdgeInsets(top: 300, left: 300, bottom: 300, right: 300)
        }
    }

    /// Distance from the image edge to its usable inner area, in source pixels.
    fileprivate var contentPx: UIEdgeInsets {
        switch self {
        case .button: return UIEdgeInsets(top: 33, left: 110, bottom: 46, right: 110)
        case .topBar: return UIEdgeInsets(top: 31, left: 120, bottom: 81, right: 120)
        case .iconCircle: return UIEdgeInsets(top: 30, left: 30, bottom: 44, right: 30)
        case .landscapeBoard, .squareBoard, .verticalBoard:
            return UIEdgeInsets(top: 84, left: 84, bottom: 84, right: 84)
        }
    }

    /// The boards' orange frame thickness in source pixels.
    fileprivate static let boardFramePx: CGFloat = 80

    fileprivate var pixelSize: CGSize {
        switch self {
        case .button: return CGSize(width: 1156, height: 410)
        case .iconCircle: return CGSize(width: 462, height: 462)
        case .topBar: return CGSize(width: 4499, height: 442)
        case .landscapeBoard: return CGSize(width: 2892, height: 1632)
        case .squareBoard: return CGSize(width: 1673, height: 1632)
        case .verticalBoard: return CGSize(width: 1673, height: 2365)
        }
    }

    /// Source pixels per point when drawn in a view of `size`.
    func scale(for size: CGSize, framePoints: CGFloat) -> CGFloat {
        switch fit {
        case .height:
            var s = pixelSize.height / max(size.height, 1)
            // Make sure the rounded ends fit side by side.
            let capsWidth = capsPx.left + capsPx.right
            if capsWidth / s > size.width - 2 { s = capsWidth / max(size.width - 2, 1) }
            return s
        case .square:
            return pixelSize.width / max(min(size.width, size.height), 1)
        case .frame:
            let base = SkinAsset.boardFramePx / max(framePoints, 1)
            let minSide = min(size.width, size.height)
            let needed = (capsPx.top + capsPx.bottom) / max(minSide - 2, 1)
            return max(base, needed)
        }
    }

    /// Usable inner area insets (points) for a view of `size`.
    func contentInsets(for size: CGSize, framePoints: CGFloat) -> UIEdgeInsets {
        let s = scale(for: size, framePoints: framePoints)
        let c = contentPx
        return UIEdgeInsets(top: c.top / s, left: c.left / s, bottom: c.bottom / s, right: c.right / s)
    }
}

enum Skin {
    private static var cache: [String: UIImage] = [:]

    /// The asset drawn at `scale` source pixels per point, ready to stretch.
    static func image(_ asset: SkinAsset, scale: CGFloat) -> UIImage? {
        let q = max(0.25, (scale * 4).rounded() / 4)
        let key = "\(asset.rawValue)@\(q)"
        if let cached = cache[key] { return cached }
        guard let source = UIImage(named: asset.rawValue) else { return nil }
        let pixels = CGSize(width: source.size.width * source.scale, height: source.size.height * source.scale)
        let size = CGSize(width: (pixels.width / q).rounded(), height: (pixels.height / q).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = UIScreen.main.scale
        format.opaque = false
        let drawn = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            ctx.cgContext.interpolationQuality = .high
            source.draw(in: CGRect(origin: .zero, size: size))
        }
        let caps = asset.capsPx
        let image: UIImage
        if caps == .zero {
            image = drawn
        } else {
            let insets = UIEdgeInsets(top: caps.top / q, left: caps.left / q, bottom: caps.bottom / q, right: caps.right / q)
            image = drawn.resizableImage(withCapInsets: insets, resizingMode: .stretch)
        }
        cache[key] = image
        return image
    }
}

/// Image view that keeps a skin asset crisp and undistorted at its current size.
final class SkinView: UIImageView {
    var asset: SkinAsset {
        didSet {
            guard asset != oldValue else { return }
            shownScale = nil
            setNeedsLayout()
        }
    }

    /// Board frame thickness on screen (boards only).
    var framePoints: CGFloat = 7 {
        didSet {
            shownScale = nil
            setNeedsLayout()
        }
    }

    private var shownScale: CGFloat?

    init(_ asset: SkinAsset, framePoints: CGFloat = 7) {
        self.asset = asset
        self.framePoints = framePoints
        super.init(frame: .zero)
        contentMode = .scaleToFill
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    var contentInsets: UIEdgeInsets {
        asset.contentInsets(for: bounds.size, framePoints: framePoints)
    }

    /// The art always takes the size it is given; it never pushes its container.
    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: UIView.noIntrinsicMetric)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 1, bounds.height > 1 else { return }
        let s = (asset.scale(for: bounds.size, framePoints: framePoints) * 4).rounded() / 4
        if s != shownScale {
            shownScale = s
            image = Skin.image(asset, scale: s)
        }
    }
}
