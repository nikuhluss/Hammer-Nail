//
//  SkillTreeViewController.swift
//  Hammer + Nail
//
//  Full-screen Blueprint tree: a dark canvas you can drag and pinch.
//  Everything it draws comes from `SkillTreeCatalog`.
//

import UIKit

final class SkillTreeViewController: PageViewController, UIScrollViewDelegate {
    private let scrollView = UIScrollView()
    private let canvas = UIView()
    private let ownedEdges = CAShapeLayer()
    private let openEdges = CAShapeLayer()
    private let walletLabel = ShellHeaderView.hudLabel(DesignTypography.rounded(.title3, weight: .heavy, maximumPointSize: 26), Phase3Chrome.blueprintInk)
    private var nodeViews: [SkillNodeID: SkillNodeView] = [:]
    private var selectedID: SkillNodeID?
    private var didCenter = false

    private let bar = UIView()
    private let panel = UIView()
    private let panelTitle = DesignChrome.makeLabel(font: DesignTypography.title3())
    private let panelEffect = DesignChrome.makeLabel(font: DesignTypography.callout(), color: DesignPalette.walnutSoft)
    private let panelNote = DesignChrome.makeLabel(font: DesignTypography.footnoteSemibold(), color: DesignPalette.walnutMuted)
    private let buyButton = UIButton(type: .system)

    /// Room around the outermost nodes.
    private static let margin: CGFloat = 110

    /// Canvas size and where the root sits on it, worked out from the node positions.
    static let layout: (size: CGSize, root: CGPoint) = {
        let xs = SkillTreeCatalog.nodes.map(\.position.x)
        let ys = SkillTreeCatalog.nodes.map(\.position.y)
        let minX = CGFloat(xs.min() ?? 0), maxX = CGFloat(xs.max() ?? 0)
        let minY = CGFloat(ys.min() ?? 0), maxY = CGFloat(ys.max() ?? 0)
        return (
            CGSize(width: maxX - minX + margin * 2, height: maxY - minY + margin * 2),
            CGPoint(x: margin - minX, y: margin - minY)
        )
    }()

    static func point(for node: SkillNodeDefinition) -> CGPoint {
        CGPoint(x: layout.root.x + CGFloat(node.position.x), y: layout.root.y + CGFloat(node.position.y))
    }

    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignPalette.hex(0x1B2F4B)
        view.accessibilityIdentifier = "skillTree"

        setUpCanvas()
        setUpChrome()
        setUpPanel()
        refresh()
    }

    private func setUpCanvas() {
        scrollView.delegate = self
        // Never so small that a node is hard to hit.
        scrollView.minimumZoomScale = 0.5
        scrollView.maximumZoomScale = 1.6
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.decelerationRate = .fast
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        canvas.frame = CGRect(origin: .zero, size: Self.layout.size)
        scrollView.addSubview(canvas)
        scrollView.contentSize = canvas.bounds.size

        let grid = BlueprintGridView(frame: canvas.bounds)
        grid.isUserInteractionEnabled = false
        canvas.addSubview(grid)

        openEdges.lineDashPattern = [6, 7]
        openEdges.strokeColor = Phase3Chrome.blueprintLine.cgColor
        ownedEdges.strokeColor = DesignPalette.honey.cgColor
        for edges in [openEdges, ownedEdges] {
            edges.fillColor = nil
            edges.lineWidth = 4
            edges.lineCap = .round
            canvas.layer.addSublayer(edges)
        }

        for node in SkillTreeCatalog.nodes {
            let nodeView = SkillNodeView(node: node)
            nodeView.center = Self.point(for: node)
            nodeView.addAction(UIAction { [weak self] _ in self?.select(node.id) }, for: .touchUpInside)
            canvas.addSubview(nodeView)
            nodeViews[node.id] = nodeView
        }

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func setUpChrome() {
        DesignChrome.styleCard(bar, radius: DesignRadius.sheet, fill: Phase3Chrome.blueprintNavy, borderColor: Phase3Chrome.blueprintLine, shadowed: true)
        let close = UIButton(type: .system)
        close.setImage(DesignArt.icon(.close, size: 32), for: .normal)
        close.accessibilityLabel = "Close"
        close.accessibilityIdentifier = "closeSkillTree"
        close.addAction(UIAction { [weak self] _ in self?.host.closeSkillTree() }, for: .touchUpInside)
        for child in [walletLabel, close] {
            child.translatesAutoresizingMaskIntoConstraints = false
            bar.addSubview(child)
        }
        bar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            bar.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 14),
            bar.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -14),
            bar.heightAnchor.constraint(equalToConstant: 56),
            walletLabel.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            walletLabel.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 18),
            walletLabel.trailingAnchor.constraint(lessThanOrEqualTo: close.leadingAnchor, constant: -8),
            close.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            close.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -8),
            close.widthAnchor.constraint(equalToConstant: 44),
            close.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    private func setUpPanel() {
        DesignChrome.styleCard(panel, radius: DesignRadius.sheet, borderColor: DesignPalette.borderStrong, shadowed: true)
        panel.isHidden = true
        panel.accessibilityIdentifier = "skillNodePanel"
        buyButton.accessibilityIdentifier = "buySkillNode"
        buyButton.addAction(UIAction { [weak self] _ in self?.buySelected() }, for: .touchUpInside)
        let stack = UIStackView(arrangedSubviews: [panelTitle, panelEffect, panelNote, buyButton])
        stack.axis = .vertical
        stack.spacing = DesignSpacing.xs
        stack.translatesAutoresizingMaskIntoConstraints = false
        panel.addSubview(stack)
        panel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(panel)
        let fill = panel.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -28)
        fill.priority = .init(999)
        NSLayoutConstraint.activate([
            fill,
            panel.widthAnchor.constraint(lessThanOrEqualToConstant: 480),
            panel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            panel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: panel.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: panel.bottomAnchor, constant: -16),
            stack.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: panel.trailingAnchor, constant: -18)
        ])
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard view.bounds.width > 0 else { return }
        keepClearOfChrome()
        guard !didCenter else { return }
        didCenter = true
        scrollView.layoutIfNeeded()
        // The whole tree fits on most phones, so there is nothing to hunt for.
        let clear = clearArea
        scrollView.zoomScale = min(1, max(0.62, min(clear.width / canvas.bounds.width, clear.height / canvas.bounds.height)))
        keepClearOfChrome()
        center(on: CGPoint(x: canvas.bounds.midX, y: canvas.bounds.midY), animated: false)
    }

    /// The part of the screen that the wallet bar and the node panel don't cover.
    private var clearArea: CGRect {
        let top = bar.frame.maxY + 8
        let bottom = panel.isHidden ? view.bounds.maxY - view.safeAreaInsets.bottom - 8 : panel.frame.minY - 8
        return CGRect(x: 0, y: top, width: view.bounds.width, height: max(1, bottom - top))
    }

    /// Insets let every node scroll out from under the bar and the panel.
    private func keepClearOfChrome() {
        let clear = clearArea
        // A tree smaller than the space sits in the middle of it.
        let slackX = max(0, (clear.width - canvas.bounds.width * scrollView.zoomScale) / 2)
        let slackY = max(0, (clear.height - canvas.bounds.height * scrollView.zoomScale) / 2)
        let inset = UIEdgeInsets(
            top: clear.minY + slackY, left: slackX,
            bottom: view.bounds.height - clear.maxY + slackY, right: slackX
        )
        if scrollView.contentInset != inset { scrollView.contentInset = inset }
    }

    private func center(on point: CGPoint, animated: Bool) {
        let scale = scrollView.zoomScale
        let clear = clearArea
        let inset = scrollView.contentInset
        let size = scrollView.bounds.size
        let maxX = max(-inset.left, canvas.bounds.width * scale + inset.right - size.width)
        let maxY = max(-inset.top, canvas.bounds.height * scale + inset.bottom - size.height)
        scrollView.setContentOffset(
            CGPoint(
                x: min(max(-inset.left, point.x * scale - clear.midX), maxX),
                y: min(max(-inset.top, point.y * scale - clear.midY), maxY)
            ),
            animated: animated
        )
    }

    // MARK: Drawing

    override func refresh() {
        guard isViewLoaded else { return }
        let state = model.state
        walletLabel.text = "\(state.blueprints) Blueprint\(state.blueprints == 1 ? "" : "s") to spend"

        let owned = UIBezierPath()
        let open = UIBezierPath()
        for node in SkillTreeCatalog.nodes {
            let status = SkillTreeCatalog.status(node.id, in: state)
            nodeViews[node.id]?.show(
                status: status,
                rank: SkillTreeCatalog.rank(node.id, in: state),
                cost: SkillTreeCatalog.nextCost(node.id, in: state),
                isSelected: node.id == selectedID
            )
            for parent in node.parentIDs {
                let isOwned = model.owns(node.id) && model.owns(parent)
                let path = isOwned ? owned : open
                path.move(to: Self.point(for: SkillTreeCatalog.node(parent)))
                path.addLine(to: Self.point(for: node))
            }
        }
        ownedEdges.path = owned.cgPath
        openEdges.path = open.cgPath
        refreshPanel()
    }

    func select(_ id: SkillNodeID, animated: Bool = !DesignMotion.reduceMotion) {
        selectedID = id
        panel.isHidden = false
        refresh()
        // The panel just took some room, so bring the chosen node out from behind it.
        view.layoutIfNeeded()
        keepClearOfChrome()
        center(on: Self.point(for: SkillTreeCatalog.node(id)), animated: animated)
        UIAccessibility.post(notification: .layoutChanged, argument: panelTitle)
    }

    private func refreshPanel() {
        guard let id = selectedID else { return }
        let node = SkillTreeCatalog.node(id)
        let state = model.state
        let rank = SkillTreeCatalog.rank(id, in: state)
        panelTitle.text = rank.max > 1 ? "\(node.title) · \(rank.current)/\(rank.max)" : node.title
        panelEffect.text = node.effect

        let cost = SkillTreeCatalog.nextCost(id, in: state)
        let costText = cost.map { "\($0) Blueprint\($0 == 1 ? "" : "s")" } ?? ""
        let title: String
        let style: DesignButtonStyle
        var note = ""
        if let perk = node.perk, let definition = Phase3Catalog.blueprintPerks.first(where: { $0.id == perk }) {
            note = "\(rank.current >= rank.max ? "Now" : "Next rank"): \(StoreCopy.blueprintPerkDetail(perk: definition, rank: rank.current))"
        }
        switch SkillTreeCatalog.status(id, in: state) {
        case .purchased:
            title = "Owned"
            style = .pillSuccess
        case .available:
            title = "Unlock for \(costText)"
            style = .primary
        case .tooExpensive:
            title = "Needs \(costText)"
            style = .secondary
        case .locked:
            title = "Locked"
            style = .secondary
            if id == .legacy || !ProgressionReveal.isVeteran(state) {
                note = "Finish your first Blueprint Renovation to open the tree."
            } else {
                let missing = node.parentIDs.filter { !model.owns($0) }.map { SkillTreeCatalog.node($0).title }
                note = "First unlock \(missing.joined(separator: " and "))."
            }
        }
        panelNote.text = note
        panelNote.isHidden = note.isEmpty
        DesignChrome.styleButton(buyButton, style, title: title)
        buyButton.isEnabled = SkillTreeCatalog.status(id, in: state) == .available
    }

    private func buySelected() {
        guard let id = selectedID else { return }
        let result = model.buySkillNode(id)
        UIAccessibility.post(notification: .announcement, argument: result.message)
        guard result.success else { return }
        HammerFeedbackPlayer.shared.playJobComplete()
        nodeViews[id]?.celebrate()
        host.gameDidChange()
        refresh()
    }

    // MARK: UIScrollViewDelegate

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { canvas }

    func scrollViewDidZoom(_ scrollView: UIScrollView) { keepClearOfChrome() }
}

// MARK: - Node

private final class SkillNodeView: UIControl {
    private let node: SkillNodeDefinition
    private let disc = UIView()
    private let iconView = UIImageView()
    private let titleLabel = UILabel()
    private let badge = UILabel()
    private static let side: CGFloat = 66

    init(node: SkillNodeDefinition) {
        self.node = node
        let isRoot = node.category == .root
        let side = isRoot ? Self.side + 22 : Self.side
        super.init(frame: CGRect(x: 0, y: 0, width: 132, height: side + 60))
        // The disc, not the whole view, sits on the node's position.
        layer.anchorPoint = CGPoint(x: 0.5, y: (side / 2) / bounds.height)

        disc.frame = CGRect(x: (bounds.width - side) / 2, y: 0, width: side, height: side)
        disc.layer.cornerRadius = side / 2
        disc.isUserInteractionEnabled = false
        iconView.frame = disc.bounds.insetBy(dx: 14, dy: 14)
        iconView.contentMode = .scaleAspectFit
        iconView.image = DesignArt.icon(Self.doodle(for: node), size: iconView.bounds.width)
        disc.addSubview(iconView)

        titleLabel.text = node.title
        titleLabel.textAlignment = .center
        titleLabel.font = DesignTypography.roundedFixed(size: 13, weight: .bold)
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.7
        // A plate the size of the name, so the lines between nodes pass behind it.
        let nameWidth = min(bounds.width, titleLabel.intrinsicContentSize.width + 12)
        titleLabel.frame = CGRect(x: (bounds.width - nameWidth) / 2, y: side + 14, width: nameWidth, height: 22)
        titleLabel.backgroundColor = DesignPalette.hex(0x1B2F4B)
        titleLabel.layer.cornerRadius = 8
        titleLabel.clipsToBounds = true

        badge.frame = CGRect(x: (bounds.width - 58) / 2, y: side - 10, width: 58, height: 18)
        badge.textAlignment = .center
        badge.font = DesignTypography.roundedFixed(size: 11, weight: .heavy)
        badge.layer.cornerRadius = 9
        badge.clipsToBounds = true

        for child in [disc, titleLabel, badge] { addSubview(child) }
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityIdentifier = "node.\(node.id.rawValue)"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    static func doodle(for node: SkillNodeDefinition) -> DesignDoodle {
        switch node.category {
        case .root: return .house
        case .swing: return .hammer
        case .crew: return .nail
        case .golden: return .star
        case .store: return .coin
        }
    }

    func show(status: SkillNodeStatus, rank: (current: Int, max: Int), cost: Int?, isSelected: Bool) {
        let fill: UIColor
        let stroke: UIColor
        switch status {
        case .purchased: (fill, stroke) = (DesignPalette.honey, DesignPalette.honeyShade)
        case .available: (fill, stroke) = (DesignPalette.card, DesignPalette.sageSoft)
        case .tooExpensive: (fill, stroke) = (DesignPalette.blueprintSoft, Phase3Chrome.blueprintLine)
        case .locked: (fill, stroke) = (Phase3Chrome.blueprintNavy, Phase3Chrome.blueprintLine)
        }
        disc.backgroundColor = fill
        disc.layer.borderColor = (isSelected ? UIColor.white : stroke).cgColor
        disc.layer.borderWidth = isSelected ? 5 : 3
        iconView.alpha = status == .locked ? 0.4 : 1
        titleLabel.textColor = Phase3Chrome.blueprintInk.withAlphaComponent(status == .locked ? 0.6 : 1)

        let ranks = rank.max > 1 ? "\(rank.current)/\(rank.max)" : nil
        switch status {
        case .purchased:
            badge.text = ranks
            badge.backgroundColor = DesignPalette.ownedFill
            badge.textColor = DesignPalette.ownedLabel
        case .available, .tooExpensive, .locked:
            badge.text = [ranks, cost.map { "◆\($0)" }].compactMap { $0 }.joined(separator: " ")
            badge.backgroundColor = status == .available ? DesignPalette.sage : DesignPalette.walnut
            badge.textColor = .white
        }
        badge.isHidden = (badge.text ?? "").isEmpty

        let spoken: String
        switch status {
        case .purchased: spoken = "Owned"
        case .available: spoken = "Available for \(cost ?? 0) Blueprints"
        case .tooExpensive: spoken = "Costs \(cost ?? 0) Blueprints"
        case .locked: spoken = "Locked"
        }
        accessibilityLabel = "\(node.title). \(node.effect)"
        accessibilityValue = spoken

        disc.layer.removeAnimation(forKey: "pulse")
        if status == .available, !DesignMotion.reduceMotion {
            let pulse = CABasicAnimation(keyPath: "transform.scale")
            pulse.fromValue = 1
            pulse.toValue = 1.07
            pulse.duration = 0.9
            pulse.autoreverses = true
            pulse.repeatCount = .infinity
            pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            disc.layer.add(pulse, forKey: "pulse")
        }
    }

    func celebrate() {
        guard !DesignMotion.reduceMotion else { return }
        transform = CGAffineTransform(scaleX: 1.35, y: 1.35)
        UIView.animate(withDuration: 0.5, delay: 0, usingSpringWithDamping: 0.4, initialSpringVelocity: 0.8, options: [.allowUserInteraction]) {
            self.transform = .identity
        }
    }
}
