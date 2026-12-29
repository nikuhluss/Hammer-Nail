//
//  CelebrationIllustrationView.swift
//  Hammer + Nail
//
//  Shows a celebration's vector art with light motion: a pop-in, a gentle
//  bob, twinkling sparkles, and an unroll for the renovation blueprint.
//  Reduce Motion leaves the art still.
//

import UIKit
import QuartzCore

final class CelebrationIllustrationView: UIView {
    let artKind: CelebrationArtKind
    private let imageView = UIImageView()
    private var sparkles: [CAShapeLayer] = []
    private let reduceMotion: Bool
    private var didStartMotion = false

    private static let sparkleSpots: [(x: CGFloat, y: CGFloat, r: CGFloat)] = [
        (0.04, 0.10, 0.07), (0.97, 0.10, 0.06), (0.99, 0.34, 0.04), (0.01, 0.40, 0.04),
    ]

    init(artKind: CelebrationArtKind, reduceMotion: Bool = UIAccessibility.isReduceMotionEnabled) {
        self.artKind = artKind
        self.reduceMotion = reduceMotion
        super.init(frame: .zero)
        accessibilityIdentifier = "celebrationArt"
        isAccessibilityElement = false
        accessibilityElementsHidden = true
        isUserInteractionEnabled = false
        translatesAutoresizingMaskIntoConstraints = false

        imageView.image = UIImage(named: artKind.assetName)
        imageView.contentMode = .scaleAspectFit
        imageView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(imageView)
        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: topAnchor),
            imageView.bottomAnchor.constraint(equalTo: bottomAnchor),
            imageView.leadingAnchor.constraint(equalTo: leadingAnchor),
            imageView.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])

        if artKind.hasSparkles {
            for _ in Self.sparkleSpots {
                let sparkle = CAShapeLayer()
                sparkle.fillColor = UIColor.white.cgColor
                sparkle.strokeColor = Phase3Chrome.brassDark.cgColor
                sparkle.lineWidth = 1
                layer.addSublayer(sparkle)
                sparkles.append(sparkle)
            }
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    var hasArtwork: Bool { imageView.image != nil }

    var isAnimating: Bool {
        !(imageView.layer.animationKeys() ?? []).isEmpty
            || sparkles.contains { !($0.animationKeys() ?? []).isEmpty }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (sparkle, spot) in zip(sparkles, Self.sparkleSpots) {
            let r = min(bounds.width, bounds.height) * spot.r
            sparkle.bounds = CGRect(x: 0, y: 0, width: r * 2, height: r * 2)
            sparkle.position = CGPoint(x: bounds.width * spot.x, y: bounds.height * spot.y)
            sparkle.path = Self.sparklePath(radius: r).cgPath
        }
        CATransaction.commit()
        startMotionIfNeeded()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        setNeedsLayout()
    }

    private static func sparklePath(radius r: CGFloat) -> UIBezierPath {
        let c = CGPoint(x: r, y: r)
        let path = UIBezierPath()
        path.move(to: CGPoint(x: c.x, y: 0))
        for tip in [CGPoint(x: r * 2, y: r), CGPoint(x: r, y: r * 2), CGPoint(x: 0, y: r), CGPoint(x: r, y: 0)] {
            path.addQuadCurve(to: tip, controlPoint: c)
        }
        path.close()
        return path
    }

    private func startMotionIfNeeded() {
        guard !didStartMotion, !reduceMotion, window != nil, bounds.width > 0 else { return }
        didStartMotion = true

        let pop = CASpringAnimation(keyPath: "transform.scale")
        pop.fromValue = 0.5
        pop.toValue = 1
        pop.damping = 9
        pop.stiffness = 180
        pop.duration = pop.settlingDuration

        if artKind == .renovated {
            let unroll = CABasicAnimation(keyPath: "transform.scale.x")
            unroll.fromValue = 0.1
            unroll.toValue = 1
            unroll.duration = 0.6
            unroll.timingFunction = CAMediaTimingFunction(name: .easeOut)
            imageView.layer.add(unroll, forKey: "artUnroll")
        } else {
            imageView.layer.add(pop, forKey: "artPop")
        }

        let bob = CABasicAnimation(keyPath: "transform.translation.y")
        bob.fromValue = 0
        bob.toValue = -3
        bob.duration = 0.9
        bob.autoreverses = true
        bob.repeatCount = .infinity
        bob.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        imageView.layer.add(bob, forKey: "artBob")

        for (index, sparkle) in sparkles.enumerated() {
            let twinkle = CABasicAnimation(keyPath: "transform.scale")
            twinkle.fromValue = 0.35
            twinkle.toValue = 1.15
            twinkle.duration = 0.5 + Double(index) * 0.1
            twinkle.timeOffset = Double(index) * 0.17
            twinkle.autoreverses = true
            twinkle.repeatCount = .infinity
            sparkle.add(twinkle, forKey: "twinkle")
        }
    }
}
