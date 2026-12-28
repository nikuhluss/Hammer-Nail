import UIKit
import SceneKit

// MARK: - Simple Color Cell for CollectionView
class ColorCell: UICollectionViewCell {
    static let identifier = "ColorCell"
    let colorView = UIView()
    private let lockBadge = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        contentView.addSubview(colorView)
        colorView.layer.cornerRadius = 22
        colorView.layer.borderWidth = 2
        colorView.layer.borderColor = UIColor.clear.cgColor
        colorView.translatesAutoresizingMaskIntoConstraints = false

        lockBadge.image = UIImage(systemName: "lock.fill")
        lockBadge.tintColor = ConstructionTheme.ink
        lockBadge.contentMode = .scaleAspectFit
        lockBadge.isHidden = true
        lockBadge.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(lockBadge)

        NSLayoutConstraint.activate([
            colorView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            colorView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),
            colorView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            colorView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -4),

            lockBadge.centerXAnchor.constraint(equalTo: colorView.centerXAnchor),
            lockBadge.centerYAnchor.constraint(equalTo: colorView.centerYAnchor),
            lockBadge.widthAnchor.constraint(equalToConstant: 14),
            lockBadge.heightAnchor.constraint(equalToConstant: 14)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        color: UIColor,
        isSelected: Bool,
        isLocked: Bool = false,
        accessibilityName: String? = nil
    ) {
        colorView.backgroundColor = color
        colorView.layer.borderColor = isSelected ? ConstructionTheme.ink.cgColor : ConstructionTheme.steel.withAlphaComponent(0.35).cgColor
        colorView.layer.borderWidth = isSelected ? 3 : 1.5
        colorView.alpha = isLocked ? 0.72 : 1
        lockBadge.isHidden = !isLocked
        accessibilityTraits = isSelected ? [.button, .selected] : .button
        if let accessibilityName {
            let state: String
            if isLocked {
                state = "Locked — unlock in Jobsite Shop"
            } else if isSelected {
                state = "Selected"
            } else {
                state = "Owned"
            }
            accessibilityLabel = "\(accessibilityName), \(state)"
        }
    }
}

class GameViewController: UIViewController, UICollectionViewDataSource, UICollectionViewDelegate, UICollectionViewDelegateFlowLayout {
    
    let gameCenter = GameCenterManager.shared
    var isGameCenterEnabled: Bool { gameCenter.isEnabled }
    
    @objc func menuOptionSelected(_ sender: UIButton) {
        toggleMenu() // Close the menu first

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            switch sender.tag {
            case 0:
                self.showLeaderboard()
            case 1:
                self.openWorkshop()
            case 2:
                self.updateAvailableColors()
                self.presentCustomizationScreen()
            case 3:
                // Always open the Shop. Loading / empty / error UI lives inside Jobsite Shop
                // so we never block behind a misleading "check your internet" alert.
                self.presentShop(manager: self.storeManager)
            case 4:
                self.openYard()
            case 5:
                self.openSettings()
            case 6:
                self.shareProgress()
            default:
                break
            }
        }
    }
    
    func setupMenuButton() {
        // Use original menu button and view setup, including overlay
        menuButton = UIButton(type: .system)
        menuButton.setImage(UIImage(systemName: "line.horizontal.3"), for: .normal)
        menuButton.tintColor = ConstructionTheme.ink
        menuButton.accessibilityLabel = "Menu"
        menuButton.addTarget(self, action: #selector(toggleMenu), for: .touchUpInside)
        menuButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(menuButton)

        overlayView = UIView()
        overlayView.backgroundColor = UIColor.black.withAlphaComponent(0.3)
        overlayView.isHidden = true
        overlayView.alpha = 0
        overlayView.translatesAutoresizingMaskIntoConstraints = false
        let tapRecognizer = UITapGestureRecognizer(target: self, action: #selector(overlayTapped))
        overlayView.addGestureRecognizer(tapRecognizer)
        view.addSubview(overlayView)

        menuView = UIView()
        // Opaque card fill — forced light surface so Dark Mode `.label` never washes out titles.
        menuView.backgroundColor = ConstructionTheme.cardFill
        menuView.layer.cornerRadius = 15
        menuView.layer.shadowOpacity = 0.3
        menuView.layer.shadowRadius = 10
        menuView.layer.shadowOffset = CGSize(width: 0, height: 5)
        menuView.isHidden = true
        menuView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(menuView)

        let menuStackView = UIStackView()
        menuStackView.axis = .vertical
        menuStackView.alignment = .fill
        menuStackView.distribution = .equalSpacing
        menuStackView.spacing = 0
        menuStackView.translatesAutoresizingMaskIntoConstraints = false
        menuView.addSubview(menuStackView)

        menuTitleLabel = UILabel()
        menuTitleLabel.text = MenuClarityCopy.panelTitle
        menuTitleLabel.font = ConstructionTheme.menuTitleFont()
        menuTitleLabel.textColor = ConstructionTheme.ink
        menuTitleLabel.textAlignment = .center
        menuTitleLabel.adjustsFontForContentSizeCategory = true
        menuTitleLabel.accessibilityTraits = .header
        menuStackView.addArrangedSubview(menuTitleLabel)

        let menuSubtitle = UILabel()
        menuSubtitle.text = MenuClarityCopy.panelSubtitle
        menuSubtitle.font = ConstructionTheme.yardMetaFont()
        menuSubtitle.textColor = ConstructionTheme.inkSecondary
        menuSubtitle.textAlignment = .center
        menuSubtitle.adjustsFontForContentSizeCategory = true
        menuSubtitle.numberOfLines = 0
        menuStackView.addArrangedSubview(menuSubtitle)
        menuStackView.setCustomSpacing(16, after: menuSubtitle)

        let options = MenuClarityCopy.options

        for (index, option) in options.enumerated() {
            let button = UIButton(type: .system)
            button.setTitle(option.title, for: .normal)
            button.setTitleColor(ConstructionTheme.ink, for: .normal)
            button.titleLabel?.font = ConstructionTheme.menuOptionFont()
            button.titleLabel?.adjustsFontForContentSizeCategory = true
            button.titleLabel?.numberOfLines = 2
            button.titleLabel?.textAlignment = .center
            button.contentHorizontalAlignment = .center
            button.tag = index
            button.accessibilityLabel = option.title
            button.accessibilityHint = option.accessibilityHint
            button.addTarget(self, action: #selector(menuOptionSelected(_:)), for: .touchUpInside)

            menuStackView.addArrangedSubview(button)
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 50).isActive = true

            if index < options.count - 1 {
                let separator = createSeparator()
                menuStackView.addArrangedSubview(separator)
                menuStackView.setCustomSpacing(0, after: button)
                menuStackView.setCustomSpacing(0, after: separator)
            }
        }

        let closeSeparator = createSeparator()
        menuStackView.addArrangedSubview(closeSeparator)
        menuStackView.setCustomSpacing(10, after: closeSeparator)

        let closeButton = UIButton(type: .system)
        closeButton.setTitle("Close", for: .normal)
        closeButton.setTitleColor(UIColor(red: 0.75, green: 0.12, blue: 0.12, alpha: 1), for: .normal)
        closeButton.titleLabel?.font = ConstructionTheme.menuOptionFont()
        closeButton.titleLabel?.adjustsFontForContentSizeCategory = true
        closeButton.addTarget(self, action: #selector(toggleMenu), for: .touchUpInside)
        menuStackView.addArrangedSubview(closeButton)
        closeButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 50).isActive = true

        // --- Constraints (Keep Original + Add StackView Constraints) ---
        NSLayoutConstraint.activate([
            // ... (Keep existing overlay, menuButton, menuView constraints) ...
            overlayView.topAnchor.constraint(equalTo: view.topAnchor),
            overlayView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            overlayView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlayView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            menuButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            menuButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            menuButton.widthAnchor.constraint(equalToConstant: 44),
            menuButton.heightAnchor.constraint(equalToConstant: 44),
            menuView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            menuView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            menuView.widthAnchor.constraint(equalToConstant: 320),
            menuView.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 20),
            menuView.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20),

            // Stack View inside Menu View
            menuStackView.topAnchor.constraint(equalTo: menuView.topAnchor, constant: 20),
            menuStackView.bottomAnchor.constraint(equalTo: menuView.bottomAnchor, constant: -20),
            menuStackView.leadingAnchor.constraint(equalTo: menuView.leadingAnchor, constant: 16),
            menuStackView.trailingAnchor.constraint(equalTo: menuView.trailingAnchor, constant: -16),
        ])
    }
    
    /// Scores every hit immediately — swing animation never drops taps or hold ticks.
    func hammerAction(fromHold: Bool = false) {
        guard hammerNode != nil, nailNode != nil, gameModel != nil else { return }

        let nailsBefore = gameModel.state.totalNailsHammered
        let resolution: HitResolution
        if fromHold {
            resolution = GameplayHitScoring.resolveHoldTick(model: gameModel)
        } else {
            resolution = GameplayHitScoring.resolveManualHit(
                model: gameModel,
                timing: &perfectStrikeTiming
            )
        }

        animateHammerSwing(jobsCompleted: resolution.jobsCompleted.count)
        updateNailDepth(animated: true, presentFreshNail: finishedNail(
            jobsJustCompleted: resolution.jobsCompleted.count,
            nailsBefore: nailsBefore
        ))
        refreshHUD()
        playHitFeedback(resolution: resolution)
        showFloatingNailGain(amount: resolution.displayNails, perfect: resolution.wasPerfectStrike)
        emitSawdustBurst()

        if !resolution.jobsCompleted.isEmpty {
            announceJobCompletions(resolution.jobsCompleted, bucks: resolution.builderBucksEarned)
        }

        if isGameCenterEnabled {
            gameCenter.submitScore(gameModel.state.totalNailsHammered)
        }
    }
    
    @objc func hammerButtonTapped() {
        guard !isAutoHammering else { return }
        hammerAction(fromHold: false)
    }

    func authenticateLocalPlayer() {
        gameCenter.configure(hostViewController: self)
        gameCenter.authenticate(from: self)
    }
    
    func submitScore(_ score: Int) {
        gameCenter.submitScore(score)
    }
    
    func showLeaderboard() {
        gameCenter.showLeaderboard(from: self)
    }


    // MARK: - Properties (Original + New Customization)

    // SceneKit components (Original)
    var scnView: SCNView!
    var scnScene: SCNScene!
    var hammerNode: SCNNode!
    var nailNode: SCNNode!
    var boardNode: SCNNode!
    /// Tracks last applied board wood so we only rebuild materials on chapter change.
    var appliedWoodSpecies: WoodSpecies?
    var sawdustParticleNode: SCNNode?

    // Idle clicker game model (persisted)
    var gameModel: GameModel!
    var idleTimer: Timer?
    var autosaveTimer: Timer?
    var lastTickDate: Date = Date()
    /// Periodic disk flush so a mid-session crash loses at most ~30s of idle progress.
    private let autosaveInterval: TimeInterval = 30

    // UI Elements
    var nailsLabel: UILabel!
    var bucksLabel: UILabel!
    var jobLabel: UILabel!
    var jobProgressView: UIProgressView!
    var rateLabel: UILabel!
    var yardButton: UIButton!
    var hammerButton: UIButton!
    var autoHammerTimer: Timer?
    var isAutoHammering = false

    // Phase 1 feel — sound/haptics, nail sink, banners, perfect strike
    var perfectStrikeTiming = PerfectStrikeTiming()
    let jobBannerQueue = JobCompletionBannerQueue()
    var jobBannerView: UIView?
    var jobBannerHideWorkItem: DispatchWorkItem?
    var floatingFeedbackContainer: UIView!
    var sceneTapRecognizer: UITapGestureRecognizer?

    // Phase 3 — Golden Nail, Foreman Rush, Next Goal, Daily Check-In
    var goldenNailButton: UIButton!
    var foremanRushLabel: UILabel!
    var nextGoalButton: UIButton!
    var dailyBonusBanner: UIView?
    private var dailyBonusPayoutLabel: UILabel?
    private var dailyBonusBannerStreakDay = 0
    private var goldenNailAboveBanner: NSLayoutConstraint?
    private var goldenNailAboveYard: NSLayoutConstraint!
    private var pendingOfflineSummary: OfflineProgressSummary?
    var goldenNailShimmer: CABasicAnimation?

    // Menu Elements
    var menuButton: UIButton!
    var menuView: UIView!
    var menuTitleLabel: UILabel!
    var isMenuOpen = false
    var overlayView: UIView!

    // Animation Keys
    let hammerAnimationKey = "hammerSwingAnimation"
    let nailAnimationKey = "nailSinkAnimation"

    /// Active hammer handedness for rest pose + swing arc (mirrors Settings).
    var activeHammerSide: HammerSide = PlayerFeedbackPreferences.hammerSide

    var customizationContainerView: UIView! // Main view for customization UI
    var hammerPreviewView: SCNView!        // SCNView for the hammer preview
    var previewScene: SCNScene!            // Scene specifically for the preview
    var previewHammerNode: SCNNode?        // The cloned hammer node for the preview display
    var previewHammerHeadNode: SCNNode?    // Reference to the head part of the preview hammer
    var previewHammerHandleNode: SCNNode?  // Reference to the handle part of the preview hammer
    var headColorCollectionView: UICollectionView!
    var handleColorCollectionView: UICollectionView!
    var previewColorNameLabel: UILabel!
    var previewStatusBadge: UILabel!
    var customizeSaveButton: UIButton!
    var lastEditedCustomizePart: CustomizePart = .head
    var appliedNailFinishID: String?
    var achievementToastView: UIView?

    enum CustomizePart {
        case head
        case handle
    }

    /// Full Customize palette (free + Shop packs, including locked).
    var customizePalette: [HammerColorSwatch] = CustomizeColorCatalog.allSwatches
    /// Equippable colors only (free + owned Shop packs) — used when applying to the game hammer.
    var availableColorOptions: [UIColor] = []
    /// Legacy base colors kept for fallback apply paths.
    let baseColorOptions: [UIColor] = CustomizeColorCatalog.baseSwatches.map(\.color)

    // Preview / equip indices into `customizePalette`
    var selectedHeadColorIndex: Int = 0
    var selectedHandleColorIndex: Int = 1
    /// Last equipped indices (owned only) — restored if preview lands on a locked Shop color.
    var equippedHeadColorIndex: Int = 0
    var equippedHandleColorIndex: Int = 1

    // Keys for UserDefaults persistence
    let headColorIndexKey = "selectedHeadColorIndex"
    let handleColorIndexKey = "selectedHandleColorIndex"
    let headColorIDKey = "selectedHeadColorID"
    let handleColorIDKey = "selectedHandleColorID"
    var storeManager: StoreManager!

    /// Unit tests host this app process. Skip gameplay bootstrap so autosave / load
    /// cannot race isolated `GamePersistence.directoryOverride` fixtures.
    private var isRunningUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()

        if isRunningUnitTests {
            return
        }

        storeManager = StoreManager()
        loadOrCreateGame()

        NotificationCenter.default.addObserver(self, selector: #selector(handlePurchasesUpdated(_:)), name: .purchasesUpdated, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleConsumableCredited(_:)), name: .consumableCredited, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(appDidEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(appWillEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleHammerSideDidChange(_:)), name: .hammerSideDidChange, object: nil)

        storeManager.onConsumablePurchase = { [weak self] _, bucks, transactionID in
            guard let self else { return }
            DispatchQueue.main.async {
                _ = self.gameModel.creditBuilderBucks(bucks, transactionID: transactionID)
                self.persistGame()
                self.refreshHUD()
            }
        }

        updateAvailableColors()
        loadCustomization()

        setupView()
        setupScene()
        setupCamera()
        setupLights()

        createHammer()
        createNail()
        updateNailDepth(animated: false, presentFreshNail: false)

        applyHammerColors(headColorIndex: selectedHeadColorIndex, handleColorIndex: selectedHandleColorIndex)

        setupUI()
        setupFloatingFeedbackLayer()
        setupHammerButton()
        setupYardButton()
        setupPhase3HUD()
        setupMenuButton()
        setupCustomizationUI()
        setupSceneTapToHammer()
        HammerFeedbackPlayer.shared.prepare()

        authenticateLocalPlayer()
        startIdleTimer()
        startAutosaveTimer()

        let offline = gameModel.applyOfflineProgress()
        refreshHUD()
        updateNailDepth(animated: false, presentFreshNail: false)
        if let offline, offline.nailsEarned > 0 || offline.builderBucksEarned > 0 {
            pendingOfflineSummary = offline
        }
        persistGame()
        performiCloudSync(showToast: false)

        Task {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            await storeManager.updatePurchasedStatus()
            await storeManager.requestProducts()
            syncProEntitlement()
            updateAvailableColors()
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !isRunningUnitTests else { return }
        presentReturnSurfacesIfNeeded()
    }

    // MARK: - Setup Methods (Original + New)

    // Original Setup Methods (Keep these as they are)
    func setupView() {
        scnView = self.view as? SCNView
        scnView.showsStatistics = false
        scnView.backgroundColor = ConstructionTheme.sawdust
        scnView.allowsCameraControl = false
        scnView.isUserInteractionEnabled = true
    }

    func setupFloatingFeedbackLayer() {
        floatingFeedbackContainer = UIView()
        floatingFeedbackContainer.isUserInteractionEnabled = false
        floatingFeedbackContainer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(floatingFeedbackContainer)
        NSLayoutConstraint.activate([
            floatingFeedbackContainer.topAnchor.constraint(equalTo: view.topAnchor),
            floatingFeedbackContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            floatingFeedbackContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            floatingFeedbackContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    func setupSceneTapToHammer() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleSceneTap(_:)))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        scnView.addGestureRecognizer(tap)
        sceneTapRecognizer = tap
    }

    func setupScene() {
        scnScene = SCNScene()
        scnView.scene = scnScene
    }

    func setupCamera() {
        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        // Use original positions
        cameraNode.position = SCNVector3(x: 0, y: 1, z: 8)
        cameraNode.eulerAngles = SCNVector3(x: -0.1, y: 0, z: 0)
        scnScene.rootNode.addChildNode(cameraNode)
    }

    func setupLights() {
        // Use original lighting setup
        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .directional
        keyLight.light?.color = UIColor.white
        keyLight.light?.intensity = 1000
        keyLight.light?.castsShadow = true
        keyLight.position = SCNVector3(x: -5, y: 5, z: 5)
        keyLight.eulerAngles = SCNVector3(x: -.pi / 3, y: -.pi / 4, z: 0)
        scnScene.rootNode.addChildNode(keyLight)

        let fillLight = SCNNode()
        fillLight.light = SCNLight()
        fillLight.light?.type = .ambient
        fillLight.light?.color = UIColor(white: 0.5, alpha: 1.0)
        fillLight.light?.intensity = 400
        scnScene.rootNode.addChildNode(fillLight)
    }

    func setupUI() {
        bucksLabel = UILabel()
        bucksLabel.font = UIFont.systemFont(ofSize: 22, weight: .bold)
        bucksLabel.textColor = ConstructionTheme.darkWood
        bucksLabel.textAlignment = .center
        bucksLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bucksLabel)

        nailsLabel = UILabel()
        nailsLabel.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        nailsLabel.textColor = ConstructionTheme.wood
        nailsLabel.textAlignment = .center
        nailsLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(nailsLabel)

        jobLabel = UILabel()
        jobLabel.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
        jobLabel.textColor = ConstructionTheme.blueprint
        jobLabel.textAlignment = .center
        jobLabel.numberOfLines = 2
        jobLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(jobLabel)

        jobProgressView = UIProgressView(progressViewStyle: .default)
        jobProgressView.progressTintColor = ConstructionTheme.safetyOrange
        jobProgressView.trackTintColor = UIColor.white.withAlphaComponent(0.7)
        jobProgressView.layer.cornerRadius = 4
        jobProgressView.clipsToBounds = true
        jobProgressView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(jobProgressView)

        rateLabel = UILabel()
        rateLabel.font = UIFont.systemFont(ofSize: 13, weight: .medium)
        rateLabel.textColor = ConstructionTheme.steel
        rateLabel.textAlignment = .center
        rateLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(rateLabel)

        NSLayoutConstraint.activate([
            bucksLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            bucksLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 56),
            bucksLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -56),

            nailsLabel.topAnchor.constraint(equalTo: bucksLabel.bottomAnchor, constant: 4),
            nailsLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            nailsLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            jobLabel.topAnchor.constraint(equalTo: nailsLabel.bottomAnchor, constant: 10),
            jobLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            jobLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),

            jobProgressView.topAnchor.constraint(equalTo: jobLabel.bottomAnchor, constant: 8),
            jobProgressView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 40),
            jobProgressView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -40),
            jobProgressView.heightAnchor.constraint(equalToConstant: 10),

            rateLabel.topAnchor.constraint(equalTo: jobProgressView.bottomAnchor, constant: 6),
            rateLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            rateLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20)
        ])

        refreshHUD()
    }

    func setupHammerButton() {
        hammerButton = UIButton(type: .system)
        hammerButton.setTitle("HAMMER", for: .normal)
        hammerButton.titleLabel?.font = UIFont.systemFont(ofSize: 24, weight: .bold)
        hammerButton.setTitleColor(.white, for: .normal)
        hammerButton.backgroundColor = ConstructionTheme.safetyOrange
        hammerButton.layer.cornerRadius = 10
        hammerButton.layer.shadowColor = UIColor.black.cgColor
        hammerButton.layer.shadowOffset = CGSize(width: 0, height: 2)
        hammerButton.layer.shadowRadius = 3
        hammerButton.layer.shadowOpacity = 0.3
        hammerButton.translatesAutoresizingMaskIntoConstraints = false

        hammerButton.addTarget(self, action: #selector(hammerButtonTapped), for: .touchDown)
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.3
        hammerButton.addGestureRecognizer(longPress)

        view.addSubview(hammerButton)

        NSLayoutConstraint.activate([
            hammerButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            hammerButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            hammerButton.widthAnchor.constraint(equalToConstant: 220),
            hammerButton.heightAnchor.constraint(equalToConstant: 65)
        ])
    }

    func setupYardButton() {
        yardButton = UIButton(type: .system)
        yardButton.setTitle("CONTRACTOR YARD", for: .normal)
        yardButton.titleLabel?.font = UIFont.systemFont(ofSize: 15, weight: .bold)
        yardButton.setTitleColor(ConstructionTheme.darkWood, for: .normal)
        yardButton.backgroundColor = ConstructionTheme.hardHat
        yardButton.layer.cornerRadius = 10
        yardButton.translatesAutoresizingMaskIntoConstraints = false
        yardButton.addTarget(self, action: #selector(openYard), for: .touchUpInside)
        view.addSubview(yardButton)

        NSLayoutConstraint.activate([
            yardButton.bottomAnchor.constraint(equalTo: hammerButton.topAnchor, constant: -12),
            yardButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            yardButton.widthAnchor.constraint(equalToConstant: 220),
            yardButton.heightAnchor.constraint(equalToConstant: 44)
        ])
    }

    /// Compact Phase 3 cues: Next Goal workshop tag, Foreman Rush ribbon, Golden Nail catch.
    func setupPhase3HUD() {
        nextGoalButton = UIButton(type: .system)
        var goalConfig = UIButton.Configuration.plain()
        goalConfig.contentInsets = NSDirectionalEdgeInsets(top: 5, leading: 12, bottom: 5, trailing: 12)
        goalConfig.titleLineBreakMode = .byTruncatingTail
        goalConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.systemFont(ofSize: 12, weight: .semibold)
            outgoing.foregroundColor = ConstructionTheme.ink
            return outgoing
        }
        nextGoalButton.configuration = goalConfig
        nextGoalButton.backgroundColor = ConstructionTheme.cardFill
        nextGoalButton.layer.cornerRadius = 10
        nextGoalButton.layer.borderWidth = 1
        nextGoalButton.layer.borderColor = ConstructionTheme.darkWood.withAlphaComponent(0.28).cgColor
        nextGoalButton.translatesAutoresizingMaskIntoConstraints = false
        nextGoalButton.accessibilityIdentifier = "nextGoalCue"
        nextGoalButton.addTarget(self, action: #selector(openYard), for: .touchUpInside)
        view.addSubview(nextGoalButton)

        foremanRushLabel = UILabel()
        foremanRushLabel.font = UIFont.systemFont(ofSize: 12, weight: .heavy)
        foremanRushLabel.textColor = Phase3Chrome.brassInk
        foremanRushLabel.textAlignment = .center
        foremanRushLabel.backgroundColor = Phase3Chrome.brass
        foremanRushLabel.layer.cornerRadius = 10
        foremanRushLabel.clipsToBounds = true
        foremanRushLabel.layer.borderWidth = 1
        foremanRushLabel.layer.borderColor = Phase3Chrome.brassDark.cgColor
        foremanRushLabel.isHidden = true
        foremanRushLabel.accessibilityIdentifier = "foremanRushCountdown"
        foremanRushLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(foremanRushLabel)

        goldenNailButton = UIButton(type: .custom)
        var nailConfig = UIButton.Configuration.plain()
        nailConfig.image = Phase3Chrome.goldenNailImage(pointSize: 34)
        nailConfig.title = "Golden Nail"
        nailConfig.imagePadding = 4
        nailConfig.contentInsets = NSDirectionalEdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 12)
        nailConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = UIFont.systemFont(ofSize: 13, weight: .bold)
            outgoing.foregroundColor = Phase3Chrome.brassInk
            return outgoing
        }
        goldenNailButton.configuration = nailConfig
        goldenNailButton.backgroundColor = Phase3Chrome.brassLight.withAlphaComponent(0.92)
        goldenNailButton.layer.cornerRadius = 18
        goldenNailButton.layer.borderWidth = 1.5
        goldenNailButton.layer.borderColor = Phase3Chrome.brassDark.cgColor
        goldenNailButton.isHidden = true
        goldenNailButton.accessibilityIdentifier = "goldenNailButton"
        goldenNailButton.accessibilityLabel = "Golden Nail — tap for Foreman Rush or Builder Bucks"
        goldenNailButton.translatesAutoresizingMaskIntoConstraints = false
        goldenNailButton.addTarget(self, action: #selector(goldenNailTapped), for: .touchUpInside)
        view.addSubview(goldenNailButton)

        goldenNailAboveYard = goldenNailButton.bottomAnchor.constraint(equalTo: yardButton.topAnchor, constant: -14)
        NSLayoutConstraint.activate([
            nextGoalButton.topAnchor.constraint(equalTo: rateLabel.bottomAnchor, constant: 6),
            nextGoalButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            nextGoalButton.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 56),
            nextGoalButton.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -56),
            nextGoalButton.heightAnchor.constraint(equalToConstant: 28),

            foremanRushLabel.topAnchor.constraint(equalTo: nextGoalButton.bottomAnchor, constant: 6),
            foremanRushLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            foremanRushLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 120),
            foremanRushLabel.heightAnchor.constraint(equalToConstant: 26),

            // Keep Golden Nail off the active nail — lower-right above the Yard button.
            goldenNailButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            goldenNailAboveYard,
            goldenNailButton.heightAnchor.constraint(equalToConstant: 38),
        ])
    }

    // Helper for menu separators
    func createSeparator() -> UIView {
        let separator = UIView()
        separator.backgroundColor = ConstructionTheme.steel.withAlphaComponent(0.35)
        separator.translatesAutoresizingMaskIntoConstraints = false
        separator.heightAnchor.constraint(equalToConstant: 1).isActive = true
        return separator
    }


    // --- Customization UI Setup ---
    func setupCustomizationUI() {
        customizationContainerView = UIView()
        customizationContainerView.backgroundColor = ConstructionTheme.cardFill
        customizationContainerView.layer.cornerRadius = 20
        customizationContainerView.layer.shadowColor = UIColor.black.cgColor
        customizationContainerView.layer.shadowOffset = CGSize(width: 0, height: 5)
        customizationContainerView.layer.shadowRadius = 15
        customizationContainerView.layer.shadowOpacity = 0.3
        customizationContainerView.isHidden = true
        customizationContainerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(customizationContainerView)

        let closeButton = UIButton(type: .system)
        closeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeButton.tintColor = ConstructionTheme.inkSecondary
        closeButton.accessibilityLabel = "Close customize"
        closeButton.addTarget(self, action: #selector(hideCustomizationScreenWrapper), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        customizationContainerView.addSubview(closeButton)

        let titleLabel = UILabel()
        titleLabel.text = "Customize Workshop"
        titleLabel.font = ConstructionTheme.menuTitleFont()
        titleLabel.textColor = ConstructionTheme.ink
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.accessibilityTraits = .header
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        customizationContainerView.addSubview(titleLabel)

        let customizeHint = UILabel()
        customizeHint.text = "Paint the hammer, then open Nail Finishes & Board Stains for play-earned looks."
        customizeHint.font = ConstructionTheme.yardMetaFont()
        customizeHint.textColor = ConstructionTheme.inkSecondary
        customizeHint.textAlignment = .center
        customizeHint.numberOfLines = 0
        customizeHint.adjustsFontForContentSizeCategory = true
        customizeHint.translatesAutoresizingMaskIntoConstraints = false
        customizationContainerView.addSubview(customizeHint)

        // Preview chrome: label header is OUTSIDE the SceneKit viewport (never overlays the hammer).
        let previewChrome = UIView()
        previewChrome.backgroundColor = ConstructionTheme.cardFill
        previewChrome.layer.cornerRadius = 14
        previewChrome.layer.borderWidth = 1
        previewChrome.layer.borderColor = ConstructionTheme.steel.withAlphaComponent(0.25).cgColor
        previewChrome.clipsToBounds = true
        previewChrome.translatesAutoresizingMaskIntoConstraints = false
        customizationContainerView.addSubview(previewChrome)

        let previewHeader = UIStackView()
        previewHeader.axis = .vertical
        previewHeader.alignment = .fill
        previewHeader.spacing = 6
        previewHeader.translatesAutoresizingMaskIntoConstraints = false
        previewChrome.addSubview(previewHeader)

        let namePill = UIView()
        namePill.backgroundColor = ConstructionTheme.sawdust
        namePill.layer.cornerRadius = 10
        namePill.translatesAutoresizingMaskIntoConstraints = false

        previewColorNameLabel = UILabel()
        previewColorNameLabel.font = ConstructionTheme.yardTitleFont()
        previewColorNameLabel.textColor = ConstructionTheme.ink
        previewColorNameLabel.textAlignment = .center
        previewColorNameLabel.numberOfLines = 2
        previewColorNameLabel.adjustsFontForContentSizeCategory = true
        previewColorNameLabel.translatesAutoresizingMaskIntoConstraints = false
        namePill.addSubview(previewColorNameLabel)
        previewHeader.addArrangedSubview(namePill)

        let statusRow = UIView()
        statusRow.translatesAutoresizingMaskIntoConstraints = false
        previewStatusBadge = UILabel()
        previewStatusBadge.font = ConstructionTheme.yardMetaFont()
        previewStatusBadge.textAlignment = .center
        previewStatusBadge.adjustsFontForContentSizeCategory = true
        previewStatusBadge.layer.cornerRadius = 10
        previewStatusBadge.clipsToBounds = true
        previewStatusBadge.translatesAutoresizingMaskIntoConstraints = false
        statusRow.addSubview(previewStatusBadge)
        previewHeader.addArrangedSubview(statusRow)

        hammerPreviewView = SCNView()
        hammerPreviewView.backgroundColor = ConstructionTheme.sawdust
        hammerPreviewView.layer.cornerRadius = 10
        hammerPreviewView.clipsToBounds = true
        hammerPreviewView.translatesAutoresizingMaskIntoConstraints = false
        previewChrome.addSubview(hammerPreviewView)
        setupPreviewScene()

        let headLabel = UILabel()
        headLabel.text = "Head Color"
        headLabel.font = ConstructionTheme.yardTitleFont()
        headLabel.textColor = ConstructionTheme.ink
        headLabel.textAlignment = .left
        headLabel.adjustsFontForContentSizeCategory = true
        headLabel.translatesAutoresizingMaskIntoConstraints = false
        customizationContainerView.addSubview(headLabel)

        headColorCollectionView = createColorCollectionView()
        customizationContainerView.addSubview(headColorCollectionView)

        let handleLabel = UILabel()
        handleLabel.text = "Handle Color"
        handleLabel.font = ConstructionTheme.yardTitleFont()
        handleLabel.textColor = ConstructionTheme.ink
        handleLabel.textAlignment = .left
        handleLabel.adjustsFontForContentSizeCategory = true
        handleLabel.translatesAutoresizingMaskIntoConstraints = false
        customizationContainerView.addSubview(handleLabel)

        handleColorCollectionView = createColorCollectionView()
        customizationContainerView.addSubview(handleColorCollectionView)

        customizeSaveButton = UIButton(type: .system)
        customizeSaveButton.setTitle("Save & Close", for: .normal)
        customizeSaveButton.titleLabel?.font = ConstructionTheme.yardBuyFont()
        customizeSaveButton.titleLabel?.adjustsFontForContentSizeCategory = true
        customizeSaveButton.setTitleColor(ShopRowCopy.buyButtonForegroundColor(), for: .normal)
        customizeSaveButton.backgroundColor = ConstructionTheme.ownedBadgeFill
        customizeSaveButton.layer.cornerRadius = 12
        customizeSaveButton.addTarget(self, action: #selector(saveCustomizationAndClose), for: .touchUpInside)
        customizeSaveButton.translatesAutoresizingMaskIntoConstraints = false
        customizationContainerView.addSubview(customizeSaveButton)

        let finishesButton = UIButton(type: .system)
        finishesButton.setTitle("Nail Finishes & Board Stains", for: .normal)
        finishesButton.titleLabel?.font = ConstructionTheme.yardBuyFont()
        finishesButton.titleLabel?.adjustsFontForContentSizeCategory = true
        finishesButton.setTitleColor(.white, for: .normal)
        finishesButton.backgroundColor = ConstructionTheme.blueprint
        finishesButton.layer.cornerRadius = 12
        finishesButton.accessibilityIdentifier = "customize.finishes"
        finishesButton.addTarget(self, action: #selector(openCosmeticPicker), for: .touchUpInside)
        finishesButton.translatesAutoresizingMaskIntoConstraints = false
        customizationContainerView.addSubview(finishesButton)

        let padding: CGFloat = 16
        let carouselHeight: CGFloat = 58

        NSLayoutConstraint.activate([
            customizationContainerView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            customizationContainerView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            customizationContainerView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.9),
            customizationContainerView.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            customizationContainerView.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),

            closeButton.topAnchor.constraint(equalTo: customizationContainerView.topAnchor, constant: 8),
            closeButton.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor, constant: 8),
            closeButton.widthAnchor.constraint(equalToConstant: 40),
            closeButton.heightAnchor.constraint(equalToConstant: 40),

            titleLabel.topAnchor.constraint(equalTo: customizationContainerView.topAnchor, constant: padding),
            titleLabel.centerXAnchor.constraint(equalTo: customizationContainerView.centerXAnchor),
            titleLabel.leadingAnchor.constraint(greaterThanOrEqualTo: closeButton.trailingAnchor, constant: 4),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: customizationContainerView.trailingAnchor, constant: -padding),

            customizeHint.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6),
            customizeHint.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor, constant: padding),
            customizeHint.trailingAnchor.constraint(equalTo: customizationContainerView.trailingAnchor, constant: -padding),

            previewChrome.topAnchor.constraint(equalTo: customizeHint.bottomAnchor, constant: 10),
            previewChrome.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor, constant: padding),
            previewChrome.trailingAnchor.constraint(equalTo: customizationContainerView.trailingAnchor, constant: -padding),

            previewHeader.topAnchor.constraint(equalTo: previewChrome.topAnchor, constant: 10),
            previewHeader.leadingAnchor.constraint(equalTo: previewChrome.leadingAnchor, constant: 10),
            previewHeader.trailingAnchor.constraint(equalTo: previewChrome.trailingAnchor, constant: -10),

            previewColorNameLabel.topAnchor.constraint(equalTo: namePill.topAnchor, constant: 8),
            previewColorNameLabel.bottomAnchor.constraint(equalTo: namePill.bottomAnchor, constant: -8),
            previewColorNameLabel.leadingAnchor.constraint(equalTo: namePill.leadingAnchor, constant: 10),
            previewColorNameLabel.trailingAnchor.constraint(equalTo: namePill.trailingAnchor, constant: -10),

            previewStatusBadge.topAnchor.constraint(equalTo: statusRow.topAnchor),
            previewStatusBadge.bottomAnchor.constraint(equalTo: statusRow.bottomAnchor),
            previewStatusBadge.centerXAnchor.constraint(equalTo: statusRow.centerXAnchor),
            previewStatusBadge.leadingAnchor.constraint(greaterThanOrEqualTo: statusRow.leadingAnchor),
            previewStatusBadge.trailingAnchor.constraint(lessThanOrEqualTo: statusRow.trailingAnchor),
            previewStatusBadge.heightAnchor.constraint(greaterThanOrEqualToConstant: 26),

            // SceneKit viewport is dedicated hammer space — labels never overlay it.
            hammerPreviewView.topAnchor.constraint(equalTo: previewHeader.bottomAnchor, constant: 10),
            hammerPreviewView.leadingAnchor.constraint(equalTo: previewChrome.leadingAnchor, constant: 8),
            hammerPreviewView.trailingAnchor.constraint(equalTo: previewChrome.trailingAnchor, constant: -8),
            hammerPreviewView.bottomAnchor.constraint(equalTo: previewChrome.bottomAnchor, constant: -8),
            // Tall enough viewport for a vertical hammer with padding at both ends.
            hammerPreviewView.heightAnchor.constraint(equalTo: customizationContainerView.widthAnchor, multiplier: 0.48),

            headLabel.topAnchor.constraint(equalTo: previewChrome.bottomAnchor, constant: 12),
            headLabel.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor, constant: padding),
            headLabel.trailingAnchor.constraint(equalTo: customizationContainerView.trailingAnchor, constant: -padding),

            headColorCollectionView.topAnchor.constraint(equalTo: headLabel.bottomAnchor, constant: 4),
            headColorCollectionView.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor),
            headColorCollectionView.trailingAnchor.constraint(equalTo: customizationContainerView.trailingAnchor),
            headColorCollectionView.heightAnchor.constraint(equalToConstant: carouselHeight),

            handleLabel.topAnchor.constraint(equalTo: headColorCollectionView.bottomAnchor, constant: 10),
            handleLabel.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor, constant: padding),
            handleLabel.trailingAnchor.constraint(equalTo: customizationContainerView.trailingAnchor, constant: -padding),

            handleColorCollectionView.topAnchor.constraint(equalTo: handleLabel.bottomAnchor, constant: 4),
            handleColorCollectionView.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor),
            handleColorCollectionView.trailingAnchor.constraint(equalTo: customizationContainerView.trailingAnchor),
            handleColorCollectionView.heightAnchor.constraint(equalToConstant: carouselHeight),

            finishesButton.topAnchor.constraint(equalTo: handleColorCollectionView.bottomAnchor, constant: 12),
            finishesButton.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor, constant: padding),
            finishesButton.trailingAnchor.constraint(equalTo: customizationContainerView.trailingAnchor, constant: -padding),
            finishesButton.heightAnchor.constraint(equalToConstant: 44),

            customizeSaveButton.topAnchor.constraint(equalTo: finishesButton.bottomAnchor, constant: 10),
            customizeSaveButton.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor, constant: padding),
            customizeSaveButton.trailingAnchor.constraint(equalTo: customizationContainerView.trailingAnchor, constant: -padding),
            customizeSaveButton.heightAnchor.constraint(equalToConstant: 48),
            customizeSaveButton.bottomAnchor.constraint(equalTo: customizationContainerView.bottomAnchor, constant: -padding)
        ])

        refreshCustomizePreviewChrome()
    }

    @objc func openCosmeticPicker() {
        let picker = CosmeticPickerViewController(gameModel: gameModel)
        picker.delegate = self
        let nav = UINavigationController(rootViewController: picker)
        presentJobsiteSheet(nav)
    }

    // --- NEW: Helper to create Collection Views ---
    func createColorCollectionView() -> UICollectionView {
        let layout = UICollectionViewFlowLayout()
        layout.scrollDirection = .horizontal
        layout.itemSize = CGSize(width: 50, height: 50) // Square items for colors
        layout.minimumLineSpacing = 10
        // Extra trailing inset so the last swatch never clips the card edge.
        layout.sectionInset = UIEdgeInsets(top: 5, left: 16, bottom: 5, right: 28)

        let collectionView = UICollectionView(frame: .zero, collectionViewLayout: layout)
        collectionView.dataSource = self
        collectionView.delegate = self
        collectionView.register(ColorCell.self, forCellWithReuseIdentifier: ColorCell.identifier)
        collectionView.backgroundColor = .clear // Make background transparent
        collectionView.showsHorizontalScrollIndicator = false
        collectionView.translatesAutoresizingMaskIntoConstraints = false
        return collectionView
    }

    // --- Setup Preview Scene ---
    func setupPreviewScene() {
        previewScene = SCNScene()
        previewScene.background.contents = ConstructionTheme.sawdust
        hammerPreviewView.scene = previewScene
        // Disable free camera control so framing stays consistent (no accidental clip).
        hammerPreviewView.allowsCameraControl = false
        hammerPreviewView.autoenablesDefaultLighting = false
        hammerPreviewView.isPlaying = true

        let cameraNode = SCNNode()
        cameraNode.name = "previewCamera"
        cameraNode.camera = SCNCamera()
        // Vertical FOV framed for a tall hammer with comfortable top/bottom padding.
        cameraNode.camera?.fieldOfView = 40
        cameraNode.camera?.zNear = 0.1
        cameraNode.camera?.zFar = 100
        cameraNode.position = SCNVector3(0, 0, 5.4)
        cameraNode.look(at: SCNVector3(0, 0, 0))
        previewScene.rootNode.addChildNode(cameraNode)

        let ambientLight = SCNNode()
        ambientLight.light = SCNLight()
        ambientLight.light?.type = .ambient
        ambientLight.light?.intensity = 700
        ambientLight.light?.color = UIColor(white: 0.9, alpha: 1.0)
        previewScene.rootNode.addChildNode(ambientLight)

        let directionalLight = SCNNode()
        directionalLight.light = SCNLight()
        directionalLight.light?.type = .directional
        directionalLight.light?.intensity = 950
        directionalLight.light?.color = UIColor.white
        directionalLight.position = SCNVector3(-2.5, 4.5, 5)
        directionalLight.eulerAngles = SCNVector3(-Float.pi / 5, -Float.pi / 6, 0)
        previewScene.rootNode.addChildNode(directionalLight)
    }

    /// Centered hammer used only in the Customize preview (avoids in-game pivot offsets).
    /// Geometry is balanced around the origin so head + handle stay fully framed while spinning.
    func makePreviewHammerNode() -> SCNNode {
        let headColor = CustomizeColorCatalog.swatch(at: selectedHeadColorIndex)?.color
            ?? CustomizeColorCatalog.baseSwatches[0].color
        let handleColor = CustomizeColorCatalog.swatch(at: selectedHandleColorIndex)?.color
            ?? CustomizeColorCatalog.baseSwatches[1].color

        let handleHeight: Float = 1.85
        let headHeight: Float = 0.28
        let headGeo = SCNBox(width: 0.85, height: CGFloat(headHeight), length: 0.42, chamferRadius: 0.05)
        headGeo.firstMaterial?.diffuse.contents = headColor
        let headNode = SCNNode(geometry: headGeo)
        headNode.name = "hammerHead"
        // Sit the head on top of the handle; overall assembly centered near y=0.
        headNode.position = SCNVector3(0, handleHeight / 2 + headHeight / 2, 0)

        let handleGeo = SCNCylinder(radius: 0.075, height: CGFloat(handleHeight))
        handleGeo.firstMaterial?.diffuse.contents = handleColor
        let handleNode = SCNNode(geometry: handleGeo)
        handleNode.name = "hammerHandle"
        handleNode.position = SCNVector3(0, 0, 0)

        let assembly = SCNNode()
        assembly.addChildNode(handleNode)
        assembly.addChildNode(headNode)
        // Shift so visual center (mid handle↔head) sits at origin for even top/bottom padding.
        let topY = handleHeight / 2 + headHeight
        let bottomY = -handleHeight / 2
        let visualCenterY = (topY + bottomY) / 2
        assembly.position = SCNVector3(0, -visualCenterY, 0)

        let root = SCNNode()
        root.name = "previewHammer"
        root.addChildNode(assembly)
        // Gentle yaw-only start pose — no pitch/roll that would clip while spinning.
        root.eulerAngles = SCNVector3(0, Float.pi / 8, 0)
        root.position = SCNVector3(0, 0, 0)
        // Uniform scale: readable size with clear top/bottom padding while spinning.
        root.scale = SCNVector3(0.88, 0.88, 0.88)
        return root
    }

    // MARK: - Game Object Creation (Original + Naming)

    func createHammer() {
        // Geometry matches the historical right-handed layout; side offsets come from HammerSideLayout.
        let hammerHeadGeo = SCNBox(width: 1.0, height: 0.3, length: 0.5, chamferRadius: 0.05)
        // Initial color set here, will be overridden by applyHammerColors
        let headSwatch = CustomizeColorCatalog.swatch(at: selectedHeadColorIndex) ?? CustomizeColorCatalog.baseSwatches[0]
        hammerHeadGeo.firstMaterial?.diffuse.contents = headSwatch.color
        let hammerHeadNode = SCNNode(geometry: hammerHeadGeo)
        hammerHeadNode.position = SCNVector3(x: 0, y: 1.5, z: 0) // Original relative position
        hammerHeadNode.name = "hammerHead" // *** Assign Name ***

        let hammerHandleGeo = SCNCylinder(radius: 0.08, height: 3.0)
        // Initial color set here, will be overridden by applyHammerColors
        let handleSwatch = CustomizeColorCatalog.swatch(at: selectedHandleColorIndex) ?? CustomizeColorCatalog.baseSwatches[1]
        hammerHandleGeo.firstMaterial?.diffuse.contents = handleSwatch.color
        let hammerHandleNode = SCNNode(geometry: hammerHandleGeo)
        hammerHandleNode.position = SCNVector3(x: 0, y: 0, z: 0) // Original relative position
        hammerHandleNode.name = "hammerHandle" // *** Assign Name ***

        let pivotNode = SCNNode()
        pivotNode.name = "hammerPivot"

        hammerNode = SCNNode()
        hammerNode.name = "hammer"

        pivotNode.addChildNode(hammerHandleNode)
        pivotNode.addChildNode(hammerHeadNode)
        hammerNode.addChildNode(pivotNode)

        scnScene.rootNode.addChildNode(hammerNode)
        applyHammerSide(PlayerFeedbackPreferences.hammerSide)
    }

    /// Repositions the hammer for Right- or Left-Handed play without rebuilding geometry.
    func applyHammerSide(_ side: HammerSide) {
        guard hammerNode != nil, let pivotNode = hammerNode.childNodes.first else { return }
        activeHammerSide = side
        pivotNode.removeAction(forKey: hammerAnimationKey)
        // Disable implicit actions so the flip is immediate under a covering page sheet.
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        hammerNode.position = HammerSideLayout.rootPosition(side: side)
        pivotNode.position = HammerSideLayout.pivotLocalPosition(side: side)
        pivotNode.eulerAngles = HammerSideLayout.restEuler(side: side)
        SCNTransaction.commit()
    }

    @objc func handleHammerSideDidChange(_ notification: Notification) {
        let side = (notification.object as? HammerSide) ?? PlayerFeedbackPreferences.hammerSide
        applyHammerSide(side)
    }

    func createNail() {
        // Use original nail and board geometry and positioning
        let finish = EarnableCosmeticCatalog.nailFinish(id: gameModel?.state.equippedNailFinishID)
        let nailHeadGeo = SCNCylinder(radius: 0.15, height: 0.1)
        nailHeadGeo.firstMaterial?.diffuse.contents = finish.color

        let nailShaftGeo = SCNCylinder(radius: 0.03, height: 1.2)
        nailShaftGeo.firstMaterial?.diffuse.contents = finish.color.withAlphaComponent(0.92)

        let nailHeadNode = SCNNode(geometry: nailHeadGeo)
        nailHeadNode.name = "nailHead"
        nailHeadNode.position = SCNVector3(x: 0, y: (0.1/2), z: 0) // Original relative position

        let nailShaftNode = SCNNode(geometry: nailShaftGeo)
        nailShaftNode.name = "nailShaft"
        nailShaftNode.position = SCNVector3(x: 0, y: -(1.2/2), z: 0) // Original relative position

        nailNode = SCNNode()
        nailNode.name = "nail"
        nailNode.addChildNode(nailHeadNode)
        nailNode.addChildNode(nailShaftNode)
        nailNode.position = SCNVector3(x: 0, y: NailProgressDepth.fullyRaisedY, z: 0)
        appliedNailFinishID = finish.id

        // Cartoon wood board — chapter species, unless a custom board stain is equipped.
        let species = gameModel?.displayWoodSpecies ?? .maple
        let boardGeo = SCNBox(width: 3.0, height: 1.5, length: 2, chamferRadius: 0.06)
        boardGeo.materials = MapleWoodStyle.boxMaterials(for: species)

        boardNode = SCNNode(geometry: boardGeo)
        boardNode.name = "mapleWoodBoard"
        boardNode.position = SCNVector3(x: 0, y: -1.0, z: 0) // Original board position
        scnScene.rootNode.addChildNode(boardNode)
        appliedWoodSpecies = species

        scnScene.rootNode.addChildNode(nailNode)
        syncWorkshopHelpers()
    }
    


    // MARK: - Button Actions & Game Logic

    @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        // Original long press logic
        switch gesture.state {
        case .began:
            if !isAutoHammering {
                startAutoHammering()
            }
        case .ended, .cancelled:
            stopAutoHammering()
        default:
            break
        }
    }

    func startAutoHammering() {
        // Original auto-hammer start
        guard !isAutoHammering else { return }
        isAutoHammering = true
        hammerButton.backgroundColor = UIColor.systemRed

        hammerAction(fromHold: true)
        autoHammerTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.hammerAction(fromHold: true)
        }
    }

    func stopAutoHammering() {
        autoHammerTimer?.invalidate()
        autoHammerTimer = nil
        isAutoHammering = false
        hammerButton.backgroundColor = ConstructionTheme.safetyOrange
    }

    // MARK: - Menu Actions (Original logic, Updated Customize action)

    @objc func toggleMenu() {
        // Use original animation logic, ensure overlay is handled
        isMenuOpen.toggle()

        if isMenuOpen {
            hammerButton.isUserInteractionEnabled = false
            menuButton.isUserInteractionEnabled = false // Disable menu button while open

            overlayView.isHidden = false
            menuView.isHidden = false
            menuView.transform = CGAffineTransform(scaleX: 0.9, y: 0.9).translatedBy(x: 0, y: -20)
            menuView.alpha = 0

            UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5, options: [], animations: {
                self.overlayView.alpha = 1
                self.menuView.transform = .identity
                self.menuView.alpha = 1
                self.menuButton.transform = CGAffineTransform(rotationAngle: .pi / 2) // 90° when open
            })
        } else {
            UIView.animate(withDuration: 0.25, animations: {
                self.overlayView.alpha = 0
                self.menuView.transform = CGAffineTransform(scaleX: 0.9, y: 0.9).translatedBy(x: 0, y: -20)
                self.menuView.alpha = 0
                self.menuButton.transform = .identity
            }) { _ in
                self.overlayView.isHidden = true
                self.menuView.isHidden = true

                // Re-enable interaction only if customization isn't showing
                if self.customizationContainerView == nil || self.customizationContainerView.isHidden {
                     self.hammerButton.isUserInteractionEnabled = true
                     self.menuButton.isUserInteractionEnabled = true
                }
            }
        }

        // If customization screen is open when toggling menu, hide it
         if customizationContainerView != nil && !customizationContainerView.isHidden {
             hideCustomizationScreen(animated: false) // Hide immediately
         }
    }
    
    // --- NEW: Helper to present Shop ---
    private func presentShop(manager: StoreManager) {
        let shopVC = ShopViewController()
        shopVC.storeManager = manager // Pass the instance

        // Embed in a Navigation Controller for the title bar and close button
        let navController = UINavigationController(rootViewController: shopVC)
        ConstructionTheme.applyReadableNavigationBar(to: navController)
        navController.modalPresentationStyle = .pageSheet // Or .formSheet etc.
        self.present(navController, animated: true, completion: nil)
    }
    
    // --- NEW: Helper for simple alerts ---
    private func showSimpleAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        // Ensure presentation happens on the main thread
        DispatchQueue.main.async {
            self.present(alert, animated: true)
        }
    }

    // --- NEW: Overlay Tap Handler ---
    @objc func overlayTapped() {
         if isMenuOpen {
             toggleMenu() // Close menu if tapped outside
         } else if customizationContainerView != nil && !customizationContainerView.isHidden {
             // Decide: close without saving? Or maybe prompt? For now, just close.
             hideCustomizationScreen(animated: true)
         }
     }


    // MARK: - Customization Screen Presentation/Dismissal (NEW)

    func presentCustomizationScreen() {
        guard self.hammerNode != nil else {
            print("Error: Main hammer node not found.")
            return
        }

        // Disable background interaction
        hammerButton.isUserInteractionEnabled = false
        menuButton.isUserInteractionEnabled = false

        // Show overlay
        overlayView.isHidden = false // Make sure overlay view is part of the hierarchy

        // --- Setup Preview Hammer (dedicated centered prop — not the offset in-game clone) ---
        previewHammerNode?.removeFromParentNode()
        let previewRoot = makePreviewHammerNode()
        previewHammerNode = previewRoot
        previewHammerHeadNode = previewRoot.childNode(withName: "hammerHead", recursively: true)
        previewHammerHandleNode = previewRoot.childNode(withName: "hammerHandle", recursively: true)
        previewScene.rootNode.addChildNode(previewRoot)
        let rotateAction = SCNAction.repeatForever(SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 16))
        previewRoot.runAction(rotateAction, forKey: "previewRotation")

        // Sync preview selection to currently equipped paints, then refresh chrome.
        selectedHeadColorIndex = equippedHeadColorIndex
        selectedHandleColorIndex = equippedHandleColorIndex
        lastEditedCustomizePart = .head
        applyPreviewColors()
        refreshCustomizePreviewChrome()

        headColorCollectionView.reloadData()
        handleColorCollectionView.reloadData()
        scrollToSelected(collectionView: headColorCollectionView, index: selectedHeadColorIndex)
        scrollToSelected(collectionView: handleColorCollectionView, index: selectedHandleColorIndex)

        customizationContainerView.isHidden = false
        customizationContainerView.alpha = 0
        customizationContainerView.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)

        UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5, options: [], animations: {
            self.overlayView.alpha = 1
            self.customizationContainerView.alpha = 1
            self.customizationContainerView.transform = .identity
        })
    }

    // --- NEW: Hide Customization Screen Function ---
    // Add wrapper for button action to allow default parameter
     @objc func hideCustomizationScreenWrapper() {
         hideCustomizationScreen(animated: true)
     }

    func hideCustomizationScreen(animated: Bool = true) {
        // Stop any preview animations if running
        previewHammerNode?.removeAction(forKey: "previewRotation") // Use the correct key if you added rotation

        let duration = animated ? 0.3 : 0.0

        UIView.animate(withDuration: duration, animations: {
            self.overlayView.alpha = 0 // Fade out overlay
            self.customizationContainerView.alpha = 0
            self.customizationContainerView.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        }) { _ in
            self.customizationContainerView.isHidden = true
            self.overlayView.isHidden = true // Hide overlay completely

            // Clean up preview node from scene
            self.previewHammerNode?.removeFromParentNode()
            self.previewHammerNode = nil // Release the node
            self.previewHammerHeadNode = nil
            self.previewHammerHandleNode = nil

            // Re-enable background interaction only if menu isn't also open
            if self.isMenuOpen == false {
                self.hammerButton.isUserInteractionEnabled = true
                self.menuButton.isUserInteractionEnabled = true
            }
        }
    }


    // MARK: - Customization Logic

    @objc func saveCustomizationAndClose() {
        let purchased = storeManager?.purchasedProductIDs ?? []
        guard let head = CustomizeColorCatalog.swatch(at: selectedHeadColorIndex),
              let handle = CustomizeColorCatalog.swatch(at: selectedHandleColorIndex) else {
            hideCustomizationScreen(animated: true)
            return
        }

        let headOwned = CustomizeColorCatalog.canEquip(head, purchasedProductIDs: purchased)
        let handleOwned = CustomizeColorCatalog.canEquip(handle, purchasedProductIDs: purchased)

        if !headOwned || !handleOwned {
            showSimpleAlert(
                title: "Color Locked",
                message: "That paint is available in the Shop. Pick an owned color, or open Shop from the menu to unlock it."
            )
            return
        }

        equippedHeadColorIndex = selectedHeadColorIndex
        equippedHandleColorIndex = selectedHandleColorIndex
        applyHammerColors(headColorIndex: equippedHeadColorIndex, handleColorIndex: equippedHandleColorIndex)
        persistCustomizationSelection()
        hideCustomizationScreen(animated: true)
    }

    func persistCustomizationSelection() {
        UserDefaults.standard.set(equippedHeadColorIndex, forKey: headColorIndexKey)
        UserDefaults.standard.set(equippedHandleColorIndex, forKey: handleColorIndexKey)
        if let head = CustomizeColorCatalog.swatch(at: equippedHeadColorIndex) {
            UserDefaults.standard.set(head.id, forKey: headColorIDKey)
        }
        if let handle = CustomizeColorCatalog.swatch(at: equippedHandleColorIndex) {
            UserDefaults.standard.set(handle.id, forKey: handleColorIDKey)
        }
    }

    func loadCustomization() {
        customizePalette = CustomizeColorCatalog.allSwatches
        let purchased = storeManager?.purchasedProductIDs ?? []
        let count = customizePalette.count

        equippedHeadColorIndex = resolveSavedColorIndex(
            idKey: headColorIDKey,
            indexKey: headColorIndexKey,
            fallback: 0,
            purchasedProductIDs: purchased
        )
        equippedHandleColorIndex = resolveSavedColorIndex(
            idKey: handleColorIDKey,
            indexKey: handleColorIndexKey,
            fallback: min(1, max(count - 1, 0)),
            purchasedProductIDs: purchased
        )

        selectedHeadColorIndex = equippedHeadColorIndex
        selectedHandleColorIndex = equippedHandleColorIndex
    }

    /// Prefer stable swatch IDs; fall back to legacy indices (clamped to free paints if locked).
    private func resolveSavedColorIndex(
        idKey: String,
        indexKey: String,
        fallback: Int,
        purchasedProductIDs: Set<String>
    ) -> Int {
        let palette = customizePalette
        if let savedID = UserDefaults.standard.string(forKey: idKey),
           let idx = palette.firstIndex(where: { $0.id == savedID }),
           CustomizeColorCatalog.canEquip(palette[idx], purchasedProductIDs: purchasedProductIDs) {
            return idx
        }

        let legacy = UserDefaults.standard.object(forKey: indexKey) as? Int
        let candidate = CustomizeColorCatalog.clampedIndex(legacy, count: palette.count, fallback: fallback)
        if let swatch = CustomizeColorCatalog.swatch(at: candidate, in: palette),
           CustomizeColorCatalog.canEquip(swatch, purchasedProductIDs: purchasedProductIDs) {
            return candidate
        }

        // Locked or out-of-range → first owned swatch near fallback.
        if let ownedIdx = palette.indices.first(where: {
            CustomizeColorCatalog.canEquip(palette[$0], purchasedProductIDs: purchasedProductIDs)
        }) {
            return ownedIdx
        }
        return CustomizeColorCatalog.clampedIndex(nil, count: palette.count, fallback: fallback)
    }

    func applyHammerColors(headColorIndex: Int, handleColorIndex: Int) {
        guard let head = CustomizeColorCatalog.swatch(at: headColorIndex),
              let handle = CustomizeColorCatalog.swatch(at: handleColorIndex) else {
            applyFallbackColors()
            return
        }

        guard let mainHammer = hammerNode,
              let gameHammerHead = mainHammer.childNode(withName: "hammerHead", recursively: true),
              let gameHammerHandle = mainHammer.childNode(withName: "hammerHandle", recursively: true) else {
            print("Error: Could not find main hammer parts by name during apply.")
            return
        }

        let newHeadMaterial = SCNMaterial()
        newHeadMaterial.diffuse.contents = head.color
        let newHandleMaterial = SCNMaterial()
        newHandleMaterial.diffuse.contents = handle.color

        SCNTransaction.begin()
        gameHammerHead.geometry?.materials = [newHeadMaterial]
        gameHammerHandle.geometry?.materials = [newHandleMaterial]
        SCNTransaction.commit()
        _ = scnView.snapshot()
    }

    // --- NEW: Fallback color application ---
    func applyFallbackColors() {
        print("Applying fallback colors.")
         guard let mainHammer = hammerNode,
               let gameHammerHead = mainHammer.childNode(withName: "hammerHead", recursively: true),
               let gameHammerHandle = mainHammer.childNode(withName: "hammerHandle", recursively: true) else {
             return
         }
         let headColor = baseColorOptions.first ?? .darkGray
         let handleColor = baseColorOptions.count > 1 ? baseColorOptions[1] : .brown

         let newHeadMaterial = SCNMaterial()
         newHeadMaterial.diffuse.contents = headColor
         let newHandleMaterial = SCNMaterial()
         newHandleMaterial.diffuse.contents = handleColor

         SCNTransaction.begin()
         gameHammerHead.geometry?.materials = [newHeadMaterial]
         gameHammerHandle.geometry?.materials = [newHandleMaterial]
         SCNTransaction.commit()
         _ = scnView.snapshot()
    }
    
    // --- Update Available Colors based on Purchases ---
    func updateAvailableColors() {
        customizePalette = CustomizeColorCatalog.allSwatches
        let purchased = storeManager?.purchasedProductIDs ?? []
        availableColorOptions = CustomizeColorCatalog.equippableColors(purchasedProductIDs: purchased)

        loadCustomization()

        if customizationContainerView != nil && !customizationContainerView.isHidden {
            headColorCollectionView.reloadData()
            handleColorCollectionView.reloadData()
            applyPreviewColors()
            refreshCustomizePreviewChrome()
        } else {
            applyHammerColors(headColorIndex: equippedHeadColorIndex, handleColorIndex: equippedHandleColorIndex)
        }
    }
    
    @objc func handlePurchasesUpdated(_ notification: Notification) {
        print("GameVC: Received purchase update notification.")
        syncProEntitlement()
        updateAvailableColors()
        refreshHUD()
        persistGame()
    }

    @objc func handleConsumableCredited(_ notification: Notification) {
        let bucks = notification.userInfo?[StoreUserInfoKey.builderBucks] as? Int ?? 0
        let txID = notification.userInfo?[StoreUserInfoKey.transactionID] as? String
        if bucks > 0 {
            _ = gameModel.creditBuilderBucks(bucks, transactionID: txID)
            refreshHUD()
            persistGame()
        }
    }
    
    func applyPreviewColors() {
        guard let head = CustomizeColorCatalog.swatch(at: selectedHeadColorIndex),
              let handle = CustomizeColorCatalog.swatch(at: selectedHandleColorIndex) else {
            return
        }

        let headMaterial = SCNMaterial()
        headMaterial.diffuse.contents = head.color
        let handleMaterial = SCNMaterial()
        handleMaterial.diffuse.contents = handle.color

        SCNTransaction.begin()
        previewHammerHeadNode?.geometry?.materials = [headMaterial]
        previewHammerHandleNode?.geometry?.materials = [handleMaterial]
        SCNTransaction.commit()
        refreshCustomizePreviewChrome()
    }

    func refreshCustomizePreviewChrome() {
        guard previewColorNameLabel != nil, previewStatusBadge != nil else { return }
        let purchased = storeManager?.purchasedProductIDs ?? []
        let head = CustomizeColorCatalog.swatch(at: selectedHeadColorIndex)
        let handle = CustomizeColorCatalog.swatch(at: selectedHandleColorIndex)
        let headName = head?.name ?? "—"
        let handleName = handle?.name ?? "—"

        previewColorNameLabel.text = "  " + CustomizeColorCatalog.previewCombinedLabel(
            headName: headName,
            handleName: handleName
        ) + "  "

        let focus = (lastEditedCustomizePart == .head) ? head : handle
        let focusIndex = (lastEditedCustomizePart == .head) ? selectedHeadColorIndex : selectedHandleColorIndex
        let equippedIndex = (lastEditedCustomizePart == .head) ? equippedHeadColorIndex : equippedHandleColorIndex
        let availability: CustomizeColorAvailability
        if let focus {
            availability = CustomizeColorCatalog.availability(
                for: focus,
                purchasedProductIDs: purchased,
                isEquipped: focusIndex == equippedIndex
            )
        } else {
            availability = .owned
        }

        let partTitle = lastEditedCustomizePart == .head ? "Head" : "Handle"
        let colorTitle = focus?.name ?? "Color"
        previewStatusBadge.text = "  \(partTitle) · \(colorTitle) · \(CustomizeColorCatalog.statusTitle(for: availability))  "
        previewStatusBadge.backgroundColor = CustomizeColorCatalog.statusBadgeBackground(for: availability)
        previewStatusBadge.textColor = CustomizeColorCatalog.statusBadgeForeground(for: availability)

        let canSave = (head.map { CustomizeColorCatalog.canEquip($0, purchasedProductIDs: purchased) } ?? false)
            && (handle.map { CustomizeColorCatalog.canEquip($0, purchasedProductIDs: purchased) } ?? false)
        customizeSaveButton?.isEnabled = canSave
        customizeSaveButton?.alpha = canSave ? 1 : 0.55
        customizeSaveButton?.setTitle(canSave ? "Save & Close" : "Unlock in Shop to Save", for: .normal)
        customizeSaveButton?.backgroundColor = canSave ? ConstructionTheme.ownedBadgeFill : ConstructionTheme.shopBuyFill
    }

    // MARK: - UICollectionViewDataSource

    func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        customizePalette.count
    }

    func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        guard let cell = collectionView.dequeueReusableCell(withReuseIdentifier: ColorCell.identifier, for: indexPath) as? ColorCell else {
            fatalError("Unable to dequeue ColorCell")
        }
        guard indexPath.item < customizePalette.count else {
            cell.configure(color: .lightGray, isSelected: false, isLocked: false)
            return cell
        }

        let swatch = customizePalette[indexPath.item]
        let purchased = storeManager?.purchasedProductIDs ?? []
        let locked = !CustomizeColorCatalog.isOwned(swatch, purchasedProductIDs: purchased)
        let isSelected: Bool
        if collectionView == headColorCollectionView {
            isSelected = (indexPath.item == selectedHeadColorIndex)
        } else if collectionView == handleColorCollectionView {
            isSelected = (indexPath.item == selectedHandleColorIndex)
        } else {
            isSelected = false
        }

        cell.configure(
            color: swatch.color,
            isSelected: isSelected,
            isLocked: locked,
            accessibilityName: swatch.name
        )
        cell.isAccessibilityElement = true
        return cell
    }

    // MARK: - UICollectionViewDelegate
    func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard indexPath.item < customizePalette.count else { return }
        let swatch = customizePalette[indexPath.item]
        let purchased = storeManager?.purchasedProductIDs ?? []
        let locked = !CustomizeColorCatalog.isOwned(swatch, purchasedProductIDs: purchased)
        var previousIndexPath: IndexPath?

        if collectionView == headColorCollectionView {
            previousIndexPath = IndexPath(item: selectedHeadColorIndex, section: 0)
            selectedHeadColorIndex = indexPath.item
            lastEditedCustomizePart = .head
            applyPreviewColors()
        } else if collectionView == handleColorCollectionView {
            previousIndexPath = IndexPath(item: selectedHandleColorIndex, section: 0)
            selectedHandleColorIndex = indexPath.item
            lastEditedCustomizePart = .handle
            applyPreviewColors()
        }

        if let currentCell = collectionView.cellForItem(at: indexPath) as? ColorCell {
            currentCell.configure(color: swatch.color, isSelected: true, isLocked: locked)
        }
        if let prevPath = previousIndexPath, prevPath != indexPath,
           prevPath.item < customizePalette.count,
           let previousCell = collectionView.cellForItem(at: prevPath) as? ColorCell {
            let previous = customizePalette[prevPath.item]
            let prevLocked = !CustomizeColorCatalog.isOwned(previous, purchasedProductIDs: purchased)
            previousCell.configure(color: previous.color, isSelected: false, isLocked: prevLocked)
        }

        scrollToSelected(collectionView: collectionView, index: indexPath.item)
    }

    // --- NEW: Helper to scroll collection view ---
    func scrollToSelected(collectionView: UICollectionView, index: Int) {
        guard index >= 0 && index < collectionView.numberOfItems(inSection: 0) else { return }
        let indexPath = IndexPath(item: index, section: 0)
        // Use .centeredHorizontally for best visibility in a row
        collectionView.scrollToItem(at: indexPath, at: .centeredHorizontally, animated: true)
    }


    // MARK: - Animation (Phase 1 — restartable swing, progressive nail sink)

    func animateHammerSwing(jobsCompleted: Int = 0) {
        guard let pivotNode = hammerNode.childNodes.first else { return }

        // Restart / blend: always remove and re-run so rapid taps never stall the swing.
        pivotNode.removeAction(forKey: hammerAnimationKey)

        let swingDuration = 0.05
        let returnDuration = 0.06
        let side = activeHammerSide
        let swingZ = CGFloat(HammerSideLayout.swingEulerZ(side: side))
        let restZ = CGFloat(HammerSideLayout.restEulerZ(side: side))

        let swingDown = SCNAction.rotateTo(x: 0, y: 0, z: swingZ, duration: swingDuration)
        swingDown.timingMode = .easeIn

        let returnUp = SCNAction.rotateTo(x: 0, y: 0, z: restZ, duration: returnDuration)
        returnUp.timingMode = .easeOut

        pivotNode.runAction(SCNAction.sequence([swingDown, returnUp]), forKey: hammerAnimationKey)

        if jobsCompleted > 0 {
            HammerFeedbackPlayer.shared.playNailSeated()
        }
    }

    func updateNailDepth(animated: Bool, presentFreshNail: Bool) {
        guard nailNode != nil, gameModel != nil else { return }

        nailNode.removeAction(forKey: nailAnimationKey)

        let target = nailPosition(progress: NailProgressDepth.progress(
            currentJobProgress: gameModel.state.currentJobProgress,
            nailsRequired: gameModel.currentJob?.nailsRequired,
            isAllJobsComplete: gameModel.isAllJobsComplete,
            totalNailsHammered: gameModel.state.totalNailsHammered,
            cycleNails: postCampaignCycleNails
        ))

        guard animated, !UIAccessibility.isReduceMotionEnabled else {
            nailNode.position = target
            return
        }

        let settle = SCNAction.move(to: target, duration: 0.08)
        settle.timingMode = .easeIn
        guard presentFreshNail else {
            nailNode.runAction(settle, forKey: nailAnimationKey)
            return
        }

        // Drive the finished nail home before the next one pops up.
        let seat = SCNAction.move(to: nailPosition(progress: 1), duration: 0.06)
        seat.timingMode = .easeIn
        let pop = SCNAction.move(to: nailPosition(progress: 0), duration: 0.12)
        pop.timingMode = .easeOut
        nailNode.runAction(.sequence([seat, .wait(duration: 0.12), pop, settle]), forKey: nailAnimationKey)
    }

    private func nailPosition(progress: Float) -> SCNVector3 {
        SCNVector3(0, NailProgressDepth.worldY(progress: progress), 0)
    }

    private var postCampaignCycleNails: Int {
        NailProgressDepth.cycleNails(
            nailsPerHit: gameModel.nailsPerHit,
            nailsPerSecond: gameModel.nailsPerSecond
        )
    }

    private func finishedNail(jobsJustCompleted: Int, nailsBefore: Int) -> Bool {
        NailProgressDepth.shouldPresentFreshNail(
            jobsJustCompleted: jobsJustCompleted,
            isAllJobsComplete: gameModel.isAllJobsComplete,
            previousTotal: nailsBefore,
            totalNailsHammered: gameModel.state.totalNailsHammered,
            cycleNails: postCampaignCycleNails
        )
    }


    // MARK: - Device Orientation & Status Bar (Original)

    override var prefersStatusBarHidden: Bool {
        return true
    }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .portrait
    }

    // MARK: - Idle game helpers

    func loadOrCreateGame() {
        if let saved = GamePersistence.load() {
            gameModel = GameModel(state: saved)
        } else {
            gameModel = GameModel(state: .fresh())
        }
        gameModel.onStateChange = { [weak self] in
            DispatchQueue.main.async {
                self?.refreshHUD()
            }
        }
        syncProEntitlement()
    }

    func persistGame() {
        let grants = gameModel.grantPendingCosmeticsAndAchievements()
        gameModel.markSaved()
        GamePersistence.save(gameModel.state)
        gameCenter.reportAchievements(for: gameModel.state)
        if !grants.achievements.isEmpty {
            presentAchievementToasts(grants.achievements)
        }
    }

    func presentAchievementToasts(_ achievements: [AchievementID]) {
        guard let first = achievements.first else { return }
        presentSubtleToast(title: "Craftsmanship Mark", body: first.title)
    }

    func presentSubtleToast(title: String, body: String) {
        achievementToastView?.removeFromSuperview()
        let toast = UIView()
        toast.backgroundColor = ConstructionTheme.cardFill
        toast.layer.cornerRadius = 12
        toast.layer.borderWidth = 1.5
        toast.layer.borderColor = Phase3Chrome.brassDark.cgColor
        toast.translatesAutoresizingMaskIntoConstraints = false
        toast.isUserInteractionEnabled = false
        toast.accessibilityIdentifier = "achievementToast"

        let titleLabel = UILabel()
        titleLabel.text = title
        titleLabel.font = ConstructionTheme.yardMetaFont()
        titleLabel.textColor = Phase3Chrome.brassInk
        titleLabel.textAlignment = .center
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        let bodyLabel = UILabel()
        bodyLabel.text = body
        bodyLabel.font = ConstructionTheme.yardTitleFont()
        bodyLabel.textColor = ConstructionTheme.ink
        bodyLabel.textAlignment = .center
        bodyLabel.translatesAutoresizingMaskIntoConstraints = false

        toast.addSubview(titleLabel)
        toast.addSubview(bodyLabel)
        view.addSubview(toast)
        NSLayoutConstraint.activate([
            toast.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            toast.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            toast.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            toast.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),

            titleLabel.topAnchor.constraint(equalTo: toast.topAnchor, constant: 10),
            titleLabel.leadingAnchor.constraint(equalTo: toast.leadingAnchor, constant: 16),
            titleLabel.trailingAnchor.constraint(equalTo: toast.trailingAnchor, constant: -16),

            bodyLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            bodyLabel.leadingAnchor.constraint(equalTo: toast.leadingAnchor, constant: 16),
            bodyLabel.trailingAnchor.constraint(equalTo: toast.trailingAnchor, constant: -16),
            bodyLabel.bottomAnchor.constraint(equalTo: toast.bottomAnchor, constant: -10)
        ])
        achievementToastView = toast
        toast.alpha = 0
        let reduce = UIAccessibility.isReduceMotionEnabled
        UIView.animate(withDuration: reduce ? 0.01 : 0.25) { toast.alpha = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self, weak toast] in
            UIView.animate(withDuration: reduce ? 0.01 : 0.2, animations: {
                toast?.alpha = 0
            }, completion: { _ in
                toast?.removeFromSuperview()
                if self?.achievementToastView === toast {
                    self?.achievementToastView = nil
                }
            })
        }
    }

    func syncProEntitlement() {
        guard storeManager != nil, gameModel != nil else { return }
        gameModel.setProHammer(storeManager.hasProHammer)
    }

    func refreshHUD() {
        guard bucksLabel != nil else { return }
        let state = gameModel.state
        bucksLabel.text = "Builder Bucks: \(ConstructionTheme.formatBucks(state.builderBucks))"
        let nails = ConstructionTheme.formatBucks(state.totalNailsHammered)
        // Shorter label once Blueprints exist, so the line never runs under the menu button.
        nailsLabel.text = state.totalBlueprintsEarned > 0
            ? "Nails: \(nails) · BP \(state.blueprints)/\(state.totalBlueprintsEarned)"
            : "Nails Hammered: \(nails)"
        let wood = gameModel.currentWoodSpecies.displayName
        // Foreman Rush uses its own amber pill — keep the rate line clean.
        rateLabel.text = "\(ConstructionTheme.formatNailsPerSecond(gameModel.nailsPerSecond))/s · \(gameModel.nailsPerHit) per hit · \(GameCatalog.handle(at: state.handleTier).name) · \(wood)"

        if let job = gameModel.currentJob {
            let title = gameModel.isOnWorkOrder ? job.name : "Job: \(job.name)"
            jobLabel.text = "\(title)  (\(state.currentJobProgress)/\(job.nailsRequired))"
            let progress = Float(state.currentJobProgress) / Float(max(job.nailsRequired, 1))
            jobProgressView.setProgress(progress, animated: true)
            jobProgressView.isHidden = false
        } else {
            jobLabel.text = "All contractor jobs complete! Keep hammering for the leaderboard."
            jobProgressView.setProgress(1, animated: true)
        }

        refreshNextGoalCue()
        refreshForemanRushHUD()
        refreshGoldenNailHUD()
        syncBoardWoodSpeciesIfNeeded()
        syncWorkshopHelpers()
    }

    func refreshNextGoalCue() {
        guard nextGoalButton != nil else { return }
        let cue = NextGoalAdvisor.cue(for: gameModel)
        let title: String
        switch cue.kind {
        case .handle(let name, _), .helper(let name, _), .synergy(let name, _), .blueprintPerk(let name, _):
            if cue.detail.contains("Open Yard") || cue.detail.contains("Ready") {
                title = "Ready: \(name)"
            } else if let progress = cue.progress {
                // Round down so an unaffordable goal never reads 100%.
                title = "Next: \(name) · \(Int(progress * 100))%"
            } else {
                title = "Next: \(name)"
            }
        case .milestone:
            title = "Next: \(cue.title) · \(Int((cue.progress ?? 0) * 100))%"
        case .renovation:
            title = "Ready: Blueprint Renovation"
        case .none:
            title = cue.title
        }
        nextGoalButton.configuration?.title = title
        nextGoalButton.accessibilityLabel = "Next goal: \(cue.title). \(cue.detail). Opens Yard."
    }

    func refreshForemanRushHUD(now: Date = Date()) {
        guard foremanRushLabel != nil else { return }
        let remaining = gameModel.activeEvents.foremanRushRemaining(at: now)
        if remaining > 0 {
            foremanRushLabel.isHidden = false
            let mult = Int(gameModel.activeEvents.foremanRushMultiplier(at: now).rounded())
            // Padded spaces so the pill reads as a ribbon, not bare text.
            foremanRushLabel.text = "  \(mult)× RUSH · \(Int(ceil(remaining)))s  "
        } else {
            foremanRushLabel.isHidden = true
            foremanRushLabel.text = nil
        }
    }

    func refreshGoldenNailHUD() {
        guard goldenNailButton != nil else { return }
        let hasNail = gameModel.activeEvents.activeNail != nil
        goldenNailButton.isHidden = !hasNail
        if hasNail {
            startGoldenNailShimmerIfNeeded()
        } else {
            stopGoldenNailShimmer()
        }
    }

    func startGoldenNailShimmerIfNeeded() {
        guard !UIAccessibility.isReduceMotionEnabled else {
            goldenNailButton.alpha = 1
            goldenNailButton.transform = .identity
            return
        }
        guard goldenNailButton.layer.animation(forKey: "goldenShimmer") == nil else { return }
        // Gentle brass sheen — warm, not arcade strobe.
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 0.88
        pulse.toValue = 1.0
        pulse.duration = 1.1
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        goldenNailButton.layer.add(pulse, forKey: "goldenShimmer")

        UIView.animate(
            withDuration: 1.2,
            delay: 0,
            options: [.repeat, .autoreverse, .allowUserInteraction, .curveEaseInOut]
        ) {
            self.goldenNailButton.transform = CGAffineTransform(scaleX: 1.04, y: 1.04)
        }
    }

    func stopGoldenNailShimmer() {
        goldenNailButton.layer.removeAnimation(forKey: "goldenShimmer")
        goldenNailButton.layer.removeAllAnimations()
        goldenNailButton.transform = .identity
        goldenNailButton.alpha = 1
    }

    @objc func goldenNailTapped() {
        guard let result = gameModel.claimGoldenNail() else {
            refreshGoldenNailHUD()
            return
        }
        stopGoldenNailShimmer()
        refreshHUD()
        persistGame()
        switch result {
        case .foremanRush(let duration, let multiplier):
            showWorkshopToast(
                title: "Foreman Rush!",
                message: "×\(Int(multiplier)) production for \(Int(duration))s — taps and helpers."
            )
        case .builderBucksBurst(let amount):
            showWorkshopToast(
                title: "Brass Burst!",
                message: "+\(ConstructionTheme.formatBucks(amount)) Builder Bucks from the Golden Nail."
            )
        }
    }

    func showWorkshopToast(title: String, message: String) {
        // Below the Next Goal tag and Rush pill, so the countdown stays readable.
        Phase3Chrome.showToast(title: title, message: message, in: view) {
            $0.topAnchor.constraint(equalTo: foremanRushLabel.bottomAnchor, constant: 6)
        }
    }

    func syncBoardWoodSpeciesIfNeeded() {
        guard boardNode != nil, gameModel != nil else { return }
        let species = gameModel.displayWoodSpecies
        if appliedWoodSpecies != species {
            boardNode.geometry?.materials = MapleWoodStyle.boxMaterials(for: species)
            appliedWoodSpecies = species
        }
        syncNailFinishIfNeeded()
    }

    func syncNailFinishIfNeeded() {
        guard nailNode != nil, gameModel != nil else { return }
        let finish = EarnableCosmeticCatalog.nailFinish(id: gameModel.state.equippedNailFinishID)
        guard appliedNailFinishID != finish.id else { return }
        for child in nailNode.childNodes {
            child.geometry?.firstMaterial?.diffuse.contents = finish.color
        }
        appliedNailFinishID = finish.id
    }

    func syncWorkshopHelpers() {
        guard scnScene != nil, gameModel != nil else { return }
        HelperWorkshopNodes.sync(in: scnScene, helperCounts: gameModel.state.helperCounts)
    }

    func startIdleTimer() {
        idleTimer?.invalidate()
        lastTickDate = Date()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            self?.idleTick()
        }
    }

    func startAutosaveTimer() {
        autosaveTimer?.invalidate()
        autosaveTimer = Timer.scheduledTimer(withTimeInterval: autosaveInterval, repeats: true) { [weak self] _ in
            self?.persistGame()
        }
    }

    func idleTick() {
        let now = Date()
        let delta = now.timeIntervalSince(lastTickDate)
        lastTickDate = now
        // UIKit sends no appearance callback when a page sheet or alert closes, so
        // banners queued behind one are released from this tick instead.
        flushJobCompletionBannersIfNeeded()
        presentReturnSurfacesIfNeeded()

        let wasRushing = gameModel.activeEvents.foremanRush != nil
        gameModel.pruneActiveEvents(now: now)
        // A nail spawned behind the Yard or Menu would expire unseen, so wait for a clear board.
        if !isJobsiteCovered {
            gameModel.updateActiveEvents(now: now)
        }
        // Expiry must clear the HUD even when no helpers are producing nails.
        refreshGoldenNailHUD()
        refreshForemanRushHUD(now: now)
        if wasRushing, gameModel.activeEvents.foremanRush == nil {
            refreshHUD()
        }

        let nailsBefore = gameModel.state.totalNailsHammered
        let result = gameModel.tick(delta: delta)
        if result.nailsAdded > 0 {
            refreshHUD()
            updateNailDepth(
                animated: true,
                presentFreshNail: finishedNail(
                    jobsJustCompleted: result.jobsCompleted.count,
                    nailsBefore: nailsBefore
                )
            )
            if !result.jobsCompleted.isEmpty {
                announceJobCompletions(result.jobsCompleted, bucks: result.builderBucksEarned)
            }
            if isGameCenterEnabled {
                gameCenter.submitScore(gameModel.state.totalNailsHammered)
            }
        }
    }

    @objc func appDidEnterBackground() {
        persistGame()
        if isGameCenterEnabled {
            gameCenter.submitScore(gameModel.state.totalNailsHammered, force: true)
        }
        idleTimer?.invalidate()
        idleTimer = nil
        autosaveTimer?.invalidate()
        autosaveTimer = nil
    }

    @objc func appWillEnterForeground() {
        let offline = gameModel.applyOfflineProgress()
        refreshHUD()
        persistGame()
        startIdleTimer()
        startAutosaveTimer()
        if let offline, offline.nailsEarned > 0 || offline.builderBucksEarned > 0 {
            pendingOfflineSummary = pendingOfflineSummary?.merged(with: offline) ?? offline
        }
        presentReturnSurfacesIfNeeded()
        Task {
            await storeManager.updatePurchasedStatus()
            syncProEntitlement()
        }
    }

    @objc func openSettings() {
        let settings = SettingsViewController()
        settings.storeManager = storeManager
        settings.gameCenter = gameCenter
        settings.onSyncRequested = { [weak self] in
            self?.performiCloudSync(showToast: true)
        }
        let nav = UINavigationController(rootViewController: settings)
        presentJobsiteSheet(nav)
    }

    @objc func openWorkshop() {
        let workshop = WorkshopViewController(gameModel: gameModel)
        let nav = UINavigationController(rootViewController: workshop)
        presentJobsiteSheet(nav)
    }

    @objc func openYard() {
        let yard = YardViewController(gameModel: gameModel)
        yard.delegate = self
        let nav = UINavigationController(rootViewController: yard)
        presentJobsiteSheet(nav)
    }

    func performiCloudSync(showToast: Bool) {
        let outcome = GamePersistence.syncWithiCloud(local: gameModel.state)
        switch outcome {
        case .downloaded(let state), .merged(let state):
            gameModel.replaceState(state)
            refreshHUD()
            syncBoardWoodSpeciesIfNeeded()
            syncNailFinishIfNeeded()
            persistGame()
            if showToast {
                presentSubtleToast(title: "iCloud Sync", body: "Workshop progress merged.")
            }
        case .uploaded:
            if showToast {
                presentSubtleToast(title: "iCloud Sync", body: "Saved to iCloud.")
            }
        case .unchanged:
            if showToast {
                presentSubtleToast(title: "iCloud Sync", body: "Already up to date.")
            }
        case .localOnly:
            if showToast {
                presentSubtleToast(title: "iCloud Sync", body: "Local only — sign in to iCloud.")
            }
        case .unavailable:
            if showToast {
                presentSubtleToast(title: "iCloud Sync", body: "Unavailable on this device.")
            }
        }
    }

    func shareProgress() {
        let head = CustomizeColorCatalog.swatch(at: equippedHeadColorIndex)?.color
            ?? CustomizeColorCatalog.baseSwatches[0].color
        let handle = CustomizeColorCatalog.swatch(at: equippedHandleColorIndex)?.color
            ?? CustomizeColorCatalog.baseSwatches[1].color
        let snapshot = BuildCardRenderer.snapshot(
            state: gameModel.state,
            headColor: head,
            handleColor: handle
        )
        let image = BuildCardRenderer.render(snapshot)
        let caption = "I've driven \(gameModel.state.totalNailsHammered) nails in Hammer! — here's my Workshop Build Card!"
        var fileURL: URL?
        if let data = image.pngData() {
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("HammerNail-BuildCard.png")
            do {
                try data.write(to: url, options: [.atomic])
                fileURL = url
            } catch {
                print("Build Card temp write failed: \(error)")
            }
        }
        // Image-first share item so the sheet previews the Build Card (not caption-only text).
        let shareItem = BuildCardShareItem(image: image, caption: caption, fileURL: fileURL)
        let activity = UIActivityViewController(
            activityItems: [shareItem, caption],
            applicationActivities: nil
        )
        if let pop = activity.popoverPresentationController {
            pop.sourceView = menuButton
            pop.sourceRect = menuButton.bounds
            pop.permittedArrowDirections = [.up, .down]
        }
        present(activity, animated: true)
    }

    /// Page-sheet presentation that covers the jobsite chrome (avoids hamburger peek-through on iPad).
    func presentJobsiteSheet(_ nav: UINavigationController) {
        ConstructionTheme.applyReadableNavigationBar(to: nav)
        nav.modalPresentationStyle = .pageSheet
        if let sheet = nav.sheetPresentationController {
            sheet.detents = [.large()]
            sheet.selectedDetentIdentifier = .large
            sheet.prefersGrabberVisible = true
            sheet.prefersScrollingExpandsWhenScrolledToEdge = true
        }
        nav.presentationController?.delegate = self
        menuButton?.isHidden = true
        present(nav, animated: true)
    }

    func restoreJobsiteChrome() {
        menuButton?.isHidden = false
        // Page sheets can pause SceneKit updates; re-sync after dismiss so Left/Right always matches Settings.
        if hammerNode != nil {
            applyHammerSide(PlayerFeedbackPreferences.hammerSide)
        }
    }

    func announceJobCompletions(_ jobs: [JobDefinition], bucks: Int) {
        guard !jobs.isEmpty else { return }
        jobBannerQueue.enqueue(jobs: jobs, bucks: bucks)
        HammerFeedbackPlayer.shared.playJobComplete()
        persistGame()
        syncBoardWoodSpeciesIfNeeded()
        flushJobCompletionBannersIfNeeded()
    }

    /// Shows queued job-complete toasts when the main screen is visible and free.
    func flushJobCompletionBannersIfNeeded() {
        guard isViewLoaded, view.window != nil, !isJobsiteCovered else { return }
        guard let item = jobBannerQueue.dequeueIfIdle() else { return }
        presentJobCompletionBanner(item)
    }

    /// Menu and Customize are in-view panels, so `presentedViewController` alone misses them.
    private var isJobsiteCovered: Bool {
        presentedViewController != nil || isMenuOpen || !customizationContainerView.isHidden
    }

    private func presentJobCompletionBanner(_ item: JobCompletionBannerItem) {
        jobBannerHideWorkItem?.cancel()
        jobBannerView?.removeFromSuperview()

        let banner = UIView()
        banner.accessibilityIdentifier = "jobCompletionBanner"
        banner.backgroundColor = ConstructionTheme.cardFill
        banner.layer.cornerRadius = 14
        banner.layer.borderWidth = 1.5
        banner.layer.borderColor = ConstructionTheme.safetyOrange.cgColor
        banner.layer.shadowColor = UIColor.black.cgColor
        banner.layer.shadowOpacity = 0.18
        banner.layer.shadowRadius = 8
        banner.layer.shadowOffset = CGSize(width: 0, height: 3)
        banner.translatesAutoresizingMaskIntoConstraints = false
        banner.isUserInteractionEnabled = false

        let title = UILabel()
        title.text = item.title
        title.font = ConstructionTheme.yardHeaderFont()
        title.textColor = ConstructionTheme.ink
        title.textAlignment = .center
        title.adjustsFontForContentSizeCategory = true
        title.translatesAutoresizingMaskIntoConstraints = false

        let body = UILabel()
        body.text = item.body
        body.font = ConstructionTheme.yardBodyFont()
        body.textColor = ConstructionTheme.inkSecondary
        body.textAlignment = .center
        body.numberOfLines = 0
        body.adjustsFontForContentSizeCategory = true
        body.translatesAutoresizingMaskIntoConstraints = false

        banner.addSubview(title)
        banner.addSubview(body)
        // Stay under the dimming overlay so Menu and Customize always open above the banner.
        view.insertSubview(banner, belowSubview: overlayView)

        NSLayoutConstraint.activate([
            banner.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            banner.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            banner.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),

            title.topAnchor.constraint(equalTo: banner.topAnchor, constant: 12),
            title.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 14),
            title.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -14),

            body.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 4),
            body.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 14),
            body.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -14),
            body.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -12)
        ])

        jobBannerView = banner
        banner.alpha = 0
        banner.transform = CGAffineTransform(translationX: 0, y: -12)

        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        UIView.animate(withDuration: reduceMotion ? 0.01 : 0.28, delay: 0, options: [.curveEaseOut]) {
            banner.alpha = 1
            banner.transform = .identity
        }

        let hide = DispatchWorkItem { [weak self] in
            guard let self else { return }
            // A screen opened over the banner, so save it for when the player returns.
            if self.isJobsiteCovered { self.jobBannerQueue.requeueFirst(item) }
            self.dismissJobCompletionBanner()
        }
        jobBannerHideWorkItem = hide
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6, execute: hide)
    }

    private func dismissJobCompletionBanner() {
        guard let banner = jobBannerView else {
            jobBannerQueue.markDisplayFinished()
            flushJobCompletionBannersIfNeeded()
            return
        }
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        UIView.animate(withDuration: reduceMotion ? 0.01 : 0.22, animations: {
            banner.alpha = 0
            banner.transform = CGAffineTransform(translationX: 0, y: -10)
        }, completion: { [weak self] _ in
            banner.removeFromSuperview()
            self?.jobBannerView = nil
            self?.jobBannerQueue.markDisplayFinished()
            self?.flushJobCompletionBannersIfNeeded()
        })
    }

    // MARK: - Hit feedback (sound, floating +N, sawdust, scene taps)

    func playHitFeedback(resolution: HitResolution) {
        HammerFeedbackPlayer.shared.playHit(perfect: resolution.wasPerfectStrike)
    }

    func showFloatingNailGain(amount: Int, perfect: Bool) {
        guard amount > 0, floatingFeedbackContainer != nil else { return }
        let reduceMotion = UIAccessibility.isReduceMotionEnabled

        let label = UILabel()
        label.text = perfect ? "+\(amount)  Sweet Spot!" : "+\(amount)"
        label.font = UIFont.systemFont(ofSize: perfect ? 22 : 20, weight: .heavy)
        label.textColor = perfect
            ? UIColor(red: 0.85, green: 0.62, blue: 0.08, alpha: 1)
            : ConstructionTheme.darkWood
        label.textAlignment = .center
        label.layer.shadowColor = UIColor.black.cgColor
        label.layer.shadowOpacity = 0.25
        label.layer.shadowRadius = 2
        label.layer.shadowOffset = CGSize(width: 0, height: 1)
        label.sizeToFit()
        if perfect {
            label.bounds.size.width += 8
        }

        let anchor = projectedNailScreenPoint()
        label.center = CGPoint(x: anchor.x, y: anchor.y - 24)
        floatingFeedbackContainer.addSubview(label)

        if reduceMotion {
            label.alpha = 1
            UIView.animate(withDuration: 0.55, animations: {
                label.alpha = 0
            }, completion: { _ in
                label.removeFromSuperview()
            })
            return
        }

        label.alpha = 0
        label.transform = CGAffineTransform(scaleX: 0.7, y: 0.7)
        UIView.animate(withDuration: 0.18, delay: 0, usingSpringWithDamping: 0.65, initialSpringVelocity: 0.8, options: []) {
            label.alpha = 1
            label.transform = .identity
        }
        UIView.animate(withDuration: 0.7, delay: 0.05, options: [.curveEaseOut]) {
            label.center = CGPoint(x: label.center.x, y: label.center.y - 56)
            label.alpha = 0
        } completion: { _ in
            label.removeFromSuperview()
        }
    }

    func projectedNailScreenPoint() -> CGPoint {
        guard let scnView, let nailNode else {
            return CGPoint(x: view.bounds.midX, y: view.bounds.midY)
        }
        let world = nailNode.presentation.worldPosition
        let projected = scnView.projectPoint(world)
        if projected.z.isNaN || projected.z < 0 || projected.z > 1 {
            return CGPoint(x: view.bounds.midX, y: view.bounds.midY * 0.55)
        }
        return CGPoint(x: CGFloat(projected.x), y: CGFloat(projected.y))
    }

    func emitSawdustBurst() {
        guard scnScene != nil, nailNode != nil else { return }
        if UIAccessibility.isReduceMotionEnabled { return }

        sawdustParticleNode?.removeFromParentNode()

        let dust = SCNParticleSystem()
        dust.birthRate = 48
        dust.particleLifeSpan = 0.35
        dust.particleLifeSpanVariation = 0.12
        dust.emissionDuration = 0.08
        dust.loops = false
        dust.particleSize = 0.06
        dust.particleSizeVariation = 0.03
        dust.particleColor = UIColor(red: 0.78, green: 0.62, blue: 0.38, alpha: 1)
        dust.particleColorVariation = SCNVector4(0.08, 0.06, 0.04, 0.15)
        dust.spreadingAngle = 55
        dust.emitterShape = SCNSphere(radius: 0.08)
        dust.birthDirection = .random
        dust.particleVelocity = 1.4
        dust.particleVelocityVariation = 0.6
        dust.acceleration = SCNVector3(0, -2.2, 0)
        dust.blendMode = .alpha
        dust.isLightingEnabled = false

        let node = SCNNode()
        node.position = SCNVector3(
            nailNode.presentation.position.x,
            nailNode.presentation.position.y - 0.15,
            nailNode.presentation.position.z
        )
        node.addParticleSystem(dust)
        scnScene.rootNode.addChildNode(node)
        sawdustParticleNode = node

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak node] in
            node?.removeFromParentNode()
        }
    }

    @objc func handleSceneTap(_ gesture: UITapGestureRecognizer) {
        guard gesture.state == .ended else { return }
        guard !isAutoHammering else { return }
        guard customizationContainerView == nil || customizationContainerView.isHidden else { return }
        guard !isMenuOpen else { return }

        let location = gesture.location(in: scnView)
        let hits = scnView.hitTest(location, options: [
            SCNHitTestOption.searchMode: SCNHitTestSearchMode.closest.rawValue,
            SCNHitTestOption.categoryBitMask: ~HelperWorkshopNodes.categoryBitMask
        ])
        guard let first = hits.first else { return }

        var node: SCNNode? = first.node
        var tappedNailOrBoard = false
        while let current = node {
            if current === nailNode || current === boardNode
                || current.name == "nail" || current.name == "mapleWoodBoard"
                || current.name == "nailHead" || current.name == "nailShaft" {
                tappedNailOrBoard = true
                break
            }
            node = current.parent
        }
        guard tappedNailOrBoard else { return }
        hammerAction(fromHold: false)
    }

    /// Shift report first, then the punch card. Runs from the idle tick too, so both wait for
    /// covering screens to close and the punch card also appears when the day rolls over mid-session.
    private func presentReturnSurfacesIfNeeded() {
        guard view.window != nil, !isJobsiteCovered else { return }
        if let summary = pendingOfflineSummary {
            pendingOfflineSummary = nil
            let welcome = WelcomeBackViewController(summary: summary)
            welcome.delegate = self
            present(welcome, animated: true)
            return
        }
        presentDailyBonusIfNeeded()
    }

    private func dailyBonusPayoutText(_ preview: DailyCheckInResult) -> String {
        "+\(ConstructionTheme.formatBucks(preview.builderBucksAwarded)) Builder Bucks · Day \(preview.streakDay)/7"
    }

    /// Non-intrusive Morning Toolbox punch-card — never blocks hammering.
    func presentDailyBonusIfNeeded() {
        guard let preview = gameModel.dailyBonusPreview() else { return }
        if dailyBonusBanner != nil {
            // The payout follows the current job, and the streak can lapse while the card is up.
            if preview.streakDay == dailyBonusBannerStreakDay {
                dailyBonusPayoutLabel?.text = dailyBonusPayoutText(preview)
            } else {
                dismissDailyBonusBanner()
            }
            return
        }

        let banner = UIView()
        banner.accessibilityIdentifier = "dailyJobsiteBonusBanner"
        banner.backgroundColor = Phase3Chrome.clipboard
        banner.layer.cornerRadius = 14
        banner.layer.borderWidth = 1.5
        banner.layer.borderColor = Phase3Chrome.clipboardEdge.cgColor
        banner.translatesAutoresizingMaskIntoConstraints = false

        let header = UILabel()
        header.text = "Morning Toolbox Check-In"
        header.font = ConstructionTheme.yardTitleFont()
        header.textColor = ConstructionTheme.ink
        header.adjustsFontForContentSizeCategory = true
        header.translatesAutoresizingMaskIntoConstraints = false

        let payout = UILabel()
        payout.text = dailyBonusPayoutText(preview)
        payout.font = ConstructionTheme.yardTitleFont()
        payout.textColor = ConstructionTheme.ink
        payout.numberOfLines = 0
        payout.adjustsFontForContentSizeCategory = true
        payout.translatesAutoresizingMaskIntoConstraints = false

        let punch = Phase3Chrome.makePunchStrip(
            dayStates: Phase3Chrome.punchStates(streakDay: preview.streakDay, alreadyClaimedToday: false)
        )

        let claim = UIButton(type: .system)
        var claimConfig = UIButton.Configuration.filled()
        claimConfig.title = "Stamp In"
        claimConfig.baseBackgroundColor = ConstructionTheme.safetyOrange
        claimConfig.baseForegroundColor = .white
        claimConfig.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        claimConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = ConstructionTheme.yardBuyFont()
            return outgoing
        }
        claim.configuration = claimConfig
        claim.translatesAutoresizingMaskIntoConstraints = false
        claim.addTarget(self, action: #selector(claimDailyBonusTapped), for: .touchUpInside)

        banner.addSubview(header)
        banner.addSubview(payout)
        banner.addSubview(punch)
        banner.addSubview(claim)
        view.insertSubview(banner, belowSubview: overlayView)

        // Cap width so iPad doesn't stretch "Stamp In" across the whole board.
        let widthFill = banner.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -28)
        widthFill.priority = .defaultHigh
        let maxWidth = banner.widthAnchor.constraint(lessThanOrEqualToConstant: 420)
        NSLayoutConstraint.activate([
            banner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            banner.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 14),
            banner.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -14),
            widthFill,
            maxWidth,
            banner.bottomAnchor.constraint(equalTo: yardButton.topAnchor, constant: -10),

            header.topAnchor.constraint(equalTo: banner.topAnchor, constant: 8),
            header.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 12),
            header.trailingAnchor.constraint(equalTo: claim.leadingAnchor, constant: -8),

            payout.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 1),
            payout.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            payout.trailingAnchor.constraint(equalTo: header.trailingAnchor),

            punch.topAnchor.constraint(equalTo: payout.bottomAnchor, constant: 6),
            punch.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 12),
            punch.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -12),
            punch.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -8),

            claim.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -10),
            claim.topAnchor.constraint(equalTo: banner.topAnchor, constant: 8),
            claim.widthAnchor.constraint(lessThanOrEqualToConstant: 110),
        ])

        dailyBonusBanner = banner
        dailyBonusPayoutLabel = payout
        dailyBonusBannerStreakDay = preview.streakDay
        goldenNailAboveYard.isActive = false
        goldenNailAboveBanner = goldenNailButton.bottomAnchor.constraint(equalTo: banner.topAnchor, constant: -8)
        goldenNailAboveBanner?.isActive = true
        banner.alpha = 0
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        UIView.animate(withDuration: reduceMotion ? 0.01 : 0.25) {
            banner.alpha = 1
        }
    }

    @objc func claimDailyBonusTapped() {
        guard let result = gameModel.claimDailyBonus() else {
            dismissDailyBonusBanner()
            return
        }
        refreshHUD()
        persistGame()
        dismissDailyBonusBanner()
        let pct = Int((Phase3Catalog.dailyJobShare(streakDay: result.streakDay) * 100).rounded())
        showWorkshopToast(
            title: "Toolbox Stamped",
            message: "Day \(result.streakDay)/7 · +\(ConstructionTheme.formatBucks(result.builderBucksAwarded)) Builder Bucks (\(pct)% of job)."
        )
    }

    func dismissDailyBonusBanner() {
        guard let banner = dailyBonusBanner else { return }
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        UIView.animate(withDuration: reduceMotion ? 0.01 : 0.2, animations: {
            banner.alpha = 0
        }, completion: { [weak self] _ in
            banner.removeFromSuperview()
            self?.dailyBonusBanner = nil
            self?.goldenNailAboveBanner = nil
            self?.goldenNailAboveYard.isActive = true
        })
    }

    deinit {
        stopAutoHammering()
        idleTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
        print("GameViewController deinitialized")
    }

}

extension GameViewController: CosmeticPickerDelegate {
    func cosmeticPickerDidChangeEquipment(_ controller: CosmeticPickerViewController) {
        persistGame()
        syncBoardWoodSpeciesIfNeeded()
        syncNailFinishIfNeeded()
        refreshHUD()
    }
}

extension GameViewController: UIAdaptivePresentationControllerDelegate {
    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        restoreJobsiteChrome()
        flushJobCompletionBannersIfNeeded()
    }
}

extension GameViewController: YardViewControllerDelegate {
    func yardDidChangeGameState() {
        refreshHUD()
        updateNailDepth(animated: true, presentFreshNail: false)
        persistGame()
    }

    func yardDidRequestBlueprintRenovation() {
        refreshHUD()
        updateNailDepth(animated: false, presentFreshNail: true)
        persistGame()
    }
}

extension GameViewController: WelcomeBackViewControllerDelegate {
    func welcomeBackDidDismiss() {
        presentReturnSurfacesIfNeeded()
    }

    func welcomeBackDidRequestOpenYard() {
        openYard()
    }
}

extension GameViewController: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        // Let buttons / menu / customize chrome keep their own touches.
        if touch.view is UIControl { return false }
        if let menuView, touch.view?.isDescendant(of: menuView) == true { return false }
        if let customizationContainerView, !customizationContainerView.isHidden,
           touch.view?.isDescendant(of: customizationContainerView) == true {
            return false
        }
        if let overlayView, !overlayView.isHidden,
           touch.view === overlayView || touch.view?.isDescendant(of: overlayView) == true {
            return false
        }
        return true
    }
}
