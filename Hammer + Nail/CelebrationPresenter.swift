//
//  CelebrationPresenter.swift
//  Hammer + Nail
//
//  Presents illustrated celebration banners with a slide-in entrance,
//  sawdust / nail confetti, and haptics + knocks.
//  Respects Reduce Motion and Sound & Haptics settings.
//

import UIKit
import QuartzCore

enum CelebrationPresenter {
    static let toastID = "workshopCelebrationToast"
    private static let bannerID = "workshopCelebrationBanner"
    private static let flourishID = "workshopCelebrationFlourish"

    // MARK: - Public entry points

    /// Positioned toast (Golden Nail, daily stamp, subtle notes).
    static func show(
        _ content: CelebrationContent,
        in view: UIView,
        position: (UIView) -> NSLayoutConstraint
    ) {
        dismissExisting(in: view, id: toastID)
        let banner = makeBanner(content, in: view, identifier: toastID)
        view.addSubview(banner)
        NSLayoutConstraint.activate([position(banner)] + widthConstraints(for: banner, in: view))
        playFeedback(for: content)
        announce(content)
        animateIn(banner, in: view, content: content)
        scheduleDismiss(banner, content: content)
    }

    /// Top-of-screen job completion banner (queued by GameViewController).
    @discardableResult
    static func presentBanner(
        _ content: CelebrationContent,
        in view: UIView,
        below sibling: UIView?,
        under topAnchor: NSLayoutYAxisAnchor? = nil
    ) -> UIView {
        dismissExisting(in: view, id: bannerID)
        let banner = makeBanner(content, in: view, identifier: bannerID)
        if let sibling {
            view.insertSubview(banner, belowSubview: sibling)
        } else {
            view.addSubview(banner)
        }
        NSLayoutConstraint.activate(
            [banner.topAnchor.constraint(equalTo: topAnchor ?? view.safeAreaLayoutGuide.topAnchor, constant: 8)]
                + widthConstraints(for: banner, in: view)
        )
        announce(content)
        animateIn(banner, in: view, content: content)
        return banner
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

        let banner = makeBanner(content, in: view, identifier: "\(flourishID).card")
        dim.addSubview(banner)
        NSLayoutConstraint.activate([
            dim.topAnchor.constraint(equalTo: view.topAnchor),
            dim.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            dim.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            dim.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            banner.centerYAnchor.constraint(equalTo: dim.centerYAnchor),
        ] + widthConstraints(for: banner, in: dim))

        playFeedback(for: content)
        announce(content)
        dim.alpha = 0
        animateIn(banner, in: view, content: content)
        UIView.animate(withDuration: 0.28) { dim.alpha = 1 }

        guard !isPinnedForPreview else { return }
        // Screenshot runs hold it longer, because a busy build machine can take seconds to look.
        let hold = DemoScreenshotSeed.isEnabled ? 15 : content.intensity.holdSeconds
        DispatchQueue.main.asyncAfter(deadline: .now() + hold) {
            let reduce = UIAccessibility.isReduceMotionEnabled
            UIView.animate(withDuration: 0.28, animations: {
                dim.alpha = 0
                if !reduce { banner.transform = CGAffineTransform(translationX: 0, y: -24) }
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
        animateOut(banner, animated: animated, completion: completion)
    }

    // MARK: - Construction

    private static func makeBanner(_ content: CelebrationContent, in view: UIView, identifier: String) -> CelebrationBannerView {
        let traits = view.traitCollection
        let banner = CelebrationBannerView(
            content: content,
            isRegularWidth: traits.horizontalSizeClass == .regular,
            isAccessibilitySize: traits.preferredContentSizeCategory.isAccessibilityCategory
        )
        banner.accessibilityIdentifier = identifier
        return banner
    }

    /// Spans the phone width and stops growing on iPad.
    private static func widthConstraints(for banner: CelebrationBannerView, in view: UIView) -> [NSLayoutConstraint] {
        let regular = view.traitCollection.horizontalSizeClass == .regular
        let maxWidth: CGFloat
        switch banner.content.intensity {
        case .minor: maxWidth = regular ? 480 : 400
        case .medium: maxWidth = regular ? 560 : 460
        case .major: maxWidth = regular ? 480 : 400
        }
        let fill = banner.widthAnchor.constraint(equalToConstant: maxWidth)
        fill.priority = UILayoutPriority(999)
        return [
            fill,
            banner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            banner.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -16),
        ]
    }

    // MARK: - Confetti

    private static func attachConfetti(to banner: UIView, content: CelebrationContent) {
        let intensity = content.intensity
        guard intensity != .minor else { return }
        let emitter = CAEmitterLayer()
        emitter.name = "celebrationConfetti"
        emitter.emitterPosition = CGPoint(x: banner.bounds.midX, y: 6)
        emitter.emitterSize = CGSize(width: banner.bounds.width * 0.9, height: 1)
        emitter.emitterShape = .line
        emitter.beginTime = CACurrentMediaTime()

        let rate = intensity.confettiBirthRate
        var cells = [
            makeCell(contents: chipImage(color: ConstructionTheme.wood), birthRate: rate * 0.4, velocity: 150),
            makeCell(contents: chipImage(color: ConstructionTheme.safetyOrange), birthRate: rate * 0.25, velocity: 130),
            makeCell(contents: chipImage(color: ConstructionTheme.hardHat), birthRate: rate * 0.25, velocity: 170),
            makeCell(contents: nailChipImage(), birthRate: rate * 0.15, velocity: 160),
        ]
        if content.theme == .blueprint || content.theme == .stampGreen {
            cells.append(makeCell(contents: chipImage(color: Phase3Chrome.stampFill), birthRate: rate * 0.2, velocity: 150))
        }
        emitter.emitterCells = cells
        // Behind the banner so chips never cover the text.
        banner.layer.insertSublayer(emitter, at: 0)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { emitter.birthRate = 0 }
    }

    private static func makeCell(contents: CGImage?, birthRate: Float, velocity: CGFloat) -> CAEmitterCell {
        let cell = CAEmitterCell()
        cell.contents = contents
        cell.contentsScale = 2
        cell.birthRate = birthRate
        cell.lifetime = 1.5
        cell.lifetimeRange = 0.35
        cell.velocity = velocity
        cell.velocityRange = 60
        cell.emissionLongitude = -.pi / 2
        cell.emissionRange = .pi / 2
        cell.spin = 3
        cell.spinRange = 6
        cell.scale = 0.8
        cell.scaleRange = 0.3
        cell.alphaSpeed = -0.6
        cell.yAcceleration = 320
        return cell
    }

    private static func chipImage(color: UIColor) -> CGImage? {
        let size = CGSize(width: 10, height: 6)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        format.scale = 2
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            color.setFill()
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 1.5).fill()
        }.cgImage
    }

    private static func nailChipImage() -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        format.scale = 2
        return UIGraphicsImageRenderer(size: CGSize(width: 6, height: 12), format: format).image { _ in
            ConstructionTheme.steel.setFill()
            UIBezierPath(roundedRect: CGRect(x: 2, y: 2, width: 2, height: 10), cornerRadius: 1).fill()
            UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: 6, height: 3), cornerRadius: 1).fill()
        }.cgImage
    }

    // MARK: - Motion / feedback

    private static func animateIn(_ banner: UIView, in view: UIView, content: CelebrationContent) {
        view.layoutIfNeeded()
        banner.alpha = 0
        guard !UIAccessibility.isReduceMotionEnabled else {
            UIView.animate(withDuration: 0.2) { banner.alpha = 1 }
            return
        }
        let travel = max(view.bounds.width, 320)
        switch content.intensity {
        case .minor:
            banner.transform = CGAffineTransform(translationX: -travel * 0.5, y: 0)
        case .medium:
            banner.transform = CGAffineTransform(translationX: -travel, y: 0)
        case .major:
            // The pennant drops in on its rope.
            banner.transform = CGAffineTransform(translationX: 0, y: -max(view.bounds.height, 480) * 0.6)
        }
        UIView.animate(
            withDuration: content.intensity == .major ? 0.6 : 0.45,
            delay: 0,
            usingSpringWithDamping: 0.75,
            initialSpringVelocity: 0.6,
            options: [.allowUserInteraction]
        ) {
            banner.alpha = 1
            banner.transform = .identity
        }
        attachConfetti(to: banner, content: content)

        if content.intensity == .major {
            let shake = CAKeyframeAnimation(keyPath: "transform.translation.x")
            shake.values = [0, -6, 5, -3, 2, 0]
            shake.duration = 0.32
            shake.beginTime = CACurrentMediaTime() + 0.35
            banner.layer.add(shake, forKey: "hammerShake")
        }
    }

    private static func animateOut(_ banner: UIView, animated: Bool, completion: (() -> Void)? = nil) {
        let reduce = UIAccessibility.isReduceMotionEnabled || !animated
        let travel = banner.superview?.bounds.width ?? 320
        UIView.animate(withDuration: animated ? 0.25 : 0.01, delay: 0, options: [.curveEaseIn], animations: {
            banner.alpha = 0
            if !reduce { banner.transform = CGAffineTransform(translationX: travel * 0.6, y: 0) }
        }, completion: { _ in
            banner.removeFromSuperview()
            completion?()
        })
    }

    private static func scheduleDismiss(_ banner: UIView, content: CelebrationContent) {
        guard !isPinnedForPreview else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + content.intensity.holdSeconds) {
            animateOut(banner, animated: true)
        }
    }

    private static var isPinnedForPreview: Bool {
        DemoScreenshotSeed.celebrationBannerPreviewKind != nil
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
