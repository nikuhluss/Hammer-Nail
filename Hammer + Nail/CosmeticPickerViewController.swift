//
//  CosmeticPickerViewController.swift
//  Hammer + Nail
//
//  Nail Finishes & Board Stains — play-earned workshop cosmetics.
//

import UIKit
import SceneKit

protocol CosmeticPickerDelegate: AnyObject {
    func cosmeticPickerDidChangeEquipment(_ controller: CosmeticPickerViewController)
}

final class CosmeticPickerViewController: UIViewController {
    weak var delegate: CosmeticPickerDelegate?
    private let gameModel: GameModel
    private let previewView = SCNView()
    private var previewScene = SCNScene()
    private var nailNode: SCNNode?
    private var boardNode: SCNNode?

    private let scrollView = UIScrollView()
    private let stack = UIStackView()

    init(gameModel: GameModel) {
        self.gameModel = gameModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignArt.paperBackground
        title = "Nail Finishes & Board Stains"

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(closeTapped)
        )
        if let nav = navigationController {
            ConstructionTheme.applyReadableNavigationBar(to: nav)
        }

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        stack.axis = .vertical
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(stack)

        previewView.translatesAutoresizingMaskIntoConstraints = false
        DesignChrome.styleCard(previewView, fill: DesignPalette.blueprintWash, borderColor: DesignPalette.blueprintSoft)
        previewScene.background.contents = DesignPalette.blueprintWash
        previewView.clipsToBounds = true
        previewView.scene = previewScene
        previewView.allowsCameraControl = false
        previewView.autoenablesDefaultLighting = true
        stack.addArrangedSubview(previewView)
        previewView.heightAnchor.constraint(equalToConstant: 180).isActive = true

        setupPreviewScene()

        let intro = UILabel()
        intro.text = "Play-earned looks. Tap an Owned finish to Equip it. Locked rows show exactly what unlocks them."
        intro.font = ConstructionTheme.yardMetaFont()
        intro.textColor = ConstructionTheme.inkSecondary
        intro.numberOfLines = 0
        intro.adjustsFontForContentSizeCategory = true
        stack.addArrangedSubview(intro)

        let nailHeader = sectionLabel("Nail Finishes")
        stack.addArrangedSubview(nailHeader)
        for (index, cosmetic) in EarnableCosmeticCatalog.nailFinishes.enumerated() {
            stack.addArrangedSubview(makeCosmeticRow(cosmetic, index: index, kind: .nailFinish))
        }

        let stainHeader = sectionLabel("Board Stains")
        stack.addArrangedSubview(stainHeader)
        for (index, cosmetic) in EarnableCosmeticCatalog.boardStains.enumerated() {
            stack.addArrangedSubview(makeCosmeticRow(cosmetic, index: index, kind: .boardStain))
        }

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -20),
            stack.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -28)
        ])
    }

    private func sectionLabel(_ text: String) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = ConstructionTheme.yardHeaderFont()
        label.textColor = ConstructionTheme.ink
        label.adjustsFontForContentSizeCategory = true
        label.accessibilityTraits = .header
        return label
    }

    private func makeCosmeticRow(_ cosmetic: EarnableCosmetic, index: Int, kind: CosmeticKind) -> UIView {
        let unlocked = EarnableCosmeticCatalog.isUnlocked(cosmetic, state: gameModel.state)
        let equipped: Bool
        switch kind {
        case .nailFinish:
            equipped = gameModel.state.equippedNailFinishID == cosmetic.id
        case .boardStain:
            equipped = gameModel.state.equippedBoardStainID == cosmetic.id
        }

        let card = UIButton(type: .custom)
        DesignChrome.styleCard(
            card,
            fill: unlocked ? DesignPalette.card : DesignPalette.parchment,
            borderColor: equipped ? DesignPalette.sage : DesignPalette.border,
            borderWidth: equipped ? DesignStroke.bold : DesignStroke.soft
        )
        DesignMotion.attachPressAnimation(to: card)
        if equipped { card.accessibilityTraits.insert(.selected) }
        card.contentHorizontalAlignment = .left
        card.tag = index
        card.accessibilityIdentifier = "cosmetic.\(cosmetic.id)"
        card.addAction(UIAction { [weak self] _ in
            self?.selectCosmetic(cosmetic, kind: kind)
        }, for: .touchUpInside)

        let swatch = UIView()
        swatch.backgroundColor = cosmetic.color
        swatch.layer.cornerRadius = 20
        swatch.layer.borderWidth = DesignStroke.soft
        swatch.layer.borderColor = DesignPalette.borderStrong.cgColor
        swatch.translatesAutoresizingMaskIntoConstraints = false
        swatch.isUserInteractionEnabled = false

        let title = UILabel()
        title.text = cosmetic.name
        title.font = ConstructionTheme.yardTitleFont()
        title.textColor = ConstructionTheme.ink
        title.numberOfLines = 0
        title.adjustsFontForContentSizeCategory = true
        title.translatesAutoresizingMaskIntoConstraints = false
        title.isUserInteractionEnabled = false

        let detail = UILabel()
        let statusLine: String
        if !unlocked {
            statusLine = EarnableCosmeticCatalog.unlockProgressText(for: cosmetic, state: gameModel.state)
        } else if equipped {
            statusLine = "Equipped · \(cosmetic.blurb)"
        } else {
            statusLine = "Owned · Tap to equip · \(cosmetic.blurb)"
        }
        detail.text = statusLine
        detail.font = unlocked
            ? ConstructionTheme.yardBodyFont()
            : ConstructionTheme.yardMetaFont()
        // Locked unlock copy uses deep walnut ink (not bright orange-on-cream).
        detail.textColor = unlocked ? ConstructionTheme.inkSecondary : ConstructionTheme.darkWood
        detail.numberOfLines = 0
        detail.adjustsFontForContentSizeCategory = true
        detail.translatesAutoresizingMaskIntoConstraints = false
        detail.isUserInteractionEnabled = false
        detail.lineBreakMode = .byWordWrapping

        card.accessibilityLabel = "\(cosmetic.name). \(statusLine)"
        if unlocked && !equipped {
            card.accessibilityHint = "Double tap to equip"
        } else if !unlocked {
            card.accessibilityHint = "Locked — progress listed in the description"
        }

        card.addSubview(swatch)
        card.addSubview(title)
        card.addSubview(detail)
        var textInset: CGFloat = -16
        if equipped || !unlocked {
            let badge = DesignArt.imageView(equipped ? .check : .lock, size: 28)
            card.addSubview(badge)
            NSLayoutConstraint.activate([
                badge.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
                badge.centerYAnchor.constraint(equalTo: card.centerYAnchor)
            ])
            textInset = -52
        }

        NSLayoutConstraint.activate([
            card.heightAnchor.constraint(greaterThanOrEqualToConstant: 76),

            swatch.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            swatch.centerYAnchor.constraint(equalTo: card.centerYAnchor),
            swatch.widthAnchor.constraint(equalToConstant: 40),
            swatch.heightAnchor.constraint(equalToConstant: 40),

            title.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            title.leadingAnchor.constraint(equalTo: swatch.trailingAnchor, constant: 12),
            title.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: textInset),

            detail.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 4),
            detail.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            detail.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: textInset),
            detail.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -14)
        ])

        return card
    }

    private func selectCosmetic(_ cosmetic: EarnableCosmetic, kind: CosmeticKind) {
        guard EarnableCosmeticCatalog.isUnlocked(cosmetic, state: gameModel.state) else {
            let alert = UIAlertController(
                title: cosmetic.name,
                message: EarnableCosmeticCatalog.unlockProgressText(for: cosmetic, state: gameModel.state),
                preferredStyle: .alert
            )
            alert.addAction(UIAlertAction(title: "Got it", style: .default))
            present(alert, animated: true)
            return
        }
        switch kind {
        case .nailFinish:
            _ = gameModel.equipNailFinish(id: cosmetic.id)
        case .boardStain:
            _ = gameModel.equipBoardStain(id: cosmetic.id)
        }
        refreshPreview()
        delegate?.cosmeticPickerDidChangeEquipment(self)
        rebuildCosmeticRows()
    }

    private func rebuildCosmeticRows() {
        let preview = stack.arrangedSubviews.first
        for view in stack.arrangedSubviews {
            stack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        if let preview {
            stack.addArrangedSubview(preview)
        }
        let intro = UILabel()
        intro.text = "Play-earned looks. Tap an Owned finish to Equip it. Locked rows show exactly what unlocks them."
        intro.font = ConstructionTheme.yardMetaFont()
        intro.textColor = ConstructionTheme.inkSecondary
        intro.numberOfLines = 0
        intro.adjustsFontForContentSizeCategory = true
        stack.addArrangedSubview(intro)

        let nailHeader = sectionLabel("Nail Finishes")
        stack.addArrangedSubview(nailHeader)
        for (index, item) in EarnableCosmeticCatalog.nailFinishes.enumerated() {
            stack.addArrangedSubview(makeCosmeticRow(item, index: index, kind: .nailFinish))
        }
        let stainHeader = sectionLabel("Board Stains")
        stack.addArrangedSubview(stainHeader)
        for (index, item) in EarnableCosmeticCatalog.boardStains.enumerated() {
            stack.addArrangedSubview(makeCosmeticRow(item, index: index, kind: .boardStain))
        }
    }

    private func setupPreviewScene() {
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.position = SCNVector3(0, 0.2, 3.2)
        previewScene.rootNode.addChildNode(camera)

        let light = SCNNode()
        light.light = SCNLight()
        light.light?.type = .omni
        light.position = SCNVector3(2, 4, 6)
        previewScene.rootNode.addChildNode(light)

        refreshPreview()
    }

    private func refreshPreview() {
        nailNode?.removeFromParentNode()
        boardNode?.removeFromParentNode()

        let finish = EarnableCosmeticCatalog.nailFinish(id: gameModel.state.equippedNailFinishID)
        let species = gameModel.displayWoodSpecies

        let boardGeo = SCNBox(width: 2.4, height: 0.9, length: 1.4, chamferRadius: 0.1)
        boardGeo.materials = MapleWoodStyle.boxMaterials(for: species)
        let board = SCNNode(geometry: boardGeo)
        board.position = SCNVector3(0, -0.55, 0)
        previewScene.rootNode.addChildNode(board)
        boardNode = board

        let head = SCNCylinder(radius: 0.12, height: 0.08)
        head.firstMaterial?.diffuse.contents = finish.color
        let shaft = SCNCylinder(radius: 0.025, height: 0.9)
        shaft.firstMaterial?.diffuse.contents = finish.color.withAlphaComponent(0.9)
        let headNode = SCNNode(geometry: head)
        headNode.position = SCNVector3(0, 0.45, 0)
        let shaftNode = SCNNode(geometry: shaft)
        shaftNode.position = SCNVector3(0, 0, 0)
        let nail = SCNNode()
        nail.addChildNode(headNode)
        nail.addChildNode(shaftNode)
        nail.position = SCNVector3(0, 0.1, 0.2)
        previewScene.rootNode.addChildNode(nail)
        nailNode = nail
    }

    @objc private func closeTapped() {
        let host = navigationController?.presentingViewController as? GameViewController
        dismiss(animated: true) {
            host?.restoreJobsiteChrome()
        }
    }
}
