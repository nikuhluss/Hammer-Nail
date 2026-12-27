//
//  Phase3Chrome.swift
//  Hammer + Nail
//
//  Warm workshop chrome for Phase 3 HUD / Yard / reunion surfaces —
//  brass nails, drafting blueprints, clipboard shift reports, punch cards.
//

import UIKit

enum Phase3Chrome {
    // MARK: - Palette

    /// Deep architect's blueprint navy.
    static let blueprintNavy = UIColor(red: 0.08, green: 0.22, blue: 0.42, alpha: 1)
    static let blueprintLine = UIColor(red: 0.55, green: 0.72, blue: 0.92, alpha: 0.55)
    static let blueprintInk = UIColor(red: 0.92, green: 0.96, blue: 1.0, alpha: 1)

    /// Brass / gold carpentry nail.
    static let brass = UIColor(red: 0.86, green: 0.68, blue: 0.28, alpha: 1)
    static let brassDark = UIColor(red: 0.62, green: 0.42, blue: 0.12, alpha: 1)
    static let brassLight = UIColor(red: 0.98, green: 0.90, blue: 0.55, alpha: 1)
    static let brassInk = UIColor(red: 0.32, green: 0.20, blue: 0.05, alpha: 1)

    /// Clipboard / cardstock kraft.
    static let clipboard = UIColor(red: 0.96, green: 0.92, blue: 0.82, alpha: 1)
    static let clipboardEdge = UIColor(red: 0.62, green: 0.48, blue: 0.28, alpha: 1)
    static let clipboardClip = UIColor(red: 0.55, green: 0.58, blue: 0.62, alpha: 1)

    /// Punch-card stamp green.
    static let stampFill = UIColor(red: 0.18, green: 0.42, blue: 0.28, alpha: 1)

    // MARK: - Golden Nail artwork

    static func goldenNailImage(pointSize: CGFloat = 36) -> UIImage {
        let size = CGSize(width: pointSize, height: pointSize)
        let format = UIGraphicsImageRendererFormat()
        format.scale = UIScreen.main.scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            let mid = CGPoint(x: size.width * 0.5, y: size.height * 0.48)

            // Soft warm glow disc
            let glow = UIBezierPath(ovalIn: CGRect(x: mid.x - pointSize * 0.38, y: mid.y - pointSize * 0.28, width: pointSize * 0.76, height: pointSize * 0.56))
            cg.setFillColor(brassLight.withAlphaComponent(0.35).cgColor)
            cg.addPath(glow.cgPath)
            cg.fillPath()

            // Nail head (brass disc with rim)
            let headR = pointSize * 0.16
            let head = UIBezierPath(ovalIn: CGRect(x: mid.x - headR, y: mid.y - headR * 1.35, width: headR * 2, height: headR * 2))
            cg.setFillColor(brass.cgColor)
            cg.addPath(head.cgPath)
            cg.fillPath()
            cg.setStrokeColor(brassDark.cgColor)
            cg.setLineWidth(max(1.2, pointSize * 0.04))
            cg.addPath(head.cgPath)
            cg.strokePath()

            // Highlight arc on head
            cg.setStrokeColor(brassLight.cgColor)
            cg.setLineWidth(max(1, pointSize * 0.03))
            cg.addArc(
                center: CGPoint(x: mid.x - headR * 0.25, y: mid.y - headR * 1.05),
                radius: headR * 0.55,
                startAngle: .pi * 1.1,
                endAngle: .pi * 1.75,
                clockwise: false
            )
            cg.strokePath()

            // Shaft tapering to a point
            let shaft = UIBezierPath()
            let top = mid.y - headR * 0.15
            shaft.move(to: CGPoint(x: mid.x - headR * 0.32, y: top))
            shaft.addLine(to: CGPoint(x: mid.x + headR * 0.32, y: top))
            shaft.addLine(to: CGPoint(x: mid.x + headR * 0.12, y: mid.y + pointSize * 0.32))
            shaft.addLine(to: CGPoint(x: mid.x, y: mid.y + pointSize * 0.42))
            shaft.addLine(to: CGPoint(x: mid.x - headR * 0.12, y: mid.y + pointSize * 0.32))
            shaft.close()
            cg.setFillColor(brass.cgColor)
            cg.addPath(shaft.cgPath)
            cg.fillPath()
            cg.setStrokeColor(brassDark.cgColor)
            cg.setLineWidth(max(1, pointSize * 0.03))
            cg.addPath(shaft.cgPath)
            cg.strokePath()

            // Center shine line
            cg.setStrokeColor(brassLight.withAlphaComponent(0.85).cgColor)
            cg.setLineWidth(max(1, pointSize * 0.025))
            cg.move(to: CGPoint(x: mid.x - headR * 0.05, y: top + 2))
            cg.addLine(to: CGPoint(x: mid.x - headR * 0.02, y: mid.y + pointSize * 0.28))
            cg.strokePath()
        }
    }

    /// Two overlapping workshop badges showing the helpers a synergy pairs.
    static func synergyPairImage(id: CrewSynergyID, pointSize: CGFloat = 40) -> UIImage {
        let pair: (ToolGlyph, ToolGlyph)
        switch id {
        case .apprenticeFraming: pair = (.symbol("person.fill"), .symbol("person.3.fill"))
        case .nailgunTapAssist: pair = (.nailGun, .symbol("hammer.fill"))
        case .pneumaticCrane: pair = (.compressor, .crane)
        }
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        let size = CGSize(width: pointSize, height: pointSize)
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let side = pointSize * 0.58
            let first = CGRect(x: 1, y: 1, width: side, height: side)
            let second = CGRect(x: pointSize - side - 1, y: pointSize - side - 1, width: side, height: side)
            drawToolBadge(pair.0, in: first, fill: ConstructionTheme.hardHat, ink: ConstructionTheme.ink, context: ctx.cgContext)
            drawToolBadge(pair.1, in: second, fill: ConstructionTheme.safetyOrange, ink: .white, context: ctx.cgContext)
        }
    }

    private enum ToolGlyph {
        case symbol(String)
        case nailGun
        case compressor
        case crane
    }

    private static func drawToolBadge(
        _ glyph: ToolGlyph,
        in rect: CGRect,
        fill: UIColor,
        ink: UIColor,
        context: CGContext
    ) {
        let badge = UIBezierPath(roundedRect: rect, cornerRadius: 6)
        fill.setFill()
        badge.fill()
        ConstructionTheme.darkWood.setStroke()
        badge.lineWidth = 1
        badge.stroke()

        let box = rect.insetBy(dx: rect.width * 0.16, dy: rect.height * 0.16)
        if case .symbol(let name) = glyph {
            guard let image = UIImage(systemName: name)?.withTintColor(ink, renderingMode: .alwaysOriginal) else { return }
            let scale = min(box.width / image.size.width, box.height / image.size.height)
            let fitted = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            image.draw(in: CGRect(
                x: box.midX - fitted.width / 2,
                y: box.midY - fitted.height / 2,
                width: fitted.width,
                height: fitted.height
            ))
            return
        }

        // Custom tools are drawn on a unit square, then scaled into the badge.
        context.saveGState()
        context.translateBy(x: box.minX, y: box.minY)
        context.scaleBy(x: box.width, y: box.height)
        ink.setFill()
        ink.setStroke()
        func bar(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) {
            UIBezierPath(rect: CGRect(x: x, y: y, width: width, height: height)).fill()
        }
        func disc(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) {
            UIBezierPath(ovalIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)).fill()
        }
        switch glyph {
        case .symbol:
            break
        case .nailGun:
            bar(0.0, 0.12, 0.72, 0.28)
            bar(0.72, 0.18, 0.12, 0.16)
            bar(0.84, 0.24, 0.16, 0.05)
            bar(0.08, 0.40, 0.22, 0.52)
            bar(0.52, 0.40, 0.14, 0.42)
            bar(0.30, 0.56, 0.22, 0.08)
        case .compressor:
            UIBezierPath(roundedRect: CGRect(x: 0, y: 0.42, width: 1, height: 0.36), cornerRadius: 0.18).fill()
            bar(0.18, 0.20, 0.34, 0.22)
            bar(0.70, 0.28, 0.06, 0.16)
            disc(0.73, 0.22, 0.12)
            disc(0.22, 0.86, 0.12)
            disc(0.78, 0.86, 0.12)
        case .crane:
            bar(0.24, 0.06, 0.12, 0.84)
            bar(0.0, 0.18, 1.0, 0.10)
            bar(0.0, 0.28, 0.16, 0.16)
            bar(0.80, 0.28, 0.05, 0.28)
            bar(0.70, 0.56, 0.25, 0.18)
            bar(0.08, 0.88, 0.44, 0.10)
        }
        context.restoreGState()
    }

    // MARK: - Workshop toast

    /// Brief cardstock toast, used in place of system alerts. Constrain it vertically from `position`.
    static func showToast(
        title: String? = nil,
        message: String,
        in view: UIView,
        position: (UIView) -> NSLayoutConstraint
    ) {
        let identifier = "workshopToast"
        view.subviews.filter { $0.accessibilityIdentifier == identifier }.forEach { $0.removeFromSuperview() }

        let toast = UIView()
        toast.accessibilityIdentifier = identifier
        toast.backgroundColor = clipboard
        toast.layer.cornerRadius = 12
        toast.layer.borderWidth = 1.5
        toast.layer.borderColor = brassDark.cgColor
        toast.isUserInteractionEnabled = false
        toast.translatesAutoresizingMaskIntoConstraints = false

        func label(_ text: String, font: UIFont, color: UIColor) -> UILabel {
            let label = UILabel()
            label.text = text
            label.font = font
            label.textColor = color
            label.textAlignment = .center
            label.numberOfLines = 0
            label.adjustsFontForContentSizeCategory = true
            return label
        }
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        if let title {
            stack.addArrangedSubview(label(title, font: ConstructionTheme.yardTitleFont(), color: ConstructionTheme.ink))
        }
        stack.addArrangedSubview(label(message, font: ConstructionTheme.yardBodyFont(), color: ConstructionTheme.ink))
        toast.addSubview(stack)
        view.addSubview(toast)

        NSLayoutConstraint.activate([
            position(toast),
            toast.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toast.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 28),
            toast.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -28),
            toast.widthAnchor.constraint(lessThanOrEqualToConstant: 420),
            stack.topAnchor.constraint(equalTo: toast.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: toast.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: toast.trailingAnchor, constant: -14),
            stack.bottomAnchor.constraint(equalTo: toast.bottomAnchor, constant: -10),
        ])

        UIAccessibility.post(notification: .announcement, argument: [title, message].compactMap { $0 }.joined(separator: ". "))
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        toast.alpha = 0
        UIView.animate(withDuration: reduceMotion ? 0.01 : 0.22) { toast.alpha = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            UIView.animate(withDuration: reduceMotion ? 0.01 : 0.2, animations: {
                toast.alpha = 0
            }, completion: { _ in toast.removeFromSuperview() })
        }
    }

    // MARK: - Punch card stamps

    /// Seven day stamps: `.claimed`, `.today`, `.upcoming`
    enum PunchDayState {
        case claimed
        case today
        case upcoming
    }

    static func makePunchStrip(dayStates: [PunchDayState]) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.spacing = 4
        row.distribution = .fillEqually
        row.translatesAutoresizingMaskIntoConstraints = false
        for (index, state) in dayStates.enumerated() {
            let day = index + 1
            let chip = UILabel()
            chip.textAlignment = .center
            chip.font = UIFont.systemFont(ofSize: 11, weight: .bold)
            chip.layer.cornerRadius = 8
            chip.clipsToBounds = true
            chip.adjustsFontForContentSizeCategory = false
            switch state {
            case .claimed:
                chip.text = "✓\(day)"
                chip.textColor = .white
                chip.backgroundColor = stampFill
            case .today:
                chip.text = "\(day)"
                chip.textColor = brassInk
                chip.backgroundColor = brass
                chip.layer.borderWidth = 1.5
                chip.layer.borderColor = brassDark.cgColor
            case .upcoming:
                chip.text = "\(day)"
                chip.textColor = ConstructionTheme.inkSecondary
                chip.backgroundColor = ConstructionTheme.sawdust
                chip.layer.borderWidth = 1
                chip.layer.borderColor = ConstructionTheme.steel.withAlphaComponent(0.35).cgColor
            }
            chip.heightAnchor.constraint(equalToConstant: 26).isActive = true
            row.addArrangedSubview(chip)
        }
        return row
    }

    static func punchStates(streakDay: Int, alreadyClaimedToday: Bool) -> [PunchDayState] {
        (1...7).map { day in
            if alreadyClaimedToday {
                return day <= streakDay ? .claimed : .upcoming
            }
            if day < streakDay { return .claimed }
            if day == streakDay { return .today }
            return .upcoming
        }
    }

    // MARK: - Stat tile

    static func makeStatTile(title: String, value: String) -> UIView {
        let tile = UIView()
        tile.backgroundColor = ConstructionTheme.cardFill
        tile.layer.cornerRadius = 10
        tile.layer.borderWidth = 1
        tile.layer.borderColor = clipboardEdge.withAlphaComponent(0.45).cgColor
        tile.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = title.uppercased()
        titleLabel.font = UIFont.systemFont(ofSize: 10, weight: .semibold)
        titleLabel.textColor = ConstructionTheme.inkSecondary
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let valueLabel = UILabel()
        valueLabel.text = value
        valueLabel.font = ConstructionTheme.yardTitleFont()
        valueLabel.textColor = ConstructionTheme.ink
        valueLabel.textAlignment = .center
        valueLabel.adjustsFontSizeToFitWidth = true
        valueLabel.minimumScaleFactor = 0.5
        valueLabel.adjustsFontForContentSizeCategory = true
        valueLabel.translatesAutoresizingMaskIntoConstraints = false

        tile.addSubview(titleLabel)
        tile.addSubview(valueLabel)
        NSLayoutConstraint.activate([
            titleLabel.topAnchor.constraint(equalTo: tile.topAnchor, constant: 8),
            titleLabel.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 6),
            titleLabel.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -6),
            valueLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            valueLabel.leadingAnchor.constraint(equalTo: tile.leadingAnchor, constant: 6),
            valueLabel.trailingAnchor.constraint(equalTo: tile.trailingAnchor, constant: -6),
            valueLabel.bottomAnchor.constraint(equalTo: tile.bottomAnchor, constant: -8),
        ])
        return tile
    }

    // MARK: - Blueprint header wash

    static func applyBlueprintSectionStyle(to label: UILabel) {
        label.textColor = blueprintInk
        label.backgroundColor = .clear
    }

    static func blueprintSectionContainer(title: String) -> UIView {
        let container = UIView()
        container.backgroundColor = blueprintNavy
        container.layer.cornerRadius = 10
        container.clipsToBounds = true
        container.layer.borderWidth = 1
        container.layer.borderColor = blueprintLine.cgColor

        // Subtle drafting grid — clear, non-opaque so navy shows through.
        let grid = BlueprintGridView()
        grid.backgroundColor = .clear
        grid.isOpaque = false
        grid.translatesAutoresizingMaskIntoConstraints = false
        grid.isUserInteractionEnabled = false
        container.addSubview(grid)

        let label = UILabel()
        label.text = title
        label.font = ConstructionTheme.yardSectionFont()
        label.textColor = blueprintInk
        label.numberOfLines = 2
        label.adjustsFontForContentSizeCategory = true
        label.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)

        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: container.topAnchor),
            grid.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -10),
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
        ])
        return container
    }
}

/// Lightweight drafting-grid overlay for blueprint section headers.
final class BlueprintGridView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        backgroundColor = .clear
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        isOpaque = false
        backgroundColor = .clear
    }

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        ctx.clear(rect)
        ctx.setStrokeColor(Phase3Chrome.blueprintLine.withAlphaComponent(0.35).cgColor)
        ctx.setLineWidth(0.5)
        let step: CGFloat = 14
        var x: CGFloat = 0
        while x <= bounds.width {
            ctx.move(to: CGPoint(x: x, y: 0))
            ctx.addLine(to: CGPoint(x: x, y: bounds.height))
            x += step
        }
        var y: CGFloat = 0
        while y <= bounds.height {
            ctx.move(to: CGPoint(x: 0, y: y))
            ctx.addLine(to: CGPoint(x: bounds.width, y: y))
            y += step
        }
        ctx.strokePath()
    }
}
