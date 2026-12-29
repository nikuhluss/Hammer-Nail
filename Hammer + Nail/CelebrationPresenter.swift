//
//  CelebrationPresenter.swift
//  Hammer + Nail
//
//  Stylized workshop celebration banners: hanging wooden signs with
//  notched ribbon stamps, event art, sawdust / nail confetti, spring
//  entrances, haptics + knocks. Respects Reduce Motion and Sound & Haptics.
//

import UIKit
import QuartzCore

enum CelebrationPresenter {
    private static let toastID = "workshopCelebrationToast"
    private static let bannerID = "workshopCelebrationBanner"
    private static let flourishID = "workshopCelebrationFlourish"

    // MARK: - Public entry points

    /// Positioned toast (Yard buys, Golden Nail, daily stamp, subtle notes).
    static func show(
        _ content: CelebrationContent,
        in view: UIView,
        position: (UIView) -> NSLayoutConstraint
    ) {
        dismissExisting(in: view, id: toastID)
        let card = makeBanner(content: content, identifier: toastID)
        view.addSubview(card)
        NSLayoutConstraint.activate([
            position(card),
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
            card.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: content.intensity == .major ? 460 : 420),
        ])
        playFeedback(for: content)
        announce(content)
        animateIn(card, content: content)
        scheduleDismiss(card, content: content)
    }

    /// Top-of-screen job completion banner (queued by GameViewController).
    @discardableResult
    static func presentBanner(
        _ content: CelebrationContent,
        in view: UIView,
        below sibling: UIView?
    ) -> UIView {
        dismissExisting(in: view, id: bannerID)
        let card = makeBanner(content: content, identifier: bannerID)
        if let sibling {
            view.insertSubview(card, belowSubview: sibling)
        } else {
            view.addSubview(card)
        }
        NSLayoutConstraint.activate([
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            card.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 560),
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
        ])
        announce(content)
        animateIn(card, content: content, fromTop: true)
        return card
    }

    /// Full-bleed dimmed flourish for Blueprint Renovation (and similar majors).
    static func presentFlourish(
        _ content: CelebrationContent,
        in view: UIView,
        completion: (() -> Void)? = nil
    ) {
        dismissExisting(in: view, id: flourishID)

        let dim = UIView()
        dim.accessibilityIdentifier = flourishID
        dim.backgroundColor = UIColor.black.withAlphaComponent(0.45)
        dim.translatesAutoresizingMaskIntoConstraints = false
        dim.isUserInteractionEnabled = false
        view.addSubview(dim)
        NSLayoutConstraint.activate([
            dim.topAnchor.constraint(equalTo: view.topAnchor),
            dim.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            dim.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dim.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])

        let card = makeBanner(content: content, identifier: "\(flourishID).card")
        dim.addSubview(card)
        NSLayoutConstraint.activate([
            card.centerXAnchor.constraint(equalTo: dim.centerXAnchor),
            card.centerYAnchor.constraint(equalTo: dim.centerYAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: dim.leadingAnchor, constant: 28),
            card.trailingAnchor.constraint(lessThanOrEqualTo: dim.trailingAnchor, constant: -28),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 440),
        ])

        playFeedback(for: content)
        announce(content)
        dim.alpha = 0
        animateIn(card, content: content)
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0.01 : 0.28) {
            dim.alpha = 1
        }

        // Banner preview launch arg keeps the flourish pinned for screenshots.
        guard DemoScreenshotSeed.celebrationBannerPreviewKind == nil else { return }
        let hold = content.intensity.holdSeconds
        DispatchQueue.main.asyncAfter(deadline: .now() + hold) {
            let reduce = UIAccessibility.isReduceMotionEnabled
            UIView.animate(withDuration: reduce ? 0.01 : 0.28, animations: {
                dim.alpha = 0
                card.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
            }, completion: { _ in
                dim.removeFromSuperview()
                completion?()
            })
        }
    }

    static func dismissBanner(_ banner: UIView?, animated: Bool, completion: (() -> Void)? = nil) {
        guard let banner else {
            completion?()
            return
        }
        let reduce = UIAccessibility.isReduceMotionEnabled || !animated
        UIView.animate(withDuration: reduce ? 0.01 : 0.22, animations: {
            banner.alpha = 0
            banner.transform = CGAffineTransform(translationX: 0, y: -10)
        }, completion: { _ in
            banner.removeFromSuperview()
            completion?()
        })
    }

    // MARK: - Banner construction

    /// Hanging wooden-sign banner: one continuous-corner chrome layer owns fill + border
    /// so the stroke radius always matches the fill. Notched ribbon stamp + event art on top.
    private static func makeBanner(content: CelebrationContent, identifier: String) -> UIView {
        let theme = content.theme

        // Shadow host stays unclipped so the drop shadow can spill.
        let host = UIView()
        host.accessibilityIdentifier = identifier
        host.backgroundColor = .clear
        host.translatesAutoresizingMaskIntoConstraints = false
        host.isUserInteractionEnabled = false
        host.layer.shadowColor = UIColor.black.cgColor
        host.layer.shadowOpacity = content.intensity == .minor ? 0.14 : 0.24
        host.layer.shadowRadius = content.intensity == .major ? 16 : 10
        host.layer.shadowOffset = CGSize(width: 0, height: 5)

        // Fill + stroke share one rounded path (stroke inset by half line width) so
        // corner radii never drift apart the way layer.borderWidth can with continuous curves.
        let chrome = MatchedCornerChromeView(
            fill: theme.cardFill,
            border: theme.border,
            borderWidth: 2.5,
            cornerRadius: content.intensity == .major ? 22 : 18
        )
        chrome.translatesAutoresizingMaskIntoConstraints = false

        // Decorative hanging ropes (drawn above the sign).
        let ropes = HangingRopeView(tint: theme.border)
        ropes.translatesAutoresizingMaskIntoConstraints = false
        ropes.isUserInteractionEnabled = false

        // Notched ribbon stamp with chevron tails (overhangs chrome sides).
        let ribbon = NotchedRibbonView(
            text: content.stamp,
            fill: theme.ribbonFill,
            ink: theme.ribbonInk,
            major: content.intensity == .major
        )
        ribbon.translatesAutoresizingMaskIntoConstraints = false
        ribbon.accessibilityIdentifier = "celebrationStamp"

        let art = CelebrationIllustrationView()
        art.artKind = content.artKind
        art.theme = theme
        art.translatesAutoresizingMaskIntoConstraints = false
        let artSize = content.intensity.artSize

        let title = UILabel()
        title.text = content.title
        title.font = content.intensity == .major
            ? ConstructionTheme.menuTitleFont()
            : ConstructionTheme.yardHeaderFont()
        title.textColor = theme.titleColor
        title.textAlignment = .center
        title.numberOfLines = 0
        title.adjustsFontForContentSizeCategory = true
        title.translatesAutoresizingMaskIntoConstraints = false

        let body = UILabel()
        body.text = content.message
        body.font = ConstructionTheme.yardBodyFont()
        body.textColor = theme.bodyColor
        body.textAlignment = .center
        body.numberOfLines = 0
        body.adjustsFontForContentSizeCategory = true
        body.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [art, title, body])
        stack.axis = .vertical
        stack.spacing = content.intensity == .major ? 10 : 6
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false

        chrome.addSubview(stack)
        host.addSubview(chrome)
        host.addSubview(ropes)
        host.addSubview(ribbon)

        let ribbonInset: CGFloat = 10
        NSLayoutConstraint.activate([
            ropes.topAnchor.constraint(equalTo: host.topAnchor),
            ropes.centerXAnchor.constraint(equalTo: host.centerXAnchor),
            ropes.widthAnchor.constraint(equalTo: chrome.widthAnchor, multiplier: 0.55),
            ropes.heightAnchor.constraint(equalToConstant: 14),

            chrome.topAnchor.constraint(equalTo: ropes.bottomAnchor, constant: -2),
            chrome.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 14),
            chrome.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -14),
            chrome.bottomAnchor.constraint(equalTo: host.bottomAnchor),

            ribbon.topAnchor.constraint(equalTo: chrome.topAnchor, constant: 12),
            ribbon.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 2),
            ribbon.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -2),
            ribbon.heightAnchor.constraint(equalToConstant: content.intensity == .major ? 34 : 28),

            stack.topAnchor.constraint(equalTo: ribbon.bottomAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: chrome.leadingAnchor, constant: ribbonInset + 6),
            stack.trailingAnchor.constraint(equalTo: chrome.trailingAnchor, constant: -(ribbonInset + 6)),
            stack.bottomAnchor.constraint(equalTo: chrome.bottomAnchor, constant: -16),

            art.widthAnchor.constraint(equalToConstant: artSize),
            art.heightAnchor.constraint(equalToConstant: artSize),
        ])

        if content.confettiAllowed {
            attachConfetti(to: host, intensity: content.intensity, theme: theme)
        }

        return host
    }

    // MARK: - Confetti

    private static func attachConfetti(to card: UIView, intensity: CelebrationIntensity, theme: CelebrationTheme) {
        guard intensity != .minor, !UIAccessibility.isReduceMotionEnabled else { return }
        let emitter = CAEmitterLayer()
        emitter.emitterPosition = CGPoint(x: UIScreen.main.bounds.midX, y: -4)
        emitter.emitterSize = CGSize(width: UIScreen.main.bounds.width * 0.7, height: 1)
        emitter.emitterShape = .line
        emitter.beginTime = CACurrentMediaTime()
        emitter.birthRate = 1

        let wood = makeCell(
            color: ConstructionTheme.wood,
            birthRate: intensity.confettiBirthRate * 0.45,
            velocity: 140,
            scale: 0.12
        )
        let sawdust = makeCell(
            color: ConstructionTheme.sawdust,
            birthRate: intensity.confettiBirthRate * 0.35,
            velocity: 110,
            scale: 0.08
        )
        let nail = makeCell(
            color: ConstructionTheme.steel,
            birthRate: intensity.confettiBirthRate * 0.15,
            velocity: 160,
            scale: 0.06,
            contents: nailChipImage()
        )
        var cells = [wood, sawdust, nail]
        if theme == .brass || theme == .blueprint {
            cells.append(makeCell(
                color: Phase3Chrome.brass,
                birthRate: intensity.confettiBirthRate * 0.2,
                velocity: 150,
                scale: 0.07
            ))
        }
        emitter.emitterCells = cells

        let host = UIView()
        host.isUserInteractionEnabled = false
        host.translatesAutoresizingMaskIntoConstraints = false
        host.layer.addSublayer(emitter)
        card.insertSubview(host, at: 0)
        NSLayoutConstraint.activate([
            host.topAnchor.constraint(equalTo: card.topAnchor, constant: -8),
            host.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            host.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            host.heightAnchor.constraint(equalToConstant: 8),
        ])

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            emitter.birthRate = 0
        }
        DispatchQueue.main.async {
            emitter.emitterPosition = CGPoint(x: card.bounds.midX, y: 2)
            emitter.emitterSize = CGSize(width: max(card.bounds.width - 20, 80), height: 1)
        }
    }

    private static func makeCell(
        color: UIColor,
        birthRate: Float,
        velocity: CGFloat,
        scale: CGFloat,
        contents: CGImage? = nil
    ) -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.birthRate = birthRate
        cell.lifetime = 1.4
        cell.lifetimeRange = 0.35
        cell.velocity = velocity
        cell.velocityRange = 50
        cell.emissionLongitude = .pi / 2
        cell.emissionRange = .pi / 3
        cell.spin = 3
        cell.spinRange = 6
        cell.scale = scale
        cell.scaleRange = scale * 0.4
        cell.alphaSpeed = -0.55
        cell.yAcceleration = 220
        if let contents {
            cell.contents = contents
            cell.color = UIColor.white.cgColor
        } else {
            cell.contents = chipImage(color: color)
            cell.color = UIColor.white.cgColor
        }
        return cell
    }

    private static func chipImage(color: UIColor) -> CGImage? {
        let size = CGSize(width: 10, height: 6)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            let path = UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 1.5)
            color.setFill()
            path.fill()
        }
        return image.cgImage
    }

    private static func nailChipImage() -> CGImage? {
        let size = CGSize(width: 4, height: 12)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            ConstructionTheme.steel.setFill()
            UIBezierPath(roundedRect: CGRect(x: 1, y: 2, width: 2, height: 9), cornerRadius: 1).fill()
            Phase3Chrome.brass.setFill()
            UIBezierPath(ovalIn: CGRect(x: 0.5, y: 0, width: 3, height: 3)).fill()
        }
        return image.cgImage
    }

    // MARK: - Motion / feedback

    private static func animateIn(_ view: UIView, content: CelebrationContent, fromTop: Bool = false) {
        let reduce = UIAccessibility.isReduceMotionEnabled
        view.alpha = 0
        if reduce {
            UIView.animate(withDuration: 0.01) { view.alpha = 1 }
            return
        }
        let scale = content.intensity.entranceScale
        if fromTop {
            // Ribbon slides in across the top.
            view.transform = CGAffineTransform(translationX: 0, y: -28).scaledBy(x: scale, y: scale)
        } else {
            view.transform = CGAffineTransform(translationX: 0, y: 18).scaledBy(x: scale, y: scale)
        }
        UIView.animate(
            withDuration: content.intensity == .major ? 0.48 : 0.38,
            delay: 0,
            usingSpringWithDamping: 0.72,
            initialSpringVelocity: 0.7,
            options: [.allowUserInteraction]
        ) {
            view.alpha = 1
            view.transform = .identity
        }

        if content.intensity == .major {
            let shake = CAKeyframeAnimation(keyPath: "transform.translation.x")
            shake.values = [0, -6, 5, -3, 2, 0]
            shake.keyTimes = [0, 0.15, 0.35, 0.55, 0.75, 1]
            shake.duration = 0.32
            shake.beginTime = CACurrentMediaTime() + 0.12
            view.layer.add(shake, forKey: "hammerShake")
        }
    }

    private static func scheduleDismiss(_ view: UIView, content: CelebrationContent) {
        // Banner preview launch arg keeps toasts pinned for screenshots.
        guard DemoScreenshotSeed.celebrationBannerPreviewKind == nil else { return }
        let reduce = UIAccessibility.isReduceMotionEnabled
        DispatchQueue.main.asyncAfter(deadline: .now() + content.intensity.holdSeconds) {
            UIView.animate(withDuration: reduce ? 0.01 : 0.22, animations: {
                view.alpha = 0
                view.transform = CGAffineTransform(scaleX: 0.96, y: 0.96)
            }, completion: { _ in view.removeFromSuperview() })
        }
    }

    private static func playFeedback(for content: CelebrationContent) {
        HammerFeedbackPlayer.shared.playCelebration(intensity: content.intensity)
    }

    private static func announce(_ content: CelebrationContent) {
        UIAccessibility.post(notification: .announcement, argument: content.accessibilityAnnouncement)
    }

    private static func dismissExisting(in view: UIView, id: String) {
        view.subviews.filter { $0.accessibilityIdentifier == id }.forEach { $0.removeFromSuperview() }
    }
}

private extension CelebrationContent {
    var confettiAllowed: Bool {
        intensity != .minor && !UIAccessibility.isReduceMotionEnabled
    }
}

// MARK: - Ribbon + rope chrome

/// Wooden-sign board whose fill and border are painted from one rounded path
/// (stroke inset by half the line width), so corner radii cannot drift apart.
private final class MatchedCornerChromeView: UIView {
    private let shape = CAShapeLayer()
    private let fill: UIColor
    private let border: UIColor
    private let lineWidth: CGFloat
    private let radius: CGFloat

    init(fill: UIColor, border: UIColor, borderWidth: CGFloat, cornerRadius: CGFloat) {
        self.fill = fill
        self.border = border
        self.lineWidth = borderWidth
        self.radius = cornerRadius
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        shape.fillColor = fill.cgColor
        shape.strokeColor = border.cgColor
        shape.lineWidth = borderWidth
        shape.lineJoin = .round
        shape.lineCap = .round
        layer.insertSublayer(shape, at: 0)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let half = lineWidth / 2
        // One path for fill + stroke. Inset by half the stroke so the painted
        // outer edge lands on `bounds` and both share identical corner geometry.
        let path = UIBezierPath(
            roundedRect: bounds.insetBy(dx: half, dy: half),
            cornerRadius: max(0, radius - half)
        ).cgPath
        shape.frame = bounds
        shape.path = path
    }
}

/// Classic notched ribbon / pennant stamp with chevron tails.
private final class NotchedRibbonView: UIView {
    private let label = UILabel()
    private let fillLayer = CAShapeLayer()
    private let fill: UIColor
    private let ink: UIColor
    private let major: Bool

    init(text: String, fill: UIColor, ink: UIColor, major: Bool) {
        self.fill = fill
        self.ink = ink
        self.major = major
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        layer.insertSublayer(fillLayer, at: 0)
        fillLayer.fillColor = fill.cgColor

        label.attributedText = NSAttributedString(
            string: text,
            attributes: [
                .font: UIFont.systemFont(ofSize: major ? 15 : 12, weight: .heavy),
                .foregroundColor: ink,
                .kern: 1.6
            ]
        )
        label.textAlignment = .center
        label.adjustsFontForContentSizeCategory = true
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            label.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 28),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -28),
        ])
        // Expose stamp text to VoiceOver / UITests via the ribbon itself.
        isAccessibilityElement = true
        accessibilityLabel = text
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        fillLayer.path = ribbonPath(in: bounds).cgPath
    }

    private func ribbonPath(in rect: CGRect) -> UIBezierPath {
        let insetY: CGFloat = 2
        let body = rect.insetBy(dx: 18, dy: insetY)
        let notch: CGFloat = 12
        let path = UIBezierPath()
        // Left chevron tail
        path.move(to: CGPoint(x: body.minX, y: body.minY))
        path.addLine(to: CGPoint(x: rect.minX + 2, y: body.midY))
        path.addLine(to: CGPoint(x: body.minX, y: body.maxY))
        // Bottom edge to right
        path.addLine(to: CGPoint(x: body.maxX, y: body.maxY))
        // Right chevron tail
        path.addLine(to: CGPoint(x: rect.maxX - 2, y: body.midY))
        path.addLine(to: CGPoint(x: body.maxX, y: body.minY))
        path.close()
        _ = notch
        return path
    }
}

/// Tiny hanging-rope loops above the wooden sign.
private final class HangingRopeView: UIView {
    private let tint: UIColor
    private let left = CAShapeLayer()
    private let right = CAShapeLayer()

    init(tint: UIColor) {
        self.tint = tint
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        for layer in [left, right] {
            layer.strokeColor = tint.withAlphaComponent(0.75).cgColor
            layer.fillColor = UIColor.clear.cgColor
            layer.lineWidth = 2
            layer.lineCap = .round
            self.layer.addSublayer(layer)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        left.path = ropePath(centerX: w * 0.28).cgPath
        right.path = ropePath(centerX: w * 0.72).cgPath
    }

    private func ropePath(centerX: CGFloat) -> UIBezierPath {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: centerX - 6, y: bounds.maxY))
        path.addQuadCurve(
            to: CGPoint(x: centerX + 6, y: bounds.maxY),
            controlPoint: CGPoint(x: centerX, y: bounds.minY)
        )
        return path
    }
}
