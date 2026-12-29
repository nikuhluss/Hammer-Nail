//
//  CelebrationPresenter.swift
//  Hammer + Nail
//
//  Stylized workshop celebrations: plank ribbons, glowing badges,
//  sawdust / nail confetti, spring entrances, haptics + knocks.
//  Respects Reduce Motion and Sound & Haptics settings.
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
        let card = makeCard(content: content, identifier: toastID)
        view.addSubview(card)
        NSLayoutConstraint.activate([
            position(card),
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            card.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),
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
        let card = makeCard(content: content, identifier: bannerID)
        if let sibling {
            view.insertSubview(card, belowSubview: sibling)
        } else {
            view.addSubview(card)
        }
        NSLayoutConstraint.activate([
            card.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            card.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18),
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

        let card = makeCard(content: content, identifier: "\(flourishID).card")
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

    // MARK: - Card construction

    private static func makeCard(content: CelebrationContent, identifier: String) -> UIView {
        let theme = content.theme
        let card = UIView()
        card.accessibilityIdentifier = identifier
        card.backgroundColor = theme.cardFill
        card.layer.cornerRadius = 16
        card.layer.borderWidth = 2
        card.layer.borderColor = theme.border.cgColor
        card.layer.shadowColor = UIColor.black.cgColor
        card.layer.shadowOpacity = content.intensity == .minor ? 0.12 : 0.22
        card.layer.shadowRadius = content.intensity == .major ? 16 : 10
        card.layer.shadowOffset = CGSize(width: 0, height: 5)
        card.translatesAutoresizingMaskIntoConstraints = false
        card.isUserInteractionEnabled = false
        card.clipsToBounds = false

        // Plank / ribbon stamp header
        let ribbon = UIView()
        ribbon.backgroundColor = theme.ribbonFill
        ribbon.translatesAutoresizingMaskIntoConstraints = false
        ribbon.layer.cornerRadius = 8
        ribbon.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]

        let stamp = UILabel()
        stamp.text = content.stamp
        stamp.accessibilityIdentifier = "celebrationStamp"
        stamp.font = UIFont.systemFont(ofSize: content.intensity == .major ? 15 : 12, weight: .heavy)
        stamp.textColor = theme.ribbonInk
        stamp.textAlignment = .center
        stamp.adjustsFontForContentSizeCategory = true
        stamp.translatesAutoresizingMaskIntoConstraints = false
        // Slight letter-spacing for "stamped" lettering feel
        stamp.attributedText = NSAttributedString(
            string: content.stamp,
            attributes: [
                .font: UIFont.systemFont(ofSize: content.intensity == .major ? 15 : 12, weight: .heavy),
                .foregroundColor: theme.ribbonInk,
                .kern: 1.6
            ]
        )
        ribbon.addSubview(stamp)

        // Glowing badge
        let badgeWrap = UIView()
        badgeWrap.translatesAutoresizingMaskIntoConstraints = false
        let glow = UIView()
        glow.backgroundColor = theme.badgeFill.withAlphaComponent(0.35)
        glow.layer.cornerRadius = 28
        glow.translatesAutoresizingMaskIntoConstraints = false
        let badge = UIView()
        badge.backgroundColor = theme.badgeFill
        badge.layer.cornerRadius = 22
        badge.layer.borderWidth = 1.5
        badge.layer.borderColor = theme.border.withAlphaComponent(0.55).cgColor
        badge.translatesAutoresizingMaskIntoConstraints = false
        let icon = UIImageView(image: UIImage(systemName: content.symbolName))
        icon.tintColor = theme.badgeInk
        icon.contentMode = .scaleAspectFit
        icon.translatesAutoresizingMaskIntoConstraints = false
        badge.addSubview(icon)
        badgeWrap.addSubview(glow)
        badgeWrap.addSubview(badge)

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

        let stack = UIStackView(arrangedSubviews: [badgeWrap, title, body])
        stack.axis = .vertical
        stack.spacing = content.intensity == .major ? 10 : 6
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false

        card.addSubview(ribbon)
        card.addSubview(stack)

        let badgeSize: CGFloat = content.intensity == .major ? 52 : 44
        NSLayoutConstraint.activate([
            ribbon.topAnchor.constraint(equalTo: card.topAnchor),
            ribbon.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            ribbon.trailingAnchor.constraint(equalTo: card.trailingAnchor),

            stamp.topAnchor.constraint(equalTo: ribbon.topAnchor, constant: 7),
            stamp.bottomAnchor.constraint(equalTo: ribbon.bottomAnchor, constant: -7),
            stamp.leadingAnchor.constraint(equalTo: ribbon.leadingAnchor, constant: 12),
            stamp.trailingAnchor.constraint(equalTo: ribbon.trailingAnchor, constant: -12),

            stack.topAnchor.constraint(equalTo: ribbon.bottomAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14),

            glow.widthAnchor.constraint(equalToConstant: badgeSize + 12),
            glow.heightAnchor.constraint(equalToConstant: badgeSize + 12),
            glow.centerXAnchor.constraint(equalTo: badgeWrap.centerXAnchor),
            glow.centerYAnchor.constraint(equalTo: badgeWrap.centerYAnchor),

            badge.widthAnchor.constraint(equalToConstant: badgeSize),
            badge.heightAnchor.constraint(equalToConstant: badgeSize),
            badge.topAnchor.constraint(equalTo: badgeWrap.topAnchor),
            badge.bottomAnchor.constraint(equalTo: badgeWrap.bottomAnchor),
            badge.leadingAnchor.constraint(equalTo: badgeWrap.leadingAnchor),
            badge.trailingAnchor.constraint(equalTo: badgeWrap.trailingAnchor),

            icon.centerXAnchor.constraint(equalTo: badge.centerXAnchor),
            icon.centerYAnchor.constraint(equalTo: badge.centerYAnchor),
            icon.widthAnchor.constraint(equalToConstant: badgeSize * 0.48),
            icon.heightAnchor.constraint(equalToConstant: badgeSize * 0.48),
        ])

        if content.confettiAllowed {
            attachConfetti(to: card, intensity: content.intensity, theme: theme)
        }

        return card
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

        // Host above the card so particles spill outside the rounded rect.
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

        // Stop spawning after a short burst so the toast stays readable.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
            emitter.birthRate = 0
        }
        // Position emitter in card-local coords once laid out.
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
            view.transform = CGAffineTransform(translationX: 0, y: -16).scaledBy(x: scale, y: scale)
        } else {
            view.transform = CGAffineTransform(translationX: 0, y: 14).scaledBy(x: scale, y: scale)
        }
        UIView.animate(
            withDuration: content.intensity == .major ? 0.48 : 0.36,
            delay: 0,
            usingSpringWithDamping: 0.72,
            initialSpringVelocity: 0.7,
            options: [.allowUserInteraction]
        ) {
            view.alpha = 1
            view.transform = .identity
        }

        if content.intensity == .major {
            // Soft hammer-strike shake on the card.
            let shake = CAKeyframeAnimation(keyPath: "transform.translation.x")
            shake.values = [0, -6, 5, -3, 2, 0]
            shake.keyTimes = [0, 0.15, 0.35, 0.55, 0.75, 1]
            shake.duration = 0.32
            shake.beginTime = CACurrentMediaTime() + 0.12
            view.layer.add(shake, forKey: "hammerShake")
        }
    }

    private static func scheduleDismiss(_ view: UIView, content: CelebrationContent) {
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
