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

    /// Compact crew-pairing glyph for synergy rows.
    static func synergyPairImage(id: CrewSynergyID, pointSize: CGFloat = 40) -> UIImage {
        let labels: (String, String)
        switch id {
        case .apprenticeFraming: labels = ("A", "F")
        case .nailgunTapAssist: labels = ("N", "T")
        case .pneumaticCrane: labels = ("P", "C")
        }
        let size = CGSize(width: pointSize, height: pointSize)
        let format = UIGraphicsImageRendererFormat()
        format.scale = UIScreen.main.scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext
            let left = CGRect(x: 2, y: 8, width: pointSize * 0.48, height: pointSize * 0.58)
            let right = CGRect(x: pointSize * 0.42, y: 8, width: pointSize * 0.48, height: pointSize * 0.58)
            drawToolBadge(in: left, letter: labels.0, fill: ConstructionTheme.hardHat, ink: ConstructionTheme.ink, context: cg)
            drawToolBadge(in: right, letter: labels.1, fill: ConstructionTheme.safetyOrange, ink: .white, context: cg)
            // Linking bracket
            cg.setStrokeColor(ConstructionTheme.darkWood.cgColor)
            cg.setLineWidth(1.5)
            cg.move(to: CGPoint(x: left.maxX - 2, y: left.midY))
            cg.addLine(to: CGPoint(x: right.minX + 2, y: right.midY))
            cg.strokePath()
        }
    }

    private static func drawToolBadge(
        in rect: CGRect,
        letter: String,
        fill: UIColor,
        ink: UIColor,
        context: CGContext
    ) {
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 6)
        context.setFillColor(fill.cgColor)
        context.addPath(path.cgPath)
        context.fillPath()
        context.setStrokeColor(ConstructionTheme.darkWood.withAlphaComponent(0.35).cgColor)
        context.setLineWidth(1)
        context.addPath(path.cgPath)
        context.strokePath()

        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: rect.height * 0.45, weight: .heavy),
            .foregroundColor: ink,
        ]
        let text = letter as NSString
        let textSize = text.size(withAttributes: attrs)
        text.draw(
            at: CGPoint(x: rect.midX - textSize.width / 2, y: rect.midY - textSize.height / 2),
            withAttributes: attrs
        )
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
        valueLabel.numberOfLines = 2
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
