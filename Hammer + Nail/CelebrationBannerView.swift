//
//  CelebrationBannerView.swift
//  Hammer + Nail
//
//  Celebration chrome: a wide ribbon banner with folded, notched tails for
//  everyday moments, and a hanging pennant for Blueprint Renovation.
//  Every piece paints its fill and border from one shared path.
//

import UIKit
import QuartzCore

/// One shape whose fill and border come from the same path on the same layer,
/// so the outline can never drift away from the fill at the corners.
extension CAShapeLayer {
    static func celebrationShape(fill: UIColor, border: UIColor?, lineWidth: CGFloat) -> CAShapeLayer {
        let shape = CAShapeLayer()
        shape.fillColor = fill.cgColor
        shape.strokeColor = border?.cgColor
        shape.lineWidth = border == nil ? 0 : lineWidth
        shape.lineJoin = .round
        shape.lineCap = .round
        return shape
    }

    /// Sets the path so the outer edge of the stroke lands on `rect`.
    func layoutShape(in rect: CGRect, path makePath: (CGRect) -> UIBezierPath) {
        let half = lineWidth / 2
        let inner = rect.insetBy(dx: half, dy: half)
        path = inner.width > 0 && inner.height > 0 ? makePath(inner).cgPath : nil
    }
}

enum CelebrationBannerGeometry {
    static func roundedPolygon(_ points: [CGPoint], radius: CGFloat) -> UIBezierPath {
        let path = CGMutablePath()
        guard let last = points.last, let first = points.first else { return UIBezierPath() }
        path.move(to: CGPoint(x: (last.x + first.x) / 2, y: (last.y + first.y) / 2))
        for (index, point) in points.enumerated() {
            let next = points[(index + 1) % points.count]
            path.addArc(tangent1End: point, tangent2End: next, radius: radius)
        }
        path.closeSubpath()
        return UIBezierPath(cgPath: path)
    }

    static func band(_ rect: CGRect) -> UIBezierPath {
        UIBezierPath(cgPath: CGPath(roundedRect: rect, cornerWidth: 8, cornerHeight: 8, transform: nil))
    }

    static func pennant(_ rect: CGRect, pointDepth: CGFloat) -> UIBezierPath {
        roundedPolygon([
            CGPoint(x: rect.minX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY - pointDepth),
            CGPoint(x: rect.midX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY - pointDepth),
        ], radius: 8)
    }

    /// Swallowtail end: a V notch cut into the outer edge.
    static func tail(_ rect: CGRect, notch: CGFloat, pointsLeft: Bool) -> UIBezierPath {
        let outer = pointsLeft ? rect.minX : rect.maxX
        let inner = pointsLeft ? rect.maxX : rect.minX
        let cut = pointsLeft ? outer + notch : outer - notch
        return roundedPolygon([
            CGPoint(x: outer, y: rect.minY),
            CGPoint(x: inner, y: rect.minY),
            CGPoint(x: inner, y: rect.maxY),
            CGPoint(x: outer, y: rect.maxY),
            CGPoint(x: cut, y: rect.midY),
        ], radius: 2)
    }

    static func fold(from corner: CGPoint, drop: CGFloat, reach: CGFloat) -> UIBezierPath {
        roundedPolygon([
            corner,
            CGPoint(x: corner.x + reach, y: corner.y),
            CGPoint(x: corner.x + reach, y: corner.y + drop),
        ], radius: 0.5)
    }
}

/// A folded ribbon with notched tails, carrying the stamp text.
final class CelebrationRibbonView: UIView {
    private static let tailLength: CGFloat = 22
    private static let foldDrop: CGFloat = 8
    private static let foldReach: CGFloat = 10

    let label = UILabel()
    private let tails: [CAShapeLayer]
    private let folds: [CAShapeLayer]
    private let band: CAShapeLayer

    init(text: String, fill: UIColor, shade: UIColor, ink: UIColor, fontSize: CGFloat = 14) {
        tails = (0..<2).map { _ in .celebrationShape(fill: fill, border: shade, lineWidth: 2) }
        folds = (0..<2).map { _ in .celebrationShape(fill: shade, border: shade, lineWidth: 1) }
        band = .celebrationShape(fill: fill, border: shade, lineWidth: 2)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        (tails + folds + [band]).forEach { layer.addSublayer($0) }

        label.attributedText = CelebrationBannerView.stampText(text, size: fontSize, color: ink)
        label.accessibilityIdentifier = "celebrationStamp"
        label.textAlignment = .center
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.7
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        let side = Self.tailLength + 10
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: 7),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -(7 + Self.foldDrop)),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: side),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -side),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CelebrationBannerView.withoutImplicitAnimation {
            let bandRect = CGRect(
                x: Self.tailLength, y: 0,
                width: bounds.width - Self.tailLength * 2, height: bounds.height - Self.foldDrop
            )
            CelebrationBannerView.layoutFoldedEnds(
                tails: tails, folds: folds, band: bandRect,
                tailLength: Self.tailLength, drop: Self.foldDrop, reach: Self.foldReach, notch: 9
            )
            band.layoutShape(in: bandRect) { UIBezierPath(rect: $0) }
        }
    }
}

final class CelebrationBannerView: UIView {
    let content: CelebrationContent
    let art: CelebrationIllustrationView
    /// The main body. Its fill and border share one path.
    let bodyShape: CAShapeLayer
    private(set) var bodyRect: CGRect = .zero

    private let tails: [CAShapeLayer]
    private let folds: [CAShapeLayer]
    private let trim = CAShapeLayer()
    private let rope = CAShapeLayer()
    private let isPennant: Bool
    private let tailLength: CGFloat
    private let foldDrop: CGFloat = 10
    private let foldReach: CGFloat = 12
    private let ropeHeight: CGFloat = 26
    private let pennantDepth: CGFloat = 34

    init(
        content: CelebrationContent,
        isRegularWidth: Bool,
        isAccessibilitySize: Bool,
        reduceMotion: Bool = UIAccessibility.isReduceMotionEnabled
    ) {
        self.content = content
        let theme = content.theme
        isPennant = content.intensity == .major
        tailLength = content.intensity == .minor ? 18 : 22
        art = CelebrationIllustrationView(artKind: content.artKind, reduceMotion: reduceMotion)
        bodyShape = .celebrationShape(fill: theme.cardFill, border: theme.border, lineWidth: 3)
        tails = (0..<2).map { _ in .celebrationShape(fill: theme.ribbonFill, border: theme.ribbonShade, lineWidth: 2) }
        folds = (0..<2).map { _ in .celebrationShape(fill: theme.ribbonShade, border: theme.ribbonShade, lineWidth: 1) }
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        isUserInteractionEnabled = false
        backgroundColor = .clear

        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = content.intensity == .minor ? 0.18 : 0.28
        layer.shadowRadius = isPennant ? 16 : 9
        layer.shadowOffset = CGSize(width: 0, height: 5)

        trim.fillColor = nil
        trim.strokeColor = theme.border.withAlphaComponent(0.45).cgColor
        trim.lineWidth = 1.5
        trim.lineDashPattern = [5, 5]
        trim.lineCap = .round

        let title = Self.makeLabel( 
            content.title,
            font: isPennant ? ConstructionTheme.menuTitleFont() : ConstructionTheme.yardTitleFont(),
            color: theme.titleColor
        )
        let body = Self.makeLabel(content.message, font: ConstructionTheme.yardBuyFont(), color: theme.bodyColor)
        if content.intensity == .minor { body.font = ConstructionTheme.yardBodyFont() }

        let scale: CGFloat = isRegularWidth ? 1.2 : 1
        if isPennant {
            buildPennant(title: title, body: body, scale: scale)
        } else {
            buildRibbon(title: title, body: body, scale: scale, stacked: isAccessibilitySize)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Layouts

    private func buildRibbon(title: UILabel, body: UILabel, scale: CGFloat, stacked: Bool) {
        let theme = content.theme
        (tails + folds + [bodyShape, trim]).forEach { layer.addSublayer($0) }

        let stamp = CelebrationStampTag(text: content.stamp, fill: theme.ribbonFill, ink: theme.ribbonInk)
        let text = UIStackView(arrangedSubviews: [stamp, title, body])
        text.axis = .vertical
        text.spacing = 3
        text.setCustomSpacing(5, after: stamp)
        text.alignment = stacked ? .center : .leading
        [title, body].forEach { $0.textAlignment = stacked ? .center : .natural }

        let row = UIStackView(arrangedSubviews: [art, text])
        row.axis = stacked ? .vertical : .horizontal
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)

        let artHeight = (content.intensity == .minor ? 58 : 84) * scale
        let inset = tailLength + 14
        NSLayoutConstraint.activate([
            art.heightAnchor.constraint(equalToConstant: artHeight),
            art.widthAnchor.constraint(equalToConstant: artHeight * CGFloat(content.artKind.aspectRatio)),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -(12 + foldDrop)),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -inset),
        ])
    }

    private func buildPennant(title: UILabel, body: UILabel, scale: CGFloat) {
        let theme = content.theme
        rope.fillColor = nil
        rope.strokeColor = Phase3Chrome.clipboard.cgColor
        rope.lineWidth = 3
        rope.lineJoin = .round
        [rope, bodyShape, trim].forEach { layer.addSublayer($0) }

        let ribbon = CelebrationRibbonView(
            text: content.stamp, fill: theme.ribbonFill, shade: theme.ribbonShade,
            ink: theme.ribbonInk, fontSize: 18 * scale
        )
        [title, body].forEach { $0.textAlignment = .center }
        body.textColor = Phase3Chrome.brassLight

        let stack = UIStackView(arrangedSubviews: [art, title, body])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        addSubview(ribbon)

        let inset: CGFloat = 30
        let artWidth = art.widthAnchor.constraint(equalToConstant: 250 * scale)
        artWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            ribbon.topAnchor.constraint(equalTo: topAnchor, constant: ropeHeight + 12),
            ribbon.leadingAnchor.constraint(equalTo: leadingAnchor),
            ribbon.trailingAnchor.constraint(equalTo: trailingAnchor),
            artWidth,
            art.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
            art.heightAnchor.constraint(equalTo: art.widthAnchor, multiplier: 1 / CGFloat(content.artKind.aspectRatio)),
            stack.topAnchor.constraint(equalTo: ribbon.bottomAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: inset),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -inset),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -(pennantDepth + 10)),
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        Self.withoutImplicitAnimation {
            if isPennant {
                bodyRect = CGRect(x: 12, y: ropeHeight, width: bounds.width - 24, height: bounds.height - ropeHeight)
                bodyShape.layoutShape(in: bodyRect) { CelebrationBannerGeometry.pennant($0, pointDepth: pennantDepth) }
                trim.path = CelebrationBannerGeometry.pennant(bodyRect.insetBy(dx: 8, dy: 8), pointDepth: pennantDepth - 4).cgPath
                let hang = UIBezierPath()
                hang.move(to: CGPoint(x: bounds.width * 0.25, y: ropeHeight + 2))
                hang.addLine(to: CGPoint(x: bounds.midX, y: 3))
                hang.addLine(to: CGPoint(x: bounds.width * 0.75, y: ropeHeight + 2))
                rope.path = hang.cgPath
            } else {
                bodyRect = CGRect(x: tailLength, y: 0, width: bounds.width - tailLength * 2, height: bounds.height - foldDrop)
                Self.layoutFoldedEnds(
                    tails: tails, folds: folds, band: bodyRect,
                    tailLength: tailLength, drop: foldDrop, reach: foldReach, notch: 10
                )
                bodyShape.layoutShape(in: bodyRect, path: CelebrationBannerGeometry.band)
                let stitch = UIBezierPath()
                for y in [bodyRect.minY + 7, bodyRect.maxY - 7] {
                    stitch.move(to: CGPoint(x: bodyRect.minX + 12, y: y))
                    stitch.addLine(to: CGPoint(x: bodyRect.maxX - 12, y: y))
                }
                trim.path = stitch.cgPath
            }
        }
    }

    // MARK: - Helpers

    static func layoutFoldedEnds(
        tails: [CAShapeLayer], folds: [CAShapeLayer], band: CGRect,
        tailLength: CGFloat, drop: CGFloat, reach: CGFloat, notch: CGFloat
    ) {
        let width = tailLength + reach
        let left = CGRect(x: band.minX - tailLength, y: band.minY + drop, width: width, height: band.height)
        let right = CGRect(x: band.maxX - reach, y: band.minY + drop, width: width, height: band.height)
        tails[0].layoutShape(in: left) { CelebrationBannerGeometry.tail($0, notch: notch, pointsLeft: true) }
        tails[1].layoutShape(in: right) { CelebrationBannerGeometry.tail($0, notch: notch, pointsLeft: false) }
        folds[0].path = CelebrationBannerGeometry.fold(
            from: CGPoint(x: band.minX + 1, y: band.maxY - 1), drop: drop, reach: reach - 1
        ).cgPath
        folds[1].path = CelebrationBannerGeometry.fold(
            from: CGPoint(x: band.maxX - 1, y: band.maxY - 1), drop: drop, reach: -(reach - 1)
        ).cgPath
    }

    static func withoutImplicitAnimation(_ changes: () -> Void) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        changes()
        CATransaction.commit()
    }

    static func stampText(_ text: String, size: CGFloat, color: UIColor) -> NSAttributedString {
        let base = DesignTypography.roundedFixed(size: size, weight: .black)
        let font = UIFontMetrics(forTextStyle: .caption1).scaledFont(for: base, maximumPointSize: size * 1.5)
        return NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .kern: 1.4])
    }

    private static func makeLabel(_ text: String, font: UIFont, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = font
        label.textColor = color
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        label.setContentCompressionResistancePriority(.required, for: .vertical)
        return label
    }
}

/// Small stamp label inside a ribbon banner. Fill and corners live on one layer.
private final class CelebrationStampTag: UIView {
    init(text: String, fill: UIColor, ink: UIColor) {
        super.init(frame: .zero)
        backgroundColor = fill
        layer.cornerRadius = 5
        layer.cornerCurve = .continuous
        let label = UILabel()
        label.attributedText = CelebrationBannerView.stampText(text, size: 12, color: ink)
        label.accessibilityIdentifier = "celebrationStamp"
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
