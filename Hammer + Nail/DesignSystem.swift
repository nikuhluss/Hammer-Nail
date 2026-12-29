//
//  DesignSystem.swift
//  Hammer + Nail
//
//  Soft, whimsical woodshop design tokens — cream parchment, rounded type,
//  continuous corners, gentle shadows — matching the illustrated celebration banners.
//

import UIKit

// MARK: - Palette

enum DesignPalette {
    /// Cream / parchment page — primary screen background.
    static let cream = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.16, green: 0.13, blue: 0.10, alpha: 1)
            : UIColor(red: 0.97, green: 0.93, blue: 0.86, alpha: 1)
    }

    /// Slightly warmer sawdust wash for grouped lists / modals.
    static let parchment = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.20, green: 0.16, blue: 0.12, alpha: 1)
            : UIColor(red: 0.99, green: 0.96, blue: 0.90, alpha: 1)
    }

    /// Soft walnut — primary body ink (WCAG AA on cream).
    static let walnut = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.96, green: 0.92, blue: 0.86, alpha: 1)
            : UIColor(red: 0.22, green: 0.14, blue: 0.08, alpha: 1)
    }

    /// Secondary copy on light cards.
    static let walnutSoft = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.82, green: 0.74, blue: 0.64, alpha: 1)
            : UIColor(red: 0.38, green: 0.28, blue: 0.18, alpha: 1)
    }

    /// Honey / hard-hat yellow — secondary actions.
    static let honey = UIColor(red: 0.94, green: 0.76, blue: 0.28, alpha: 1)

    /// Warm orange — primary CTA (deeper for white-label AA).
    static let warmOrange = UIColor(red: 0.88, green: 0.42, blue: 0.12, alpha: 1)

    /// Soft blueprint blue — accents, job progress, links.
    static let blueprint = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.55, green: 0.72, blue: 0.92, alpha: 1)
            : UIColor(red: 0.18, green: 0.38, blue: 0.58, alpha: 1)
    }

    /// Sage — owned / success accents.
    static let sage = UIColor(red: 0.28, green: 0.48, blue: 0.36, alpha: 1)

    /// Soft steel — borders / disabled chrome (never sole affordability cue).
    static let mist = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.48, green: 0.44, blue: 0.40, alpha: 1)
            : UIColor(red: 0.58, green: 0.54, blue: 0.48, alpha: 1)
    }

    /// Opaque card fill.
    static let card = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.24, green: 0.19, blue: 0.14, alpha: 1)
            : UIColor(red: 0.995, green: 0.98, blue: 0.945, alpha: 1)
    }

    /// Ribbon terracotta from celebration banners.
    static let ribbon = UIColor(red: 0.72, green: 0.29, blue: 0.05, alpha: 1)

    /// White label on orange / blue pills.
    static let onAccent = UIColor(white: 1, alpha: 1)

    /// Deep green Owned badge fill (AAA with mint label).
    static let ownedFill = UIColor(red: 0.08, green: 0.36, blue: 0.26, alpha: 1)
    static let ownedLabel = UIColor(red: 0.94, green: 0.99, blue: 0.95, alpha: 1)
}

// MARK: - Typography (SF Pro Rounded + Dynamic Type)

enum DesignTypography {
    static func rounded(
        _ textStyle: UIFont.TextStyle,
        weight: UIFont.Weight = .regular,
        maximumPointSize: CGFloat? = nil
    ) -> UIFont {
        // Start from Dynamic Type size, then swap in rounded design (do not scale twice).
        let preferred = UIFont.preferredFont(forTextStyle: textStyle)
        var pointSize = preferred.pointSize
        if let maximumPointSize {
            pointSize = min(pointSize, maximumPointSize)
        }
        let weighted = UIFont.systemFont(ofSize: pointSize, weight: weight)
        let descriptor = weighted.fontDescriptor.withDesign(.rounded) ?? weighted.fontDescriptor
        return UIFont(descriptor: descriptor, size: pointSize)
    }

    /// Fixed-point rounded font for Core Graphics / Build Card (no Dynamic Type).
    static func roundedFixed(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let system = UIFont.systemFont(ofSize: size, weight: weight)
        if let rounded = system.fontDescriptor.withDesign(.rounded) {
            return UIFont(descriptor: rounded, size: size)
        }
        return system
    }

    static func display() -> UIFont { rounded(.largeTitle, weight: .bold) }
    static func title() -> UIFont { rounded(.title2, weight: .bold) }
    static func title3() -> UIFont { rounded(.title3, weight: .bold) }
    static func headline() -> UIFont { rounded(.headline, weight: .semibold) }
    static func body() -> UIFont { rounded(.body, weight: .regular) }
    static func bodySemibold() -> UIFont { rounded(.body, weight: .semibold) }
    static func callout() -> UIFont { rounded(.callout, weight: .medium) }
    static func subheadline() -> UIFont { rounded(.subheadline, weight: .regular) }
    static func subheadlineBold() -> UIFont { rounded(.subheadline, weight: .bold) }
    static func footnote() -> UIFont { rounded(.footnote, weight: .medium) }
    static func footnoteSemibold() -> UIFont { rounded(.footnote, weight: .semibold) }
    static func caption() -> UIFont { rounded(.caption1, weight: .medium) }
    static func hudStat() -> UIFont { rounded(.title2, weight: .bold) }
    static func hudSecondary() -> UIFont { rounded(.callout, weight: .semibold) }
    static func hudMeta() -> UIFont { rounded(.footnote, weight: .medium) }
    static func buttonPrimary() -> UIFont { rounded(.title3, weight: .bold) }
    static func buttonSecondary() -> UIFont { rounded(.headline, weight: .bold) }
    static func buttonPill() -> UIFont { rounded(.subheadline, weight: .bold) }
    static func sectionHeader() -> UIFont { rounded(.footnote, weight: .semibold) }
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
    static let chip: CGFloat = 8
    static let pill: CGFloat = 14
    static let card: CGFloat = 16
    static let sheet: CGFloat = 20
    static let button: CGFloat = 14
    static let hudPill: CGFloat = 12
}

enum DesignStroke {
    static let hairline: CGFloat = 1
    static let soft: CGFloat = 1.5
    static let stitch: CGFloat = 1.25
}

enum DesignShadow {
    static func softCard(on layer: CALayer) {
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.12
        layer.shadowRadius = 10
        layer.shadowOffset = CGSize(width: 0, height: 4)
    }

    static func softButton(on layer: CALayer) {
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.18
        layer.shadowRadius = 4
        layer.shadowOffset = CGSize(width: 0, height: 2)
    }

    static func softPill(on layer: CALayer) {
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.10
        layer.shadowRadius = 3
        layer.shadowOffset = CGSize(width: 0, height: 1)
    }
}

// MARK: - Motion

enum DesignMotion {
    static var reduceMotion: Bool { UIAccessibility.isReduceMotionEnabled }

    /// Gentle press scale for primary / secondary buttons.
    static func attachPressAnimation(to button: UIButton) {
        button.addTarget(DesignPressAnimator.shared, action: #selector(DesignPressAnimator.down(_:)), for: .touchDown)
        button.addTarget(DesignPressAnimator.shared, action: #selector(DesignPressAnimator.up(_:)), for: [.touchUpInside, .touchUpOutside, .touchCancel])
    }
}

/// NSObject target for button press animations (Reduce Motion skips the scale).
final class DesignPressAnimator: NSObject {
    static let shared = DesignPressAnimator()

    @objc func down(_ sender: UIButton) {
        guard !DesignMotion.reduceMotion else { return }
        UIView.animate(withDuration: 0.12, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            sender.transform = CGAffineTransform(scaleX: 0.97, y: 0.97)
        }
    }

    @objc func up(_ sender: UIButton) {
        guard !DesignMotion.reduceMotion else {
            sender.transform = .identity
            return
        }
        UIView.animate(withDuration: 0.18, delay: 0, usingSpringWithDamping: 0.72, initialSpringVelocity: 0.4, options: [.allowUserInteraction]) {
            sender.transform = .identity
        }
    }
}

// MARK: - Chrome helpers

enum DesignChrome {
    /// Applies continuous corner radius + optional soft border.
    static func styleCard(
        _ view: UIView,
        radius: CGFloat = DesignRadius.card,
        fill: UIColor = DesignPalette.card,
        borderColor: UIColor? = DesignPalette.mist.withAlphaComponent(0.28),
        borderWidth: CGFloat = DesignStroke.hairline,
        shadowed: Bool = false
    ) {
        view.backgroundColor = fill
        view.layer.cornerRadius = radius
        view.layer.cornerCurve = .continuous
        if let borderColor {
            view.layer.borderWidth = borderWidth
            view.layer.borderColor = borderColor.resolvedColor(with: view.traitCollection).cgColor
        } else {
            view.layer.borderWidth = 0
        }
        if shadowed {
            DesignShadow.softCard(on: view.layer)
        }
    }

    static func applyContinuousCorners(_ view: UIView, radius: CGFloat) {
        view.layer.cornerRadius = radius
        view.layer.cornerCurve = .continuous
    }

    /// Soft dashed “stitch” border like celebration banners (drawn into a shape layer).
    static func addStitchBorder(to view: UIView, color: UIColor = DesignPalette.walnutSoft.withAlphaComponent(0.45), inset: CGFloat = 6) {
        view.layer.sublayers?.filter { $0.name == "design.stitch" }.forEach { $0.removeFromSuperlayer() }
        let stitch = CAShapeLayer()
        stitch.name = "design.stitch"
        stitch.strokeColor = color.resolvedColor(with: view.traitCollection).cgColor
        stitch.fillColor = nil
        stitch.lineWidth = DesignStroke.stitch
        stitch.lineDashPattern = [4, 3]
        stitch.lineCap = .round
        let bounds = view.bounds.insetBy(dx: inset, dy: inset)
        guard bounds.width > 0, bounds.height > 0 else { return }
        let path = UIBezierPath(roundedRect: bounds, cornerRadius: max(4, view.layer.cornerRadius - inset * 0.4))
        stitch.path = path.cgPath
        view.layer.addSublayer(stitch)
    }

    static func stylePrimaryButton(_ button: UIButton, title: String? = nil) {
        if let title { button.setTitle(title, for: .normal) }
        button.titleLabel?.font = DesignTypography.buttonPrimary()
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.setTitleColor(DesignPalette.onAccent, for: .normal)
        button.backgroundColor = DesignPalette.warmOrange
        applyContinuousCorners(button, radius: DesignRadius.button)
        DesignShadow.softButton(on: button.layer)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 52).isActive = true
        DesignMotion.attachPressAnimation(to: button)
    }

    static func styleSecondaryButton(_ button: UIButton, title: String? = nil) {
        if let title { button.setTitle(title, for: .normal) }
        button.titleLabel?.font = DesignTypography.buttonSecondary()
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.setTitleColor(DesignPalette.walnut, for: .normal)
        button.backgroundColor = DesignPalette.honey
        applyContinuousCorners(button, radius: DesignRadius.button)
        DesignShadow.softButton(on: button.layer)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        DesignMotion.attachPressAnimation(to: button)
    }

    static func stylePillButton(_ button: UIButton, filled: Bool = true) {
        button.titleLabel?.font = DesignTypography.buttonPill()
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        applyContinuousCorners(button, radius: DesignRadius.pill)
        if filled {
            button.setTitleColor(DesignPalette.onAccent, for: .normal)
            button.backgroundColor = DesignPalette.warmOrange
        } else {
            button.setTitleColor(DesignPalette.walnut, for: .normal)
            button.backgroundColor = DesignPalette.card
            button.layer.borderWidth = DesignStroke.soft
            button.layer.borderColor = DesignPalette.mist.withAlphaComponent(0.4).cgColor
        }
        DesignShadow.softPill(on: button.layer)
        DesignMotion.attachPressAnimation(to: button)
    }

    static func styleSectionHeader(_ label: UILabel, text: String) {
        label.text = text.uppercased()
        label.font = DesignTypography.sectionHeader()
        label.textColor = DesignPalette.walnutSoft
        label.adjustsFontForContentSizeCategory = true
        label.accessibilityTraits = .header
    }

    static func makeReadableNavigationBarAppearance() -> UINavigationBarAppearance {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = DesignPalette.card
        appearance.backgroundEffect = nil
        appearance.shadowColor = DesignPalette.mist.withAlphaComponent(0.35)
        let titleAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: DesignPalette.walnut,
            .font: DesignTypography.headline()
        ]
        appearance.titleTextAttributes = titleAttributes
        appearance.largeTitleTextAttributes = titleAttributes
        return appearance
    }

    static func applyReadableNavigationBar(to navigationController: UINavigationController) {
        let appearance = makeReadableNavigationBarAppearance()
        let bar = navigationController.navigationBar
        bar.standardAppearance = appearance
        bar.scrollEdgeAppearance = appearance
        bar.compactAppearance = appearance
        if #available(iOS 15.0, *) {
            bar.compactScrollEdgeAppearance = appearance
        }
        bar.tintColor = DesignPalette.blueprint
        bar.isTranslucent = false
        bar.prefersLargeTitles = false
    }
}

// MARK: - Soft illustrated doodles

enum DesignArt {
    /// Soft rounded padlock for locked rows (replaces harsh system lock glyphs).
    static func softPadlock(pointSize: CGFloat = 28) -> UIImage {
        let size = CGSize(width: pointSize, height: pointSize)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        format.scale = UIScreen.main.scale
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            let bodyW = pointSize * 0.55
            let bodyH = pointSize * 0.42
            let bodyX = (pointSize - bodyW) / 2
            let bodyY = pointSize * 0.42
            let body = UIBezierPath(roundedRect: CGRect(x: bodyX, y: bodyY, width: bodyW, height: bodyH), cornerRadius: bodyH * 0.28)
            cg.setFillColor(DesignPalette.honey.cgColor)
            cg.addPath(body.cgPath)
            cg.fillPath()
            cg.setStrokeColor(DesignPalette.walnut.withAlphaComponent(0.55).cgColor)
            cg.setLineWidth(max(1.2, pointSize * 0.045))
            cg.addPath(body.cgPath)
            cg.strokePath()

            // Shackle
            let shackleR = bodyW * 0.28
            let midX = pointSize / 2
            let shackleY = bodyY + 2
            cg.setStrokeColor(DesignPalette.mist.cgColor)
            cg.setLineWidth(max(2.2, pointSize * 0.08))
            cg.setLineCap(.round)
            cg.addArc(
                center: CGPoint(x: midX, y: shackleY),
                radius: shackleR,
                startAngle: .pi,
                endAngle: 0,
                clockwise: false
            )
            cg.strokePath()

            // Keyhole
            let keyhole = UIBezierPath(
                ovalIn: CGRect(x: midX - pointSize * 0.05, y: bodyY + bodyH * 0.28, width: pointSize * 0.1, height: pointSize * 0.1)
            )
            cg.setFillColor(DesignPalette.walnut.withAlphaComponent(0.55).cgColor)
            cg.addPath(keyhole.cgPath)
            cg.fillPath()
            cg.fill(CGRect(x: midX - pointSize * 0.03, y: bodyY + bodyH * 0.42, width: pointSize * 0.06, height: bodyH * 0.28))
        }
    }

    /// Tiny twinkle doodle for empty / flourish accents.
    static func twinkle(pointSize: CGFloat = 16, color: UIColor = DesignPalette.honey) -> UIImage {
        let size = CGSize(width: pointSize, height: pointSize)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            let mid = CGPoint(x: pointSize / 2, y: pointSize / 2)
            cg.setStrokeColor(color.cgColor)
            cg.setLineWidth(max(1.2, pointSize * 0.1))
            cg.setLineCap(.round)
            let arm = pointSize * 0.38
            cg.move(to: CGPoint(x: mid.x, y: mid.y - arm))
            cg.addLine(to: CGPoint(x: mid.x, y: mid.y + arm))
            cg.move(to: CGPoint(x: mid.x - arm, y: mid.y))
            cg.addLine(to: CGPoint(x: mid.x + arm, y: mid.y))
            let diag = arm * 0.55
            cg.move(to: CGPoint(x: mid.x - diag, y: mid.y - diag))
            cg.addLine(to: CGPoint(x: mid.x + diag, y: mid.y + diag))
            cg.move(to: CGPoint(x: mid.x + diag, y: mid.y - diag))
            cg.addLine(to: CGPoint(x: mid.x - diag, y: mid.y + diag))
            cg.strokePath()
        }
    }
}

// MARK: - Settings layout (testable section order)

/// Canonical Jobsite Settings section order — Game Center above Purchases; About/Legal last.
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

    /// Stable order used by Settings UI and unit tests.
    static var displayOrder: [SettingsSectionID] {
        [.soundAndHaptics, .hammerSide, .gameCenter, .iCloud, .purchases, .about]
    }
}

enum SettingsAboutCopy {
    static let privacyTitle = "Privacy Policy"
    static let supportTitle = "Support"
    static let creditsTitle = "Credits"
    static let creditsBody = "Hammer! — a cozy woodshop idle clicker.\nIllustrated celebrations, soft workshop chrome, and Builder Bucks."
    static let restoreTitle = "Restore Purchases"
    static let restoreNote = "Restore recovers color packs and Pro Hammer. Supply crates are consumable and are not re-granted."

    static var supportURL: URL {
        URL(string: "https://nikuhluss.github.io/Hammer-Nail/support.html")!
    }

    static func versionLine(bundle: Bundle = .main) -> String {
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "Version \(version) (\(build))"
    }
}

// MARK: - Contrast helpers (WCAG)

enum DesignContrast {
    /// WCAG relative-luminance contrast ratio between two opaque sRGB colors.
    static func ratio(foreground: UIColor, background: UIColor) -> CGFloat {
        let fg = relativeLuminance(of: foreground)
        let bg = relativeLuminance(of: background)
        let lighter = max(fg, bg)
        let darker = min(fg, bg)
        return (lighter + 0.05) / (darker + 0.05)
    }

    private static func relativeLuminance(of color: UIColor) -> CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        let resolved = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        if resolved.getRed(&r, green: &g, blue: &b, alpha: &a) {
            return 0.2126 * linearize(r) + 0.7152 * linearize(g) + 0.0722 * linearize(b)
        }
        var white: CGFloat = 0
        if resolved.getWhite(&white, alpha: &a) {
            return linearize(white)
        }
        return 0
    }

    private static func linearize(_ channel: CGFloat) -> CGFloat {
        if channel <= 0.04045 { return channel / 12.92 }
        return pow((channel + 0.055) / 1.055, 2.4)
    }
}
