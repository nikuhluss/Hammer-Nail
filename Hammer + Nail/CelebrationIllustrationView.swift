//
//  CelebrationIllustrationView.swift
//  Hammer + Nail
//
//  Cute woodshop vector illustrations for celebration banners.
//  Drawn with UIBezierPath / CAShapeLayer; light bob + sparkle when motion is allowed.
//

import UIKit
import QuartzCore

final class CelebrationIllustrationView: UIView {
    var artKind: CelebrationArtKind = .subtle {
        didSet { setNeedsDisplay() }
    }

    var theme: CelebrationTheme = .kraft {
        didSet { setNeedsDisplay() }
    }

    private let sparkleHost = UIView()
    private var didStartMotion = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
        isAccessibilityElement = false
        sparkleHost.isUserInteractionEnabled = false
        sparkleHost.translatesAutoresizingMaskIntoConstraints = false
        addSubview(sparkleHost)
        NSLayoutConstraint.activate([
            sparkleHost.topAnchor.constraint(equalTo: topAnchor),
            sparkleHost.bottomAnchor.constraint(equalTo: bottomAnchor),
            sparkleHost.leadingAnchor.constraint(equalTo: leadingAnchor),
            sparkleHost.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let bounds = rect.insetBy(dx: 4, dy: 4)
        switch artKind {
        case .job(let jobID):
            drawJob(jobID: jobID, in: bounds, context: ctx)
        case .achievement:
            drawTrophy(in: bounds, context: ctx)
        case .yardPurchase(let success):
            drawYardPurchase(success: success, in: bounds, context: ctx)
        case .foremanRush:
            drawForemanRush(in: bounds, context: ctx)
        case .goldenNail:
            drawGoldenNail(in: bounds, context: ctx)
        case .toolboxStamp:
            drawToolbox(in: bounds, context: ctx)
        case .supplyCrate:
            drawSupplyCrate(in: bounds, context: ctx)
        case .welcomeBack:
            drawWelcomeBack(in: bounds, context: ctx)
        case .renovated:
            drawRenovated(in: bounds, context: ctx)
        case .workshop:
            drawWorkshopHorn(in: bounds, context: ctx)
        case .subtle:
            drawSubtleNote(in: bounds, context: ctx)
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        startMotionIfNeeded()
    }

    func startMotionIfNeeded() {
        guard window != nil, !didStartMotion else { return }
        didStartMotion = true
        guard !UIAccessibility.isReduceMotionEnabled else { return }

        let bob = CABasicAnimation(keyPath: "transform.translation.y")
        bob.fromValue = 0
        bob.toValue = -3.5
        bob.duration = 1.15
        bob.autoreverses = true
        bob.repeatCount = .infinity
        bob.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(bob, forKey: "artBob")

        attachSparkles()
    }

    // MARK: - Jobs

    private func drawJob(jobID: String?, in rect: CGRect, context: CGContext) {
        let id = jobID ?? "picnic"
        switch id {
        case "picnic": drawPicnicTable(in: rect, context: context)
        case "kitchen": drawKitchenWall(in: rect, context: context)
        case "barn": drawBarn(in: rect, context: context)
        case "tinyhouse": drawTinyHouse(in: rect, context: context)
        case "cabin": drawCabin(in: rect, context: context)
        case "birdhouse": drawBirdhouse(in: rect, context: context)
        case "fence": drawFence(in: rect, context: context)
        case "deck": drawDeck(in: rect, context: context)
        case "shed": drawShed(in: rect, context: context)
        case "treehouse": drawTreehouse(in: rect, context: context)
        case "picture": drawPictureFrame(in: rect, context: context)
        case "porch": drawPorchStep(in: rect, context: context)
        case "closet": drawCloset(in: rect, context: context)
        default: drawPicnicTable(in: rect, context: context)
        }
        drawSmilingHammerMascot(near: CGPoint(x: rect.maxX - rect.width * 0.18, y: rect.maxY - rect.height * 0.12), scale: rect.width * 0.22, context: context)
    }

    private func drawPicnicTable(in rect: CGRect, context: CGContext) {
        let wood = ConstructionTheme.wood
        let dark = ConstructionTheme.darkWood
        let top = CGRect(x: rect.minX + rect.width * 0.12, y: rect.midY - rect.height * 0.08, width: rect.width * 0.76, height: rect.height * 0.14)
        fillRoundRect(top, radius: 4, color: wood, context: context)
        // Legs
        for x in [0.22, 0.72] as [CGFloat] {
            fillRoundRect(CGRect(x: rect.minX + rect.width * x, y: top.maxY, width: rect.width * 0.06, height: rect.height * 0.28), radius: 2, color: dark, context: context)
        }
        // Benches
        for yOff in [-0.22, 0.22] as [CGFloat] {
            let bench = CGRect(x: rect.minX + rect.width * 0.08, y: rect.midY + rect.height * yOff, width: rect.width * 0.84, height: rect.height * 0.08)
            fillRoundRect(bench, radius: 3, color: wood.withAlphaComponent(0.9), context: context)
        }
    }

    private func drawKitchenWall(in rect: CGRect, context: CGContext) {
        fillRoundRect(rect.insetBy(dx: rect.width * 0.12, dy: rect.height * 0.1), radius: 6, color: ConstructionTheme.cardFill, context: context)
        let window = CGRect(x: rect.midX - rect.width * 0.18, y: rect.minY + rect.height * 0.22, width: rect.width * 0.36, height: rect.height * 0.34)
        fillRoundRect(window, radius: 4, color: Phase3Chrome.blueprintNavy.withAlphaComponent(0.35), context: context)
        strokeRoundRect(window, radius: 4, color: ConstructionTheme.darkWood, width: 2, context: context)
        // Cross muntins
        context.setStrokeColor(ConstructionTheme.darkWood.cgColor)
        context.setLineWidth(1.5)
        context.move(to: CGPoint(x: window.midX, y: window.minY))
        context.addLine(to: CGPoint(x: window.midX, y: window.maxY))
        context.move(to: CGPoint(x: window.minX, y: window.midY))
        context.addLine(to: CGPoint(x: window.maxX, y: window.midY))
        context.strokePath()
    }

    private func drawBarn(in rect: CGRect, context: CGContext) {
        let body = UIBezierPath()
        body.move(to: CGPoint(x: rect.minX + rect.width * 0.18, y: rect.maxY - rect.height * 0.12))
        body.addLine(to: CGPoint(x: rect.minX + rect.width * 0.18, y: rect.midY))
        body.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.12))
        body.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.18, y: rect.midY))
        body.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.18, y: rect.maxY - rect.height * 0.12))
        body.close()
        ConstructionTheme.safetyOrange.setFill()
        body.fill()
        ConstructionTheme.darkWood.setStroke()
        body.lineWidth = 2
        body.stroke()
        // Door
        fillRoundRect(CGRect(x: rect.midX - rect.width * 0.1, y: rect.maxY - rect.height * 0.38, width: rect.width * 0.2, height: rect.height * 0.26), radius: 3, color: ConstructionTheme.darkWood, context: context)
    }

    private func drawTinyHouse(in rect: CGRect, context: CGContext) {
        fillRoundRect(CGRect(x: rect.minX + rect.width * 0.22, y: rect.midY - rect.height * 0.05, width: rect.width * 0.56, height: rect.height * 0.42), radius: 4, color: ConstructionTheme.wood, context: context)
        let roof = UIBezierPath()
        roof.move(to: CGPoint(x: rect.minX + rect.width * 0.16, y: rect.midY))
        roof.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.12))
        roof.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.16, y: rect.midY))
        roof.close()
        ConstructionTheme.darkWood.setFill()
        roof.fill()
        fillRoundRect(CGRect(x: rect.midX - rect.width * 0.08, y: rect.maxY - rect.height * 0.32, width: rect.width * 0.16, height: rect.height * 0.2), radius: 2, color: Phase3Chrome.brass, context: context)
    }

    private func drawCabin(in rect: CGRect, context: CGContext) {
        fillRoundRect(CGRect(x: rect.minX + rect.width * 0.16, y: rect.midY - rect.height * 0.02, width: rect.width * 0.68, height: rect.height * 0.4), radius: 3, color: ConstructionTheme.wood, context: context)
        let roof = UIBezierPath()
        roof.move(to: CGPoint(x: rect.minX + rect.width * 0.1, y: rect.midY + rect.height * 0.02))
        roof.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.14))
        roof.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.1, y: rect.midY + rect.height * 0.02))
        roof.close()
        ConstructionTheme.darkWood.setFill()
        roof.fill()
        // Chimney + smoke
        fillRoundRect(CGRect(x: rect.maxX - rect.width * 0.32, y: rect.minY + rect.height * 0.18, width: rect.width * 0.1, height: rect.height * 0.2), radius: 1, color: ConstructionTheme.steel, context: context)
        context.setFillColor(UIColor.white.withAlphaComponent(0.55).cgColor)
        context.fillEllipse(in: CGRect(x: rect.maxX - rect.width * 0.34, y: rect.minY + rect.height * 0.06, width: rect.width * 0.12, height: rect.height * 0.08))
    }

    private func drawBirdhouse(in rect: CGRect, context: CGContext) {
        fillRoundRect(CGRect(x: rect.midX - rect.width * 0.18, y: rect.midY - rect.height * 0.05, width: rect.width * 0.36, height: rect.height * 0.4), radius: 4, color: ConstructionTheme.hardHat, context: context)
        let roof = UIBezierPath()
        roof.move(to: CGPoint(x: rect.midX - rect.width * 0.26, y: rect.midY))
        roof.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.16))
        roof.addLine(to: CGPoint(x: rect.midX + rect.width * 0.26, y: rect.midY))
        roof.close()
        ConstructionTheme.darkWood.setFill()
        roof.fill()
        context.setFillColor(ConstructionTheme.darkWood.cgColor)
        context.fillEllipse(in: CGRect(x: rect.midX - rect.width * 0.07, y: rect.midY + rect.height * 0.05, width: rect.width * 0.14, height: rect.height * 0.14))
    }

    private func drawFence(in rect: CGRect, context: CGContext) {
        ConstructionTheme.wood.setFill()
        for i in 0..<5 {
            let x = rect.minX + rect.width * (0.14 + CGFloat(i) * 0.15)
            let path = UIBezierPath(
                roundedRect: CGRect(x: x, y: rect.minY + rect.height * 0.18, width: rect.width * 0.1, height: rect.height * 0.55),
                cornerRadius: 3
            )
            path.fill()
        }
        fillRoundRect(CGRect(x: rect.minX + rect.width * 0.12, y: rect.midY, width: rect.width * 0.76, height: rect.height * 0.08), radius: 2, color: ConstructionTheme.darkWood, context: context)
    }

    private func drawDeck(in rect: CGRect, context: CGContext) {
        for i in 0..<4 {
            let y = rect.minY + rect.height * (0.28 + CGFloat(i) * 0.14)
            fillRoundRect(CGRect(x: rect.minX + rect.width * 0.12, y: y, width: rect.width * 0.76, height: rect.height * 0.1), radius: 2, color: ConstructionTheme.wood, context: context)
        }
    }

    private func drawShed(in rect: CGRect, context: CGContext) {
        fillRoundRect(CGRect(x: rect.minX + rect.width * 0.18, y: rect.midY - rect.height * 0.08, width: rect.width * 0.64, height: rect.height * 0.46), radius: 3, color: ConstructionTheme.wood, context: context)
        let roof = UIBezierPath()
        roof.move(to: CGPoint(x: rect.minX + rect.width * 0.12, y: rect.midY - rect.height * 0.05))
        roof.addLine(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.14))
        roof.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.12, y: rect.midY - rect.height * 0.05))
        roof.close()
        ConstructionTheme.darkWood.setFill()
        roof.fill()
    }

    private func drawTreehouse(in rect: CGRect, context: CGContext) {
        // Trunk
        fillRoundRect(CGRect(x: rect.midX - rect.width * 0.05, y: rect.midY, width: rect.width * 0.1, height: rect.height * 0.4), radius: 2, color: ConstructionTheme.darkWood, context: context)
        // Canopy
        context.setFillColor(Phase3Chrome.stampFill.withAlphaComponent(0.85).cgColor)
        context.fillEllipse(in: CGRect(x: rect.midX - rect.width * 0.28, y: rect.minY + rect.height * 0.08, width: rect.width * 0.56, height: rect.height * 0.42))
        // Platform
        fillRoundRect(CGRect(x: rect.midX - rect.width * 0.22, y: rect.midY - rect.height * 0.02, width: rect.width * 0.44, height: rect.height * 0.1), radius: 2, color: ConstructionTheme.wood, context: context)
    }

    private func drawPictureFrame(in rect: CGRect, context: CGContext) {
        strokeRoundRect(rect.insetBy(dx: rect.width * 0.18, dy: rect.height * 0.16), radius: 4, color: ConstructionTheme.darkWood, width: 6, context: context)
        fillRoundRect(rect.insetBy(dx: rect.width * 0.26, dy: rect.height * 0.24), radius: 2, color: Phase3Chrome.blueprintNavy.withAlphaComponent(0.25), context: context)
    }

    private func drawPorchStep(in rect: CGRect, context: CGContext) {
        fillRoundRect(CGRect(x: rect.minX + rect.width * 0.16, y: rect.midY + rect.height * 0.05, width: rect.width * 0.68, height: rect.height * 0.16), radius: 3, color: ConstructionTheme.wood, context: context)
        fillRoundRect(CGRect(x: rect.minX + rect.width * 0.22, y: rect.midY + rect.height * 0.22, width: rect.width * 0.56, height: rect.height * 0.14), radius: 3, color: ConstructionTheme.darkWood, context: context)
    }

    private func drawCloset(in rect: CGRect, context: CGContext) {
        strokeRoundRect(rect.insetBy(dx: rect.width * 0.2, dy: rect.height * 0.12), radius: 3, color: ConstructionTheme.darkWood, width: 3, context: context)
        context.setStrokeColor(ConstructionTheme.wood.cgColor)
        context.setLineWidth(2)
        context.move(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.12))
        context.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - rect.height * 0.12))
        context.strokePath()
    }

    // MARK: - Other moments

    private func drawTrophy(in rect: CGRect, context: CGContext) {
        let cup = UIBezierPath(
            roundedRect: CGRect(x: rect.midX - rect.width * 0.16, y: rect.minY + rect.height * 0.18, width: rect.width * 0.32, height: rect.height * 0.32),
            cornerRadius: 8
        )
        Phase3Chrome.brass.setFill()
        cup.fill()
        fillRoundRect(CGRect(x: rect.midX - rect.width * 0.05, y: rect.midY, width: rect.width * 0.1, height: rect.height * 0.18), radius: 2, color: Phase3Chrome.brassDark, context: context)
        fillRoundRect(CGRect(x: rect.midX - rect.width * 0.18, y: rect.maxY - rect.height * 0.22, width: rect.width * 0.36, height: rect.height * 0.1), radius: 3, color: ConstructionTheme.darkWood, context: context)
        // Sparkle ticks
        context.setStrokeColor(Phase3Chrome.brassLight.cgColor)
        context.setLineWidth(2)
        context.setLineCap(.round)
        for angle in [(-0.7), (-0.2), 0.35, 0.85] as [CGFloat] {
            let c = CGPoint(x: rect.midX + cos(angle) * rect.width * 0.38, y: rect.minY + rect.height * 0.28 + sin(angle) * rect.height * 0.2)
            context.move(to: CGPoint(x: c.x - 4, y: c.y))
            context.addLine(to: CGPoint(x: c.x + 4, y: c.y))
            context.move(to: CGPoint(x: c.x, y: c.y - 4))
            context.addLine(to: CGPoint(x: c.x, y: c.y + 4))
        }
        context.strokePath()
    }

    private func drawYardPurchase(success: Bool, in rect: CGRect, context: CGContext) {
        if success {
            // Handle / hammer popping in
            fillRoundRect(CGRect(x: rect.midX - rect.width * 0.08, y: rect.minY + rect.height * 0.2, width: rect.width * 0.16, height: rect.height * 0.48), radius: 4, color: ConstructionTheme.wood, context: context)
            fillRoundRect(CGRect(x: rect.midX - rect.width * 0.22, y: rect.minY + rect.height * 0.14, width: rect.width * 0.44, height: rect.height * 0.18), radius: 5, color: ConstructionTheme.steel, context: context)
            context.setFillColor(ConstructionTheme.hardHat.cgColor)
            context.fillEllipse(in: CGRect(x: rect.maxX - rect.width * 0.28, y: rect.minY + rect.height * 0.08, width: rect.width * 0.16, height: rect.height * 0.16))
        } else {
            let path = UIBezierPath()
            path.move(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.12))
            path.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.18, y: rect.maxY - rect.height * 0.18))
            path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.18, y: rect.maxY - rect.height * 0.18))
            path.close()
            ConstructionTheme.hardHat.setFill()
            path.fill()
            ConstructionTheme.ink.setFill()
            UIFont.systemFont(ofSize: rect.height * 0.28, weight: .black)
                .withSize(rect.height * 0.28)
            let bang = "!" as NSString
            bang.draw(in: CGRect(x: rect.midX - 6, y: rect.midY - 4, width: 20, height: 28), withAttributes: [
                .font: UIFont.systemFont(ofSize: rect.height * 0.28, weight: .black),
                .foregroundColor: ConstructionTheme.ink
            ])
        }
    }

    private func drawForemanRush(in rect: CGRect, context: CGContext) {
        let bolt = UIBezierPath()
        bolt.move(to: CGPoint(x: rect.midX + rect.width * 0.08, y: rect.minY + rect.height * 0.12))
        bolt.addLine(to: CGPoint(x: rect.midX - rect.width * 0.08, y: rect.midY))
        bolt.addLine(to: CGPoint(x: rect.midX + rect.width * 0.02, y: rect.midY))
        bolt.addLine(to: CGPoint(x: rect.midX - rect.width * 0.1, y: rect.maxY - rect.height * 0.12))
        bolt.addLine(to: CGPoint(x: rect.midX + rect.width * 0.14, y: rect.midY + rect.height * 0.05))
        bolt.addLine(to: CGPoint(x: rect.midX + rect.width * 0.02, y: rect.midY + rect.height * 0.05))
        bolt.close()
        Phase3Chrome.brass.setFill()
        bolt.fill()
    }

    private func drawGoldenNail(in rect: CGRect, context: CGContext) {
        let shaft = UIBezierPath(roundedRect: CGRect(x: rect.midX - rect.width * 0.05, y: rect.minY + rect.height * 0.22, width: rect.width * 0.1, height: rect.height * 0.52), cornerRadius: 3)
        Phase3Chrome.brass.setFill()
        shaft.fill()
        context.setFillColor(Phase3Chrome.brassLight.cgColor)
        context.fillEllipse(in: CGRect(x: rect.midX - rect.width * 0.12, y: rect.minY + rect.height * 0.12, width: rect.width * 0.24, height: rect.height * 0.16))
        // Shine
        context.setStrokeColor(UIColor.white.withAlphaComponent(0.85).cgColor)
        context.setLineWidth(2)
        context.move(to: CGPoint(x: rect.midX - 2, y: rect.minY + rect.height * 0.3))
        context.addLine(to: CGPoint(x: rect.midX - 2, y: rect.minY + rect.height * 0.55))
        context.strokePath()
    }

    private func drawToolbox(in rect: CGRect, context: CGContext) {
        fillRoundRect(CGRect(x: rect.minX + rect.width * 0.16, y: rect.midY - rect.height * 0.05, width: rect.width * 0.68, height: rect.height * 0.4), radius: 6, color: Phase3Chrome.stampFill, context: context)
        fillRoundRect(CGRect(x: rect.midX - rect.width * 0.12, y: rect.midY - rect.height * 0.18, width: rect.width * 0.24, height: rect.height * 0.14), radius: 4, color: ConstructionTheme.darkWood, context: context)
        // Stamp check
        context.setStrokeColor(UIColor.white.cgColor)
        context.setLineWidth(3)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.move(to: CGPoint(x: rect.midX - rect.width * 0.1, y: rect.midY + rect.height * 0.12))
        context.addLine(to: CGPoint(x: rect.midX - rect.width * 0.02, y: rect.midY + rect.height * 0.22))
        context.addLine(to: CGPoint(x: rect.midX + rect.width * 0.14, y: rect.midY + rect.height * 0.02))
        context.strokePath()
    }

    private func drawSupplyCrate(in rect: CGRect, context: CGContext) {
        fillRoundRect(CGRect(x: rect.minX + rect.width * 0.18, y: rect.midY, width: rect.width * 0.64, height: rect.height * 0.36), radius: 4, color: ConstructionTheme.wood, context: context)
        // Open lid
        let lid = UIBezierPath()
        lid.move(to: CGPoint(x: rect.minX + rect.width * 0.16, y: rect.midY + 2))
        lid.addLine(to: CGPoint(x: rect.minX + rect.width * 0.28, y: rect.minY + rect.height * 0.18))
        lid.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.22, y: rect.minY + rect.height * 0.18))
        lid.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.16, y: rect.midY + 2))
        lid.close()
        ConstructionTheme.darkWood.setFill()
        lid.fill()
        // Goodies peeking out
        context.setFillColor(Phase3Chrome.brass.cgColor)
        context.fillEllipse(in: CGRect(x: rect.midX - rect.width * 0.08, y: rect.midY - rect.height * 0.08, width: rect.width * 0.16, height: rect.height * 0.14))
        context.setFillColor(ConstructionTheme.hardHat.cgColor)
        context.fillEllipse(in: CGRect(x: rect.midX + rect.width * 0.06, y: rect.midY - rect.height * 0.02, width: rect.width * 0.12, height: rect.height * 0.12))
    }

    private func drawWelcomeBack(in rect: CGRect, context: CGContext) {
        // Sunrise arc
        context.setFillColor(ConstructionTheme.hardHat.withAlphaComponent(0.9).cgColor)
        context.fillEllipse(in: CGRect(x: rect.midX - rect.width * 0.18, y: rect.minY + rect.height * 0.12, width: rect.width * 0.36, height: rect.height * 0.36))
        // Workshop silhouette
        fillRoundRect(CGRect(x: rect.minX + rect.width * 0.14, y: rect.midY + rect.height * 0.05, width: rect.width * 0.72, height: rect.height * 0.32), radius: 3, color: ConstructionTheme.darkWood, context: context)
        // Clock face
        context.setFillColor(Phase3Chrome.clipboard.cgColor)
        context.fillEllipse(in: CGRect(x: rect.maxX - rect.width * 0.34, y: rect.minY + rect.height * 0.14, width: rect.width * 0.26, height: rect.height * 0.26))
        context.setStrokeColor(ConstructionTheme.ink.cgColor)
        context.setLineWidth(2)
        let clock = CGRect(x: rect.maxX - rect.width * 0.34, y: rect.minY + rect.height * 0.14, width: rect.width * 0.26, height: rect.height * 0.26)
        context.strokeEllipse(in: clock)
        context.move(to: CGPoint(x: clock.midX, y: clock.midY))
        context.addLine(to: CGPoint(x: clock.midX, y: clock.minY + 6))
        context.move(to: CGPoint(x: clock.midX, y: clock.midY))
        context.addLine(to: CGPoint(x: clock.midX + 8, y: clock.midY + 2))
        context.strokePath()
    }

    private func drawRenovated(in rect: CGRect, context: CGContext) {
        // Unrolled blueprint sheet
        let sheet = CGRect(x: rect.minX + rect.width * 0.08, y: rect.minY + rect.height * 0.28, width: rect.width * 0.58, height: rect.height * 0.48)
        fillRoundRect(sheet, radius: 5, color: UIColor(red: 0.22, green: 0.42, blue: 0.72, alpha: 1), context: context)
        context.setStrokeColor(Phase3Chrome.brass.withAlphaComponent(0.85).cgColor)
        context.setLineWidth(1.2)
        for i in 1..<4 {
            let y = sheet.minY + CGFloat(i) * sheet.height * 0.22
            context.move(to: CGPoint(x: sheet.minX + 8, y: y))
            context.addLine(to: CGPoint(x: sheet.maxX - 8, y: y))
        }
        context.move(to: CGPoint(x: sheet.minX + sheet.width * 0.35, y: sheet.minY + 8))
        context.addLine(to: CGPoint(x: sheet.minX + sheet.width * 0.35, y: sheet.maxY - 8))
        context.strokePath()
        // Roll curl on the right edge of the sheet
        context.setFillColor(Phase3Chrome.brass.cgColor)
        context.fillEllipse(in: CGRect(x: sheet.maxX - rect.width * 0.04, y: sheet.minY - 4, width: rect.width * 0.14, height: sheet.height + 8))
        context.setFillColor(Phase3Chrome.brassDark.cgColor)
        context.fillEllipse(in: CGRect(x: sheet.maxX - rect.width * 0.01, y: sheet.minY + 4, width: rect.width * 0.08, height: sheet.height - 8))
        // Fresh job-site cabin peeking past the roll
        let house = CGRect(x: rect.maxX - rect.width * 0.34, y: rect.maxY - rect.height * 0.42, width: rect.width * 0.26, height: rect.height * 0.22)
        fillRoundRect(house, radius: 2, color: ConstructionTheme.wood, context: context)
        let roof = UIBezierPath()
        roof.move(to: CGPoint(x: house.minX - 3, y: house.minY + 2))
        roof.addLine(to: CGPoint(x: house.midX, y: house.minY - rect.height * 0.1))
        roof.addLine(to: CGPoint(x: house.maxX + 3, y: house.minY + 2))
        roof.close()
        ConstructionTheme.darkWood.setFill()
        roof.fill()
        // Party bunting across the top
        context.setStrokeColor(ConstructionTheme.hardHat.cgColor)
        context.setLineWidth(1.5)
        context.move(to: CGPoint(x: rect.minX + rect.width * 0.06, y: rect.minY + rect.height * 0.14))
        context.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.06, y: rect.minY + rect.height * 0.2))
        context.strokePath()
        for i in 0..<6 {
            let t = CGFloat(i) / 5.5
            let x = rect.minX + rect.width * (0.1 + t * 0.78)
            let y = rect.minY + rect.height * (0.14 + t * 0.055)
            let flag = UIBezierPath()
            flag.move(to: CGPoint(x: x, y: y))
            flag.addLine(to: CGPoint(x: x + 7, y: y + 12))
            flag.addLine(to: CGPoint(x: x - 7, y: y + 12))
            flag.close()
            ([ConstructionTheme.hardHat, Phase3Chrome.stampFill, ConstructionTheme.safetyOrange] as [UIColor])[i % 3].setFill()
            flag.fill()
        }
    }

    private func drawWorkshopHorn(in rect: CGRect, context: CGContext) {
        let horn = UIBezierPath()
        horn.move(to: CGPoint(x: rect.minX + rect.width * 0.2, y: rect.midY))
        horn.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.18, y: rect.minY + rect.height * 0.22))
        horn.addLine(to: CGPoint(x: rect.maxX - rect.width * 0.18, y: rect.maxY - rect.height * 0.22))
        horn.close()
        ConstructionTheme.hardHat.setFill()
        horn.fill()
    }

    private func drawSubtleNote(in rect: CGRect, context: CGContext) {
        context.setFillColor(ConstructionTheme.wood.cgColor)
        context.fillEllipse(in: rect.insetBy(dx: rect.width * 0.22, dy: rect.height * 0.22))
        let i = "i" as NSString
        i.draw(in: CGRect(x: rect.midX - 5, y: rect.midY - 12, width: 16, height: 28), withAttributes: [
            .font: UIFont.systemFont(ofSize: rect.height * 0.28, weight: .bold),
            .foregroundColor: UIColor.white
        ])
    }

    private func drawSmilingHammerMascot(near origin: CGPoint, scale: CGFloat, context: CGContext) {
        let head = CGRect(x: origin.x - scale * 0.35, y: origin.y - scale * 0.85, width: scale * 0.7, height: scale * 0.55)
        fillRoundRect(head, radius: scale * 0.12, color: ConstructionTheme.steel, context: context)
        fillRoundRect(CGRect(x: origin.x - scale * 0.12, y: origin.y - scale * 0.35, width: scale * 0.24, height: scale * 0.7), radius: 3, color: ConstructionTheme.wood, context: context)
        // Smile
        context.setStrokeColor(ConstructionTheme.ink.cgColor)
        context.setLineWidth(1.5)
        context.addArc(center: CGPoint(x: head.midX, y: head.midY + 2), radius: scale * 0.12, startAngle: 0.2, endAngle: .pi - 0.2, clockwise: false)
        context.strokePath()
        // Eyes
        context.setFillColor(ConstructionTheme.ink.cgColor)
        context.fillEllipse(in: CGRect(x: head.midX - scale * 0.16, y: head.midY - scale * 0.08, width: 3, height: 3))
        context.fillEllipse(in: CGRect(x: head.midX + scale * 0.08, y: head.midY - scale * 0.08, width: 3, height: 3))
    }

    // MARK: - Sparkles

    private func attachSparkles() {
        sparkleHost.layer.sublayers?.forEach { $0.removeFromSuperlayer() }
        guard artKind == .achievement || artKind == .goldenNail || artKind == .renovated || artKind == .foremanRush else { return }

        for i in 0..<5 {
            let star = CAShapeLayer()
            let size: CGFloat = i % 2 == 0 ? 5 : 3.5
            star.path = UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: size, height: size)).cgPath
            star.fillColor = (theme == .blueprint ? Phase3Chrome.brass : ConstructionTheme.hardHat).cgColor
            let x = bounds.width * (0.12 + CGFloat(i) * 0.18)
            let y = bounds.height * (0.1 + CGFloat((i * 3) % 5) * 0.12)
            star.position = CGPoint(x: x, y: y)
            sparkleHost.layer.addSublayer(star)

            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 0.15
            fade.toValue = 1
            fade.duration = 0.55 + Double(i) * 0.08
            fade.autoreverses = true
            fade.repeatCount = .infinity
            star.add(fade, forKey: "twinkle")
        }
    }

    // MARK: - Drawing helpers

    private func fillRoundRect(_ rect: CGRect, radius: CGFloat, color: UIColor, context: CGContext) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        context.setFillColor(color.cgColor)
        context.addPath(path.cgPath)
        context.fillPath()
    }

    private func strokeRoundRect(_ rect: CGRect, radius: CGFloat, color: UIColor, width: CGFloat, context: CGContext) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(width)
        context.addPath(path.cgPath)
        context.strokePath()
    }
}
