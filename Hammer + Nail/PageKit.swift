//
//  PageKit.swift
//  Hammer + Nail
//
//  Shared pieces for the screens behind the bottom tabs.
//

import UIKit

/// A screen shown between the header and the tab bar.
class PageViewController: UIViewController {
    unowned let host: GameViewController
    var model: GameModel { host.gameModel }

    init(host: GameViewController) {
        self.host = host
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignArt.paperBackground
    }

    /// Called about four times a second while visible, so only touch what changed.
    func refresh() {}

    func showInfo(title: String, message: String, actions: [UIAlertAction] = []) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        actions.forEach(alert.addAction)
        alert.addAction(UIAlertAction(title: "Close", style: .cancel))
        present(alert, animated: true)
    }
}

// MARK: - Store rows

enum RowIcon: Equatable {
    case art(CelebrationArtKind)
    case silhouette(CelebrationArtKind)

    var image: UIImage {
        switch self {
        case .art(let kind): return DesignArt.tile(kind, size: 52)
        case .silhouette(let kind):
            // A dark cut-out of the real art with a question mark: a hint, not a spoiler.
            let bounds = CGRect(x: 0, y: 0, width: 52, height: 52)
            let shape = DesignArt.tile(kind, size: 52, wash: nil).withTintColor(DesignPalette.walnutMuted, renderingMode: .alwaysOriginal)
            return UIGraphicsImageRenderer(size: bounds.size).image { _ in
                shape.draw(in: bounds, blendMode: .normal, alpha: 0.6)
                let mark = NSAttributedString(string: "?", attributes: [
                    .font: DesignTypography.roundedFixed(size: 28, weight: .heavy),
                    .foregroundColor: DesignPalette.cream
                ])
                let size = mark.size()
                mark.draw(at: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2))
            }
        }
    }
}

/// Everything a store row shows. Rows only redraw when this changes.
struct StoreRowModel: Equatable {
    enum Kind: Equatable {
        case buy
        case mystery
    }

    let id: String
    var kind: Kind = .buy
    let icon: RowIcon
    let title: String
    var count: String? = nil
    let effect: String
    var flavour: String = ""
    var progress: Float? = nil
    var price: String = ""
    var spokenPrice: String = ""
    var isEnabled = false
}

final class StoreRowView: UIView {
    var onAction: (() -> Void)?
    var onInfo: (() -> Void)?

    private let iconView = UIImageView()
    private let titleLabel = DesignChrome.makeLabel(font: DesignTypography.rounded(.subheadline, weight: .heavy, maximumPointSize: 24))
    private let countLabel = DesignChrome.makeLabel(font: DesignTypography.rounded(.title3, weight: .heavy, maximumPointSize: 26).withMonospacedDigits, color: DesignPalette.orangeInk, alignment: .right)
    private let effectLabel = DesignChrome.makeLabel(font: DesignTypography.rounded(.footnote, weight: .bold, maximumPointSize: 22).withMonospacedDigits, color: DesignPalette.walnutSoft)
    private let flavourLabel = DesignChrome.makeLabel(font: DesignTypography.rounded(.caption1, weight: .medium, maximumPointSize: 20), color: DesignPalette.walnutMuted)
    private let progressView = UIProgressView(progressViewStyle: .default)
    private let priceButton = UIButton(type: .system)
    private let infoButton = UIButton(type: .system)
    private var shown: StoreRowModel?

    init() {
        super.init(frame: .zero)
        iconView.contentMode = .scaleAspectFit
        iconView.isAccessibilityElement = false

        titleLabel.numberOfLines = 2
        flavourLabel.numberOfLines = 2
        countLabel.numberOfLines = 1
        countLabel.setContentHuggingPriority(.required, for: .horizontal)
        countLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        DesignChrome.styleProgressBar(progressView)

        infoButton.setImage(DesignArt.icon(.info, size: 24), for: .normal)
        infoButton.addAction(UIAction { [weak self] _ in self?.onInfo?() }, for: .touchUpInside)
        priceButton.addAction(UIAction { [weak self] _ in self?.onAction?() }, for: .touchUpInside)
        DesignMotion.attachPressAnimation(to: priceButton)
        // The whole row buys, so the target is as wide as the screen.
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(rowTapped)))

        let text = UIStackView(arrangedSubviews: [titleLabel, effectLabel, flavourLabel, progressView])
        text.axis = .vertical
        text.spacing = 2
        text.setCustomSpacing(6, after: flavourLabel)

        let side = UIStackView(arrangedSubviews: [countLabel, priceButton])
        side.axis = .vertical
        side.alignment = .trailing
        side.spacing = 4
        side.setContentHuggingPriority(.required, for: .horizontal)

        let row = UIStackView(arrangedSubviews: [iconView, text, side, infoButton])
        row.alignment = .center
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 52),
            iconView.heightAnchor.constraint(equalToConstant: 52),
            infoButton.widthAnchor.constraint(equalToConstant: JobsiteLayout.minimumTarget),
            infoButton.heightAnchor.constraint(greaterThanOrEqualToConstant: JobsiteLayout.minimumTarget),
            priceButton.heightAnchor.constraint(greaterThanOrEqualToConstant: JobsiteLayout.minimumTarget),
            priceButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 74),
            progressView.heightAnchor.constraint(equalToConstant: 6),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    @objc private func rowTapped() {
        guard shown?.isEnabled == true else { return }
        onAction?()
    }

    func show(_ model: StoreRowModel) {
        guard model != shown else { return }
        let previous = shown
        shown = model
        let isMystery = model.kind == .mystery

        if previous?.icon != model.icon {
            iconView.image = model.icon.image
        }
        titleLabel.text = model.title
        titleLabel.textColor = isMystery ? DesignPalette.walnutMuted : DesignPalette.walnut
        countLabel.text = model.count
        countLabel.isHidden = model.count == nil
        effectLabel.text = model.effect
        flavourLabel.text = model.flavour
        flavourLabel.isHidden = model.flavour.isEmpty
        progressView.isHidden = model.progress == nil
        progressView.progress = model.progress ?? 0
        infoButton.isHidden = isMystery
        infoButton.accessibilityLabel = "About \(model.title)"
        infoButton.accessibilityIdentifier = "store.info.\(model.id)"

        if previous?.kind != model.kind {
            DesignChrome.styleCard(self, fill: isMystery ? DesignPalette.parchment : DesignPalette.card)
        }

        priceButton.isHidden = isMystery
        if !isMystery, previous?.price != model.price || previous?.isEnabled != model.isEnabled || previous?.kind != model.kind {
            var config = DesignChrome.buttonConfiguration(model.isEnabled ? .pill : .pillUnavailable, title: model.price)
            config.image = DesignArt.icon(.coin, size: 18)
            config.imagePadding = 4
            config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10)
            config.titleLineBreakMode = .byClipping
            priceButton.configuration = config
            priceButton.isEnabled = model.isEnabled
        }
        priceButton.accessibilityLabel = model.spokenPrice
        priceButton.accessibilityIdentifier = "store.buy.\(model.id)"
        titleLabel.accessibilityLabel = [model.title, model.count.map { "owned \($0)" }].compactMap { $0 }.joined(separator: ", ")
    }

    /// Little hop after a purchase.
    func celebrate() {
        guard !DesignMotion.reduceMotion else { return }
        iconView.transform = CGAffineTransform(scaleX: 1.3, y: 1.3).rotated(by: -0.12)
        UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.4, initialSpringVelocity: 0.8, options: [.allowUserInteraction]) {
            self.iconView.transform = .identity
        }
    }
}

/// Scrolling column of store rows that updates in place, so buttons survive under a finger.
final class StoreListView: UIView {
    var onAction: ((String) -> Void)?
    var onInfo: ((String) -> Void)?

    private let stack: UIStackView
    private let emptyLabel = DesignChrome.makeLabel(font: DesignTypography.callout(), color: DesignPalette.walnutSoft, alignment: .center)
    private var rows: [String: StoreRowView] = [:]
    private var order: [String] = []
    private var lastReorder = Date.distantPast
    /// Rows that just moved ignore taps this long, so a tap aimed at one row can't buy its neighbor.
    private static let settleTime: TimeInterval = 0.35

    init(emptyText: String) {
        stack = UIStackView()
        super.init(frame: .zero)
        let column = installPageColumn(in: self, spacing: 0)
        stack.axis = .vertical
        stack.spacing = DesignSpacing.xs
        emptyLabel.text = emptyText
        column.addArrangedSubview(emptyLabel)
        column.addArrangedSubview(stack)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(_ models: [StoreRowModel]) {
        let ids = models.map(\.id)
        if ids != order {
            for id in order where !ids.contains(id) {
                rows.removeValue(forKey: id)?.removeFromSuperview()
            }
            for (index, id) in ids.enumerated() {
                let row = rows[id] ?? makeRow(id)
                rows[id] = row
                stack.insertArrangedSubview(row, at: index)
            }
            if !order.isEmpty { lastReorder = Date() }
            order = ids
        }
        emptyLabel.isHidden = !models.isEmpty
        for model in models { rows[model.id]?.show(model) }
    }

    func celebrate(_ id: String) { rows[id]?.celebrate() }

    private func makeRow(_ id: String) -> StoreRowView {
        let row = StoreRowView()
        row.onAction = { [weak self] in
            guard let self, Date().timeIntervalSince(self.lastReorder) > Self.settleTime else { return }
            self.onAction?(id)
        }
        row.onInfo = { [weak self] in self?.onInfo?(id) }
        return row
    }
}

// MARK: - Cards

/// Titled card with a vertical stack for its contents.
final class PageCard: UIView {
    let body = UIStackView()

    init(title: String, art: CelebrationArtKind? = nil, detail: String? = nil, isBlueprint: Bool = false) {
        super.init(frame: .zero)
        let ink = isBlueprint ? Phase3Chrome.blueprintInk : DesignPalette.walnut
        DesignChrome.styleCard(
            self,
            fill: isBlueprint ? Phase3Chrome.blueprintNavy : DesignPalette.card,
            borderColor: isBlueprint ? Phase3Chrome.blueprintLine : DesignPalette.border
        )
        let titleLabel = DesignChrome.makeLabel(title, font: DesignTypography.title3(), color: ink)
        titleLabel.accessibilityTraits = .header
        let text = UIStackView(arrangedSubviews: [titleLabel])
        text.axis = .vertical
        text.spacing = 2
        if let detail {
            text.addArrangedSubview(DesignChrome.makeLabel(detail, font: DesignTypography.footnote(), color: isBlueprint ? ink : DesignPalette.walnutSoft))
        }
        let header = UIStackView(arrangedSubviews: [text])
        header.alignment = .center
        header.spacing = DesignSpacing.sm
        if let art { header.insertArrangedSubview(DesignArt.imageView(art, height: 52), at: 0) }

        body.axis = .vertical
        body.spacing = DesignSpacing.sm
        body.addArrangedSubview(header)
        body.translatesAutoresizingMaskIntoConstraints = false
        addSubview(body)
        NSLayoutConstraint.activate([
            body.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            body.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -14),
            body.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            body.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func add(_ views: UIView...) { views.forEach(body.addArrangedSubview) }
}

/// Wraps `items` into rows of equal-width buttons or tiles.
func makeGrid(_ items: [UIView], columns: Int, spacing: CGFloat = DesignSpacing.xs) -> UIStackView {
    let grid = UIStackView()
    grid.axis = .vertical
    grid.spacing = spacing
    for start in stride(from: 0, to: items.count, by: columns) {
        let row = UIStackView(arrangedSubviews: Array(items[start..<min(start + columns, items.count)]))
        row.distribution = .fillEqually
        row.spacing = spacing
        while row.arrangedSubviews.count < columns { row.addArrangedSubview(UIView()) }
        grid.addArrangedSubview(row)
    }
    return grid
}

/// Rounded option button: honey when chosen, faded when it can't be picked.
func makeChoiceButton(
    title: String,
    isSelected: Bool,
    isEnabled: Bool = true,
    identifier: String? = nil,
    action: @escaping () -> Void
) -> UIButton {
    let button = UIButton(type: .system)
    var config = DesignChrome.buttonConfiguration(isEnabled ? .secondary : .pillUnavailable, title: title, font: DesignTypography.buttonPill())
    config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8)
    config.titleAlignment = .center
    if isSelected {
        config.background.backgroundColor = DesignPalette.honey
        config.background.strokeColor = DesignPalette.honeyShade
    }
    button.configuration = config
    button.isEnabled = isEnabled
    button.accessibilityIdentifier = identifier
    button.accessibilityTraits = isSelected ? [.button, .selected] : .button
    button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
    button.addAction(UIAction { _ in action() }, for: .touchUpInside)
    DesignMotion.attachPressAnimation(to: button)
    return button
}
