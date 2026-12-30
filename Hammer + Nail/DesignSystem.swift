//
//  DesignSystem.swift
//  Hammer + Nail
//
//  Soft, whimsical woodshop design tokens: cream paper, walnut ink, rounded
//  type, continuous corners and gentle shadows, matching the celebration banners.
//

import UIKit

// MARK: - Palette

/// The game uses one fixed, light storybook palette. `DesignChrome.applyAppAppearance`
/// pins the window to light mode so system controls match it.
enum DesignPalette {
    static func hex(_ value: UInt32) -> UIColor {
        UIColor(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }

    // Surfaces
    /// Page background.
    static let cream = hex(0xF8EEDB)
    /// Recessed fills: tracks, locked rows, unavailable pills.
    static let parchment = hex(0xF1E4CC)
    /// Opaque card fill.
    static let card = hex(0xFFF9EE)
    static let honeyWash = hex(0xFCE3A6)
    static let orangeWash = hex(0xFBE3CF)
    static let blueprintWash = hex(0xE4EDF7)
    static let sageWash = hex(0xE3EEDB)

    // Ink
    static let walnut = hex(0x2E1A0E)
    static let walnutSoft = hex(0x5E3F29)
    /// Mid walnut for less prominent copy.
    static let walnutMuted = hex(0x7A4E2C)
    /// Orange for text on light surfaces.
    static let orangeInk = hex(0xA8460F)
    static let sageInk = hex(0x2F5E3C)
    /// Outline color shared with the celebration illustrations.
    static let outline = hex(0x4A2C17)

    // Fills
    /// Honey for secondary actions, always with walnut text.
    static let honey = hex(0xF6C65B)
    static let honeyShade = hex(0xD99A2B)
    /// Primary action fill, deep enough for white text at AA.
    static let warmOrange = hex(0xB84C10)
    static let warmOrangeShade = hex(0x8E3A0C)
    /// Bright banner orange for decoration only (progress bars, 3D accents).
    static let tangerine = hex(0xED731F)
    /// Blueprint fill (white text) and blueprint text (on light surfaces).
    static let blueprint = hex(0x2C5684)
    static let blueprintSoft = hex(0x7FAEE6)
    static let sage = hex(0x3B7A50)
    static let sageSoft = hex(0x9CCB7A)
    static let wood = hex(0xC98A4B)
    static let mist = hex(0xD8C3A3)
    static let onAccent = UIColor(white: 1, alpha: 1)
    /// Deep green Owned badge fill (AAA with its label).
    static let ownedFill = hex(0x24573A)
    static let ownedLabel = hex(0xF2FBF3)

    static let border = outline.withAlphaComponent(0.16)
    static let borderStrong = outline.withAlphaComponent(0.32)
    static let scrim = outline.withAlphaComponent(0.45)
}

// MARK: - Typography (SF Pro Rounded + Dynamic Type)

enum DesignTypography {
    /// Rounded font at the default size of `textStyle`, scaled with Dynamic Type.
    static func rounded(
        _ textStyle: UIFont.TextStyle,
        weight: UIFont.Weight = .regular,
        maximumPointSize: CGFloat? = nil
    ) -> UIFont {
        let base = UIFont.preferredFont(
            forTextStyle: textStyle,
            compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
        )
        return scaled(size: base.pointSize, weight: weight, relativeTo: textStyle, maximumPointSize: maximumPointSize)
    }

    /// Rounded font with a custom default size that still follows Dynamic Type.
    static func scaled(
        size: CGFloat,
        weight: UIFont.Weight = .regular,
        relativeTo textStyle: UIFont.TextStyle = .body,
        maximumPointSize: CGFloat? = nil,
        compatibleWith traits: UITraitCollection? = nil
    ) -> UIFont {
        let font = roundedFixed(size: size, weight: weight)
        let metrics = UIFontMetrics(forTextStyle: textStyle)
        if let maximumPointSize {
            return metrics.scaledFont(for: font, maximumPointSize: maximumPointSize, compatibleWith: traits)
        }
        return metrics.scaledFont(for: font, compatibleWith: traits)
    }

    /// Fixed-size rounded font for rendered images and tightly bounded chrome.
    static func roundedFixed(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let system = UIFont.systemFont(ofSize: size, weight: weight)
        if let rounded = system.fontDescriptor.withDesign(.rounded) {
            return UIFont(descriptor: rounded, size: size)
        }
        return system
    }

    static func transformer(_ font: UIFont) -> UIConfigurationTextAttributesTransformer {
        UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = font
            return outgoing
        }
    }

    static func title() -> UIFont { rounded(.title2, weight: .heavy) }
    static func title3() -> UIFont { rounded(.title3, weight: .bold) }
    static func headline() -> UIFont { rounded(.headline, weight: .bold) }
    static func body() -> UIFont { rounded(.body, weight: .regular) }
    static func bodySemibold() -> UIFont { rounded(.body, weight: .semibold) }
    static func callout() -> UIFont { rounded(.callout, weight: .medium) }
    static func subheadline() -> UIFont { rounded(.subheadline, weight: .regular) }
    static func subheadlineBold() -> UIFont { rounded(.subheadline, weight: .bold) }
    static func footnote() -> UIFont { rounded(.footnote, weight: .medium) }
    static func footnoteSemibold() -> UIFont { rounded(.footnote, weight: .semibold) }
    static func caption() -> UIFont { rounded(.caption1, weight: .medium) }
    // The HUD shares the screen with the 3D scene, so its growth is capped.
    static func hudStat() -> UIFont { rounded(.title3, weight: .heavy, maximumPointSize: 28) }
    static func hudSecondary() -> UIFont { rounded(.subheadline, weight: .bold, maximumPointSize: 21) }
    static func hudMeta() -> UIFont { rounded(.footnote, weight: .semibold, maximumPointSize: 18) }
    static func buttonPrimary() -> UIFont { rounded(.headline, weight: .heavy, maximumPointSize: 30) }
    static func buttonSecondary() -> UIFont { rounded(.headline, weight: .bold, maximumPointSize: 30) }
    static func buttonPill() -> UIFont { rounded(.subheadline, weight: .bold, maximumPointSize: 24) }
    static func sectionHeader() -> UIFont { rounded(.subheadline, weight: .bold) }
}

// MARK: - Spacing / Radii / Stroke / Shadow

enum DesignSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
}

enum DesignRadius {
    static let chip: CGFloat = 10
    static let hudPill: CGFloat = 14
    static let pill: CGFloat = 16
    static let button: CGFloat = 18
    static let card: CGFloat = 20
    static let sheet: CGFloat = 28
}

enum DesignStroke {
    static let hairline: CGFloat = 1
    static let soft: CGFloat = 1.5
    static let stitch: CGFloat = 1.5
    static let bold: CGFloat = 2.5
}

enum DesignShadow {
    private static func apply(_ layer: CALayer, opacity: Float, radius: CGFloat, y: CGFloat) {
        layer.shadowColor = DesignPalette.outline.cgColor
        layer.shadowOpacity = opacity
        layer.shadowRadius = radius
        layer.shadowOffset = CGSize(width: 0, height: y)
    }

    static func softCard(on layer: CALayer) { apply(layer, opacity: 0.14, radius: 12, y: 5) }
    static func softButton(on layer: CALayer) { apply(layer, opacity: 0.22, radius: 5, y: 3) }
    static func softPill(on layer: CALayer) { apply(layer, opacity: 0.12, radius: 4, y: 2) }
}

// MARK: - Motion

enum DesignMotion {
    static var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }

    /// Starting transform for pop-in panels. Reduce Motion keeps only the fade.
    static func entranceTransform(scale: CGFloat) -> CGAffineTransform {
        reduceMotion ? .identity : CGAffineTransform(scaleX: scale, y: scale)
    }

    /// Gentle press scale. Safe to call more than once on the same button.
    static func attachPressAnimation(to button: UIControl) {
        let animator = DesignPressAnimator.shared
        button.removeTarget(animator, action: nil, for: .allEvents)
        button.addTarget(animator, action: #selector(DesignPressAnimator.down(_:)), for: .touchDown)
        button.addTarget(animator, action: #selector(DesignPressAnimator.up(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
    }
}

/// NSObject target for button press animations (Reduce Motion skips the scale).
final class DesignPressAnimator: NSObject {
    static let shared = DesignPressAnimator()

    @objc func down(_ sender: UIControl) {
        guard !DesignMotion.reduceMotion else { return }
        UIView.animate(withDuration: 0.12, delay: 0, options: [.curveEaseOut, .allowUserInteraction, .beginFromCurrentState]) {
            sender.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
        }
    }

    @objc func up(_ sender: UIControl) {
        guard !DesignMotion.reduceMotion else {
            sender.transform = .identity
            return
        }
        UIView.animate(withDuration: 0.25, delay: 0, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.4, options: [.allowUserInteraction, .beginFromCurrentState]) {
            sender.transform = .identity
        }
    }
}

// MARK: - Buttons

enum DesignButtonStyle {
    case primary
    case secondary
    case blueprint
    case success
    case quiet
    case pill
    case pillUnavailable
    case pillSuccess

    var fill: UIColor {
        switch self {
        case .primary, .pill: return DesignPalette.warmOrange
        case .secondary: return DesignPalette.honey
        case .blueprint: return DesignPalette.blueprint
        case .success, .pillSuccess: return DesignPalette.ownedFill
        case .quiet: return DesignPalette.card
        case .pillUnavailable: return DesignPalette.parchment
        }
    }

    var ink: UIColor {
        switch self {
        case .primary, .pill, .blueprint: return DesignPalette.onAccent
        case .success, .pillSuccess: return DesignPalette.ownedLabel
        case .secondary, .quiet: return DesignPalette.walnut
        case .pillUnavailable: return DesignPalette.walnutSoft
        }
    }

    var stroke: UIColor {
        switch self {
        case .primary, .pill: return DesignPalette.warmOrangeShade
        case .secondary: return DesignPalette.honeyShade
        case .blueprint, .success, .pillSuccess: return DesignPalette.outline.withAlphaComponent(0.35)
        case .quiet, .pillUnavailable: return DesignPalette.borderStrong
        }
    }

    var isPill: Bool {
        switch self {
        case .pill, .pillUnavailable, .pillSuccess: return true
        default: return false
        }
    }

    var font: UIFont {
        switch self {
        case .primary: return DesignTypography.buttonPrimary()
        case .pill, .pillUnavailable, .pillSuccess: return DesignTypography.buttonPill()
        default: return DesignTypography.buttonSecondary()
        }
    }

    var minimumHeight: CGFloat {
        switch self {
        case .primary: return 52
        case .pill, .pillUnavailable, .pillSuccess: return JobsiteLayout.minimumTarget
        default: return 48
        }
    }
}

// MARK: - Chrome helpers

enum DesignChrome {
    /// Pins the window to the game's light palette and tints system controls and alerts.
    static func applyAppAppearance(to window: UIWindow?) {
        window?.overrideUserInterfaceStyle = .light
        window?.tintColor = DesignPalette.orangeInk
        UISwitch.appearance().onTintColor = DesignPalette.sage
    }

    static func styleCard(
        _ view: UIView,
        radius: CGFloat = DesignRadius.card,
        fill: UIColor = DesignPalette.card,
        borderColor: UIColor? = DesignPalette.border,
        borderWidth: CGFloat = DesignStroke.soft,
        shadowed: Bool = false
    ) {
        view.backgroundColor = fill
        applyContinuousCorners(view, radius: radius)
        view.layer.borderWidth = borderColor == nil ? 0 : borderWidth
        view.layer.borderColor = borderColor?.cgColor
        if shadowed {
            DesignShadow.softCard(on: view.layer)
        }
    }

    static func applyContinuousCorners(_ view: UIView, radius: CGFloat) {
        view.layer.cornerRadius = radius
        view.layer.cornerCurve = .continuous
    }

    /// Adds a dashed stitch line that follows the view's bounds.
    @discardableResult
    static func addStitchBorder(
        to view: UIView,
        color: UIColor = DesignPalette.outline.withAlphaComponent(0.22),
        inset: CGFloat = 6
    ) -> DesignStitchView {
        view.subviews.compactMap { $0 as? DesignStitchView }.forEach { $0.removeFromSuperview() }
        let stitch = DesignStitchView(color: color, radius: max(4, view.layer.cornerRadius - inset))
        stitch.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(stitch, at: 0)
        NSLayoutConstraint.activate([
            stitch.topAnchor.constraint(equalTo: view.topAnchor, constant: inset),
            stitch.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -inset),
            stitch.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: inset),
            stitch.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -inset)
        ])
        return stitch
    }

    static func buttonConfiguration(
        _ style: DesignButtonStyle,
        title: String,
        image: UIImage? = nil,
        font: UIFont? = nil
    ) -> UIButton.Configuration {
        var config = UIButton.Configuration.filled()
        config.title = title
        config.image = image
        config.imagePadding = DesignSpacing.xs
        config.titleAlignment = .center
        config.titleLineBreakMode = .byWordWrapping
        config.baseBackgroundColor = style.fill
        config.baseForegroundColor = style.ink
        config.background.backgroundColor = style.fill
        config.background.strokeColor = style.stroke
        config.background.strokeWidth = DesignStroke.soft
        if style.isPill {
            config.cornerStyle = .capsule
            config.contentInsets = NSDirectionalEdgeInsets(top: 7, leading: 14, bottom: 7, trailing: 14)
        } else {
            config.cornerStyle = .fixed
            config.background.cornerRadius = DesignRadius.button
            config.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16)
        }
        config.titleTextAttributesTransformer = DesignTypography.transformer(font ?? style.font)
        return config
    }

    /// Styles a button with a configuration. Callers may restyle it later.
    static func styleButton(
        _ button: UIButton,
        _ style: DesignButtonStyle,
        title: String,
        image: UIImage? = nil,
        font: UIFont? = nil
    ) {
        button.configuration = buttonConfiguration(style, title: title, image: image, font: font)
        if style.isPill {
            DesignShadow.softPill(on: button.layer)
        } else {
            DesignShadow.softButton(on: button.layer)
        }
        if !button.constraints.contains(where: { $0.identifier == "design.minHeight" }) {
            let height = button.heightAnchor.constraint(greaterThanOrEqualToConstant: style.minimumHeight)
            height.identifier = "design.minHeight"
            height.priority = .init(999)
            height.isActive = true
        }
        DesignMotion.attachPressAnimation(to: button)
    }

    static func makeButton(_ style: DesignButtonStyle, title: String, image: UIImage? = nil) -> UIButton {
        let button = UIButton(type: .system)
        styleButton(button, style, title: title, image: image)
        return button
    }

    /// Legacy-style buttons whose titles and fills are updated in place.
    static func styleLegacyButton(_ button: UIButton, _ style: DesignButtonStyle, font: UIFont? = nil) {
        button.titleLabel?.font = font ?? style.font
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.titleLabel?.adjustsFontSizeToFitWidth = true
        button.titleLabel?.minimumScaleFactor = 0.7
        button.setTitleColor(style.ink, for: .normal)
        button.setTitleColor(style.ink.withAlphaComponent(0.7), for: .highlighted)
        button.backgroundColor = style.fill
        applyContinuousCorners(button, radius: style.isPill ? DesignRadius.pill : DesignRadius.button)
        button.layer.borderWidth = DesignStroke.soft
        button.layer.borderColor = style.stroke.cgColor
        DesignShadow.softButton(on: button.layer)
        DesignMotion.attachPressAnimation(to: button)
    }

    static func makeLabel(
        _ text: String? = nil,
        font: UIFont = DesignTypography.body(),
        color: UIColor = DesignPalette.walnut,
        alignment: NSTextAlignment = .natural
    ) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.textAlignment = alignment
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    static func styleSectionHeader(_ label: UILabel, text: String) {
        label.text = text
        label.font = DesignTypography.sectionHeader()
        label.textColor = DesignPalette.walnutSoft
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.accessibilityTraits = .header
    }

    /// Two-line heading: bold title, then a quieter explanation after the newline.
    static func sectionHeading(_ text: String, ink: UIColor = DesignPalette.walnut, detailInk: UIColor = DesignPalette.walnutSoft) -> NSAttributedString {
        let parts = text.components(separatedBy: "\n")
        let result = NSMutableAttributedString(string: parts[0], attributes: [.font: DesignTypography.headline(), .foregroundColor: ink])
        if parts.count > 1 {
            result.append(NSAttributedString(string: "\n" + parts.dropFirst().joined(separator: " "), attributes: [.font: DesignTypography.footnote(), .foregroundColor: detailInk]))
        }
        return result
    }

    static func styleSegmentedControl(_ control: UISegmentedControl, fontSize: CGFloat = 14) {
        control.selectedSegmentTintColor = DesignPalette.honey
        control.backgroundColor = DesignPalette.parchment
        control.setTitleTextAttributes(
            [.foregroundColor: DesignPalette.walnut, .font: DesignTypography.roundedFixed(size: fontSize, weight: .heavy)],
            for: .selected
        )
        control.setTitleTextAttributes(
            [.foregroundColor: DesignPalette.walnutSoft, .font: DesignTypography.roundedFixed(size: fontSize, weight: .semibold)],
            for: .normal
        )
        control.showsLargeContentViewer = true
        control.addInteraction(UILargeContentViewerInteraction())
    }

    static func styleProgressBar(_ bar: UIProgressView, tint: UIColor = DesignPalette.tangerine, track: UIColor = DesignPalette.mist.withAlphaComponent(0.6)) {
        bar.progressTintColor = tint
        bar.trackTintColor = track
        bar.clipsToBounds = true
        bar.layer.cornerRadius = 4
        bar.layer.cornerCurve = .continuous
        for sub in bar.subviews {
            sub.layer.cornerRadius = 4
            sub.clipsToBounds = true
        }
    }

    static func makeReadableNavigationBarAppearance() -> UINavigationBarAppearance {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = DesignPalette.cream
        appearance.backgroundEffect = nil
        appearance.shadowColor = DesignPalette.border
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: DesignPalette.walnut,
            .font: DesignTypography.roundedFixed(size: 19, weight: .heavy)
        ]
        appearance.titleTextAttributes = titleAttributes
        appearance.largeTitleTextAttributes = titleAttributes
        let item = UIBarButtonItemAppearance(style: .plain)
        let itemAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: DesignPalette.orangeInk,
            .font: DesignTypography.roundedFixed(size: 17, weight: .bold)
        ]
        item.normal.titleTextAttributes = itemAttributes
        item.highlighted.titleTextAttributes = itemAttributes
        appearance.buttonAppearance = item
        appearance.doneButtonAppearance = item
        appearance.backButtonAppearance = item
        return appearance
    }

    static func applyReadableNavigationBar(to navigationController: UINavigationController) {
        let appearance = makeReadableNavigationBarAppearance()
        let bar = navigationController.navigationBar
        bar.standardAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactAppearance = appearance
        bar.compactScrollEdgeAppearance = appearance
        bar.tintColor = DesignPalette.orangeInk
        bar.isTranslucent = false
        bar.prefersLargeTitles = false
        navigationController.overrideUserInterfaceStyle = .light
    }
}

final class DesignStitchView: UIView {
    override class var layerClass: AnyClass { CAShapeLayer.self }
    private let radius: CGFloat

    init(color: UIColor, radius: CGFloat) {
        self.radius = radius
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isAccessibilityElement = false
        guard let shape = layer as? CAShapeLayer else { return }
        shape.strokeColor = color.cgColor
        shape.fillColor = nil
        shape.lineWidth = DesignStroke.stitch
        shape.lineDashPattern = [5, 5]
        shape.lineCap = .round
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        (layer as? CAShapeLayer)?.path = UIBezierPath(roundedRect: bounds, cornerRadius: min(radius, bounds.height / 2)).cgPath
    }
}

// MARK: - Illustrated doodles

/// Small vector icons in Assets.xcassets/Doodles, drawn in the celebration art style.
enum DesignDoodle: String, CaseIterable {
    case lock, check, coin, sparkle, hammer, nail, star, palette, gear, card, menu, close
    case sound, haptics, controller, cloud, restore, shield, help, heart, info, clock, house

    var assetName: String { "doodle-" + rawValue }
}

enum DesignArt {
    private static let cache = NSCache<NSString, UIImage>()

    static func icon(_ doodle: DesignDoodle, size: CGFloat = 28) -> UIImage {
        render(asset: doodle.assetName, size: CGSize(width: size, height: size))
    }

    static func softPadlock(pointSize: CGFloat = 28) -> UIImage {
        icon(.lock, size: pointSize)
    }

    /// Celebration illustration fitted into a square, optionally on a soft round tile.
    static func tile(_ art: CelebrationArtKind, size: CGFloat = 48, wash: UIColor? = DesignPalette.honeyWash) -> UIImage {
        let key = "tile|\(art.assetName)|\(size)|\(wash?.description ?? "")" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let bounds = CGRect(x: 0, y: 0, width: size, height: size)
        let image = UIGraphicsImageRenderer(size: bounds.size).image { _ in
            var box = bounds
            if let wash {
                wash.setFill()
                UIBezierPath(roundedRect: bounds, cornerRadius: size * 0.32).fill()
                box = bounds.insetBy(dx: size * 0.08, dy: size * 0.08)
            }
            guard let source = UIImage(named: art.assetName) else { return }
            let aspect = CGFloat(art.aspectRatio)
            let width = min(box.width, box.height * aspect)
            let height = width / aspect
            source.draw(in: CGRect(x: box.midX - width / 2, y: box.midY - height / 2, width: width, height: height))
        }.withRenderingMode(.alwaysOriginal)
        cache.setObject(image, forKey: key)
        return image
    }

    static func imageView(_ art: CelebrationArtKind, height: CGFloat) -> UIImageView {
        sizedView(UIImage(named: art.assetName), width: height * CGFloat(art.aspectRatio), height: height)
    }

    static func imageView(_ doodle: DesignDoodle, size: CGFloat = 28) -> UIImageView {
        sizedView(UIImage(named: doodle.assetName), width: size, height: size)
    }

    private static func sizedView(_ image: UIImage?, width: CGFloat, height: CGFloat) -> UIImageView {
        let view = UIImageView(image: image)
        view.contentMode = .scaleAspectFit
        view.isAccessibilityElement = false
        view.translatesAutoresizingMaskIntoConstraints = false
        let w = view.widthAnchor.constraint(equalToConstant: width)
        let h = view.heightAnchor.constraint(equalToConstant: height)
        w.priority = .init(999)
        h.priority = .init(999)
        NSLayoutConstraint.activate([w, h])
        return view
    }

    private static func render(asset: String, size: CGSize) -> UIImage {
        let key = "\(asset)|\(size.width)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIImage(named: asset)?.draw(in: CGRect(origin: .zero, size: size))
        }.withRenderingMode(.alwaysOriginal)
        cache.setObject(image, forKey: key)
        return image
    }

    /// Soft cream-to-honey wash behind the 3D workshop.
    static func sceneBackdrop(_ wall: WallColor) -> UIImage {
        let size = CGSize(width: 4, height: 256)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let colors = [wall.colors.top.cgColor, wall.colors.bottom.cgColor] as CFArray
            guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.2, 1]) else { return }
            ctx.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [.drawsBeforeStartLocation])
        }
    }

    /// Very faint paper flecks over cream, tiled behind scrolling screens.
    static let paperBackground: UIColor = {
        let side: CGFloat = 160
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { ctx in
            DesignPalette.cream.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
            var seed: UInt32 = 20_261_229
            func next() -> CGFloat {
                seed = seed &* 1_664_525 &+ 1_013_904_223
                return CGFloat(seed >> 8) / CGFloat(1 << 24)
            }
            DesignPalette.wood.withAlphaComponent(0.10).setStroke()
            for _ in 0..<46 {
                let x = 6 + next() * (side - 12), y = 6 + next() * (side - 12)
                let angle = next() * .pi, length = 1.5 + next() * 3
                let path = UIBezierPath()
                path.move(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x + cos(angle) * length, y: y + sin(angle) * length))
                path.lineWidth = 1
                path.lineCapStyle = .round
                path.stroke()
            }
        }
        return UIColor(patternImage: image)
    }()
}

// MARK: - Settings layout (testable section order)

/// Settings sections. About has its own tile on the More tab.
enum SettingsSectionID: String, CaseIterable, Equatable {
    case soundAndHaptics
    case hammerSide
    case gameCenter
    case iCloud
    case purchases
    case about

    var title: String {
        switch self {
        case .soundAndHaptics: return "Sound & Haptics"
        case .hammerSide: return "Hammer Side"
        case .gameCenter: return "Game Center"
        case .iCloud: return "iCloud"
        case .purchases: return "Purchases"
        case .about: return "About"
        }
    }

    var accessibilityID: String { "settings.section." + rawValue }

    static var displayOrder: [SettingsSectionID] {
        [.soundAndHaptics, .hammerSide, .gameCenter, .iCloud, .purchases]
    }
}

enum SettingsAboutCopy {
    static let privacyTitle = "Privacy Policy"
    static let supportTitle = "Support"
    static let creditsTitle = "Credits"
    static let versionTitle = "Version"
    static let restoreTitle = "Restore Purchases"
    static let restoreNote = "Restores color packs and Pro Hammer. Builder Bucks supply crates are consumable and can't be restored."

    static let supportSections: [(title: String, body: String)] = [
        ("How do I restore purchases?", "Open Jobsite Settings and choose Restore Purchases under Purchases. This brings back color packs and Pro Hammer. Builder Bucks supply crates are consumable and can't be restored."),
        ("How does iCloud sync work?", "Sign in to iCloud on your device. Hammer! uses Apple's iCloud Key-Value Storage to keep a compact save aligned between your iPhone and iPad. You can also choose Sync Now in Jobsite Settings."),
        ("How does Game Center work?", "Game Center is optional. When you're signed in, your total nails hammered can appear on the Top Builders leaderboard, and Craftsmanship Marks report through Apple. Manage Game Center in the iOS Settings app."),
        ("I lost my progress", "Local saves live on your device, and deleting the app removes them. If you used iCloud sync on another device, open Hammer! there and choose Sync Now in Jobsite Settings. You can still restore purchases."),
        ("Contact", "Use the Support link on the Hammer! App Store page to reach the developer. Include your device model, iOS version, and what you were doing when something went wrong.")
    ]

    static let creditsSections: [(title: String, body: String)] = [
        ("Hammer!", "A cozy woodshop idle clicker. Tap to drive nails, hire helpers, and spend Builder Bucks in the Store."),
        ("Made with", "Illustrations, sound, and the 3D workshop were built for Hammer! with Apple's UIKit and SceneKit. Text is set in SF Pro Rounded."),
        ("Thank you", "Thanks for building with us.")
    ]

    static func versionValue(bundle: Bundle = .main) -> String {
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }

    static func versionLine(bundle: Bundle = .main) -> String {
        "Version \(versionValue(bundle: bundle))"
    }
}

// MARK: - Contrast helpers (WCAG)

enum DesignContrast {
    /// WCAG relative-luminance contrast ratio between two opaque sRGB colors.
    static func ratio(foreground: UIColor, background: UIColor) -> CGFloat {
        ShopRowCopy.contrastRatio(foreground: foreground, background: background)
    }
}
