//
//  Phase3Chrome.swift
//  Hammer + Nail
//
//  Warm workshop chrome for the HUD, Store, and reunion surfaces —
//  brass nails, drafting blueprints, clipboard shift reports.
//

import UIKit

enum Phase3Chrome {
    // MARK: - Palette

    /// Softened architect's blueprint blue.
    static let blueprintNavy = DesignPalette.hex(0x2A4A73)
    static let blueprintLine = UIColor(red: 0.62, green: 0.77, blue: 0.94, alpha: 0.55)
    static let blueprintInk = UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1)

    /// Honey brass.
    static let brass = DesignPalette.honey
    static let brassDark = UIColor(red: 0.70, green: 0.48, blue: 0.14, alpha: 1)
    static let brassLight = DesignPalette.hex(0xFFE9A8)
    static let brassInk = DesignPalette.walnut

    /// Clipboard / cardstock.
    static let clipboard = DesignPalette.cream
    static let clipboardEdge = DesignPalette.wood
    static let clipboardClip = DesignPalette.hex(0xB9C3CC)

    /// Stamp green.
    static let stampFill = UIColor(red: 0.20, green: 0.44, blue: 0.29, alpha: 1)

    // MARK: - Stat tile

    static func makeStatTile(title: String, value: String) -> UIView {
        let tile = UIView()
        DesignChrome.styleCard(
            tile,
            radius: DesignRadius.pill,
            fill: DesignPalette.card
        )
        tile.isAccessibilityElement = true
        tile.accessibilityLabel = "\(title), \(value)"
        tile.translatesAutoresizingMaskIntoConstraints = false

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = DesignTypography.rounded(.caption1, weight: .semibold, maximumPointSize: 18)
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.7
        titleLabel.textColor = ConstructionTheme.inkSecondary
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let valueLabel = UILabel()
        valueLabel.text = value
        valueLabel.font = DesignTypography.rounded(.headline, weight: .heavy, maximumPointSize: 24)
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
        DesignChrome.applyContinuousCorners(container, radius: DesignRadius.card)
        container.clipsToBounds = true
        container.layer.borderWidth = DesignStroke.soft
        container.layer.borderColor = blueprintLine.cgColor

        // Subtle drafting grid — clear, non-opaque so navy shows through.
        let grid = BlueprintGridView()
        grid.backgroundColor = .clear
        grid.isOpaque = false
        grid.translatesAutoresizingMaskIntoConstraints = false
        grid.isUserInteractionEnabled = false
        container.addSubview(grid)

        let label = UILabel()
        label.attributedText = DesignChrome.sectionHeading(title, ink: blueprintInk, detailInk: blueprintInk)
        label.accessibilityTraits = .header
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(label)

        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: container.topAnchor),
            grid.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            label.topAnchor.constraint(equalTo: container.topAnchor, constant: 12),
            label.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -12),
            label.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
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
        ctx.setStrokeColor(Phase3Chrome.blueprintLine.withAlphaComponent(0.22).cgColor)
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
