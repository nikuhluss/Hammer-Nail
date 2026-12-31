//
//  HousesViewController.swift
//  Hammer + Nail
//
//  The Houses tab: the house filling with color as nails go in, what finishing it gives,
//  and what starts over. Pictures and counts first, words last.
//

import UIKit

/// The street: the last finished house, the one being built, and the shape of the next.
final class HouseSceneView: UIView {
    static let height: CGFloat = 210
    private static let artSize = CGSize(width: 160, height: 136)
    private static let ground: CGFloat = 34

    private let previous = UIImageView()
    private let outline = UIImageView()
    private let colored = UIImageView()
    private let upcoming = UIImageView()
    private let fill = CALayer()
    private var built: Int?
    private var fraction = 0.0

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityTraits = .image
        contentMode = .redraw
        backgroundColor = DesignPalette.blueprintWash
        clipsToBounds = true
        [previous, upcoming, outline, colored].forEach { view in
            view.contentMode = .scaleAspectFit
            addSubview(view)
        }
        for shape in [outline, upcoming] { shape.tintColor = DesignPalette.blueprintSoft }
        outline.alpha = 0.55
        upcoming.alpha = 0.3
        fill.backgroundColor = UIColor.black.cgColor
        colored.layer.mask = fill
        heightAnchor.constraint(equalToConstant: Self.height).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(_ progress: HouseProgress) {
        if built != progress.built {
            built = progress.built
            let art = UIImage(named: CelebrationArtKind.house(progress.built).assetName)
            colored.image = art
            outline.image = art?.withRenderingMode(.alwaysTemplate)
            upcoming.image = UIImage(named: CelebrationArtKind.house(progress.built + 1).assetName)?.withRenderingMode(.alwaysTemplate)
            previous.image = progress.built > 0 ? UIImage(named: CelebrationArtKind.house(progress.built - 1).assetName) : nil
        }
        fraction = progress.fraction
        accessibilityLabel = progress.isDone
            ? "The \(progress.house.name), finished"
            : "The \(progress.house.name), partly built"
        placeFill()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let baseline = bounds.height - Self.ground + 6
        func place(_ view: UIImageView, centerX: CGFloat, width: CGFloat) {
            let height = width * Self.artSize.height / Self.artSize.width
            view.frame = CGRect(x: centerX - width / 2, y: baseline - height, width: width, height: height)
        }
        place(colored, centerX: bounds.midX, width: 188)
        outline.frame = colored.frame
        place(previous, centerX: bounds.midX - 138, width: 92)
        place(upcoming, centerX: bounds.midX + 138, width: 92)
        placeFill()
    }

    private func placeFill() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let height = colored.bounds.height * CGFloat(fraction)
        fill.frame = CGRect(x: 0, y: colored.bounds.height - height, width: colored.bounds.width, height: height)
        CATransaction.commit()
    }

    override func draw(_ rect: CGRect) {
        DesignPalette.hex(0xCFE6F2).setFill()
        UIBezierPath(rect: bounds).fill()
        DesignPalette.hex(0xFCE3A6).setFill()
        UIBezierPath(ovalIn: CGRect(x: bounds.maxX - 74, y: 18, width: 44, height: 44)).fill()
        DesignPalette.hex(0xBFDDB0).setFill()
        UIBezierPath(ovalIn: CGRect(x: -60, y: bounds.maxY - 78, width: bounds.width * 0.7, height: 120)).fill()
        UIBezierPath(ovalIn: CGRect(x: bounds.midX, y: bounds.maxY - 66, width: bounds.width * 0.7, height: 110)).fill()
        DesignPalette.sageSoft.setFill()
        UIBezierPath(rect: CGRect(x: 0, y: bounds.maxY - Self.ground, width: bounds.width, height: Self.ground)).fill()
    }
}

/// One picture, one number, one short name.
private final class CountTile: UIView {
    private let icon = UIImageView()
    private let value = DesignChrome.makeLabel(font: DesignTypography.rounded(.title3, weight: .heavy, maximumPointSize: 28).withMonospacedDigits, alignment: .center)
    private let caption = DesignChrome.makeLabel(font: DesignTypography.rounded(.footnote, weight: .bold, maximumPointSize: 20), color: DesignPalette.walnutSoft, alignment: .center)

    init(fill: UIColor) {
        super.init(frame: .zero)
        DesignChrome.styleCard(self, radius: DesignRadius.pill, fill: fill, borderColor: nil)
        icon.contentMode = .scaleAspectFit
        value.numberOfLines = 1
        value.adjustsFontSizeToFitWidth = true
        value.minimumScaleFactor = 0.6
        let column = UIStackView(arrangedSubviews: [icon, value, caption])
        column.axis = .vertical
        column.spacing = 2
        column.translatesAutoresizingMaskIntoConstraints = false
        addSubview(column)
        NSLayoutConstraint.activate([
            icon.heightAnchor.constraint(equalToConstant: 40),
            column.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            column.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -10),
            column.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            column.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6)
        ])
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setIcon(_ image: UIImage?) { icon.image = image }

    func show(_ number: String, _ name: String, spoken: String) {
        if value.text != number { value.text = number }
        if caption.text != name { caption.text = name }
        accessibilityLabel = spoken
    }
}

final class HousesViewController: PageViewController {
    private let scene = HouseSceneView()
    private let titleLabel = DesignChrome.makeLabel(font: DesignTypography.title(), alignment: .center)
    private let bar = UIProgressView(progressViewStyle: .default)
    private let countLabel = DesignChrome.makeLabel(font: DesignTypography.headline().withMonospacedDigits, color: DesignPalette.walnutSoft, alignment: .center)
    private let startButton = UIButton(type: .system)
    private let nailsTile = CountTile(fill: DesignPalette.honeyWash)
    private let giftTile = CountTile(fill: DesignPalette.honeyWash)
    private let lossCard = UIStackView()
    private let bucksTile = CountTile(fill: DesignPalette.parchment)
    private let crewTile = CountTile(fill: DesignPalette.parchment)
    private let upgradesTile = CountTile(fill: DesignPalette.parchment)
    private var shownHouse: Int?

    override func viewDidLoad() {
        super.viewDidLoad()
        let column = installPageColumn(in: view, spacing: DesignSpacing.md)

        scene.layer.cornerRadius = DesignRadius.card
        titleLabel.accessibilityTraits = .header
        DesignChrome.styleProgressBar(bar)
        bar.heightAnchor.constraint(equalToConstant: 14).isActive = true
        startButton.accessibilityIdentifier = "startNextHouse"
        startButton.addAction(UIAction { [weak self] _ in self?.confirm() }, for: .touchUpInside)
        DesignMotion.attachPressAnimation(to: startButton)

        let status = UIStackView(arrangedSubviews: [titleLabel, bar, countLabel, startButton])
        status.axis = .vertical
        status.spacing = DesignSpacing.xs

        nailsTile.setIcon(DesignArt.icon(.nail, size: 40))
        bucksTile.setIcon(DesignArt.icon(.coin, size: 40))
        crewTile.setIcon(DesignArt.tile(.yardPurchase(.helper(id: "apprentice")), size: 40, wash: nil))
        upgradesTile.setIcon(DesignArt.tile(.yardPurchase(.handle), size: 40, wash: nil))

        lossCard.axis = .vertical
        lossCard.spacing = DesignSpacing.xs
        lossCard.addArrangedSubview(heading("Starts over"))
        lossCard.addArrangedSubview(makeGrid([bucksTile, crewTile, upgradesTile], columns: 3))

        let gains = UIStackView(arrangedSubviews: [heading("You get"), makeGrid([nailsTile, giftTile], columns: 2)])
        gains.axis = .vertical
        gains.spacing = DesignSpacing.xs

        [scene, status, gains, lossCard].forEach(column.addArrangedSubview)
        refresh()
    }

    private func heading(_ text: String) -> UILabel {
        let label = DesignChrome.makeLabel(text, font: DesignTypography.headline())
        label.accessibilityTraits = .header
        return label
    }

    override func refresh() {
        guard isViewLoaded else { return }
        let progress = model.houseProgress
        let short: (Int) -> String = { ShortNumberFormatter.string($0) }

        scene.show(progress)
        set(titleLabel, progress.house.name)
        bar.progress = Float(progress.fraction)
        set(countLabel, progress.isDone ? "Finished!" : "\(ShortNumberFormatter.words(progress.nailsLeft)) nails to go")
        bar.isHidden = progress.isDone
        startButton.isHidden = !progress.isDone
        // Nothing to weigh up until there is a choice to make.
        lossCard.isHidden = !progress.isDone

        if shownHouse != progress.built {
            shownHouse = progress.built
            DesignChrome.styleButton(startButton, .primary, title: "Build the \(HouseCatalog.house(at: progress.built + 1).name)")
            giftTile.isHidden = progress.gift == nil
            if let gift = progress.gift, let helper = GameCatalog.helper(id: gift.giftHelperID) {
                giftTile.setIcon(DesignArt.tile(.yardPurchase(.helper(id: helper.id)), size: 40, wash: nil))
                giftTile.show("+\(gift.giftCount) free", helper.name, spoken: "\(gift.giftCount) free \(helper.name)")
            }
            nailsTile.show(
                "×\(short(progress.nailsCountNow)) → ×\(short(progress.nailsCountNext))", "Every nail",
                spoken: "Every nail counts as \(ShortNumberFormatter.spoken(progress.nailsCountNext)) instead of \(ShortNumberFormatter.spoken(progress.nailsCountNow))"
            )
        }
        for (tile, loss, name) in [
            (bucksTile, progress.bucks, "Bucks"), (crewTile, progress.crew, "Crew"), (upgradesTile, progress.upgrades, "Upgrades")
        ] {
            tile.show("\(short(loss.now)) → \(short(loss.after))", name, spoken: "\(name) go from \(ShortNumberFormatter.spoken(loss.now)) to \(ShortNumberFormatter.spoken(loss.after))")
        }
    }

    private func set(_ label: UILabel, _ text: String) {
        if label.text != text { label.text = text }
    }

    private func confirm() {
        guard model.houseProgress.isDone else { return }
        let next = HouseCatalog.house(at: model.houseProgress.built + 1).name
        let alert = UIAlertController(
            title: "Build the \(next)?",
            message: "Your bucks, crew, and upgrades start over.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Not Yet", style: .cancel))
        alert.addAction(UIAlertAction(title: "Build", style: .default) { [weak self] _ in self?.host.startNextHouse() })
        present(alert, animated: true)
    }
}
