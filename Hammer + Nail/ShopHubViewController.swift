//
//  ShopHubViewController.swift
//  Hammer + Nail
//
//  Single Shop sheet: Contractor Yard upgrades + Jobsite Shop (IAP),
///  reached from the side nail tab — not the burger menu.
//

import UIKit

enum ShopHubSegment: Int {
    case yard = 0
    case jobsite = 1
}

protocol ShopHubViewControllerDelegate: AnyObject {
    func shopHubDidChangeGameState()
    func shopHubDidRequestBlueprintRenovation()
}

/// Hosts Yard and Jobsite Shop behind one segmented control.
final class ShopHubViewController: UIViewController {
    weak var delegate: ShopHubViewControllerDelegate?

    private let gameModel: GameModel
    private let storeManager: StoreManager
    private var initialYardTab: YardTab
    private var initialSegment: ShopHubSegment

    private let segmentControl = UISegmentedControl(items: ["Yard", "Jobsite"])
    private let containerView = UIView()
    private var yardController: YardViewController!
    private var shopController: ShopViewController!
    private var embeddedControllers: [UIViewController] = []

    init(
        gameModel: GameModel,
        storeManager: StoreManager,
        startingAt segment: ShopHubSegment = .yard,
        yardTab: YardTab = .handles
    ) {
        self.gameModel = gameModel
        self.storeManager = storeManager
        self.initialSegment = segment
        self.initialYardTab = yardTab
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignArt.paperBackground
        title = "Shop"
        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(closeTapped)
        )
        if let nav = navigationController {
            nav.overrideUserInterfaceStyle = .light
            ConstructionTheme.applyReadableNavigationBar(to: nav)
        }

        DesignChrome.styleSegmentedControl(segmentControl)
        segmentControl.selectedSegmentIndex = initialSegment.rawValue
        segmentControl.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        segmentControl.translatesAutoresizingMaskIntoConstraints = false
        segmentControl.accessibilityLabel = "Shop section"

        containerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(segmentControl)
        view.addSubview(containerView)

        NSLayoutConstraint.activate([
            segmentControl.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10),
            segmentControl.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            segmentControl.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            segmentControl.heightAnchor.constraint(greaterThanOrEqualToConstant: 36),

            containerView.topAnchor.constraint(equalTo: segmentControl.bottomAnchor, constant: 8),
            containerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            containerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            containerView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        yardController = YardViewController(gameModel: gameModel)
        yardController.initialTab = initialYardTab
        yardController.embedsInShopHub = true
        yardController.delegate = self

        shopController = ShopViewController()
        shopController.storeManager = storeManager
        shopController.embedsInShopHub = true

        embeddedControllers = [yardController, shopController]
        for child in embeddedControllers {
            addChild(child)
            child.view.translatesAutoresizingMaskIntoConstraints = false
            containerView.addSubview(child.view)
            NSLayoutConstraint.activate([
                child.view.topAnchor.constraint(equalTo: containerView.topAnchor),
                child.view.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
                child.view.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
                child.view.trailingAnchor.constraint(equalTo: containerView.trailingAnchor)
            ])
            child.didMove(toParent: self)
        }

        showSegment(initialSegment, animated: false)
    }

    @objc private func segmentChanged() {
        let segment = ShopHubSegment(rawValue: segmentControl.selectedSegmentIndex) ?? .yard
        showSegment(segment, animated: true)
    }

    private func showSegment(_ segment: ShopHubSegment, animated: Bool) {
        let selected = segment == .yard ? yardController! : shopController!
        let apply = {
            for child in self.embeddedControllers {
                child.view.isHidden = child !== selected
                child.view.alpha = child === selected ? 1 : 0
            }
        }
        if animated, !DesignMotion.reduceMotion {
            UIView.transition(with: containerView, duration: 0.2, options: .transitionCrossDissolve, animations: apply)
        } else {
            apply()
        }
    }

    @objc private func closeTapped() {
        let host = navigationController?.presentingViewController as? GameViewController
        dismiss(animated: true) {
            host?.restoreJobsiteChrome()
        }
    }

    /// Opens a specific Yard tab from Next Goal / Welcome Back.
    func selectYardTab(_ tab: YardTab) {
        segmentControl.selectedSegmentIndex = ShopHubSegment.yard.rawValue
        showSegment(.yard, animated: false)
        yardController.selectTab(tab)
    }
}

extension ShopHubViewController: YardViewControllerDelegate {
    func yardDidChangeGameState() {
        delegate?.shopHubDidChangeGameState()
    }

    func yardDidRequestBlueprintRenovation() {
        delegate?.shopHubDidRequestBlueprintRenovation()
    }
}
