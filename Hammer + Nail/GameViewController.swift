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
        colorView.layer.cornerRadius = 21
        colorView.layer.borderWidth = 2
        colorView.layer.borderColor = UIColor.clear.cgColor
        colorView.translatesAutoresizingMaskIntoConstraints = false

        lockBadge.contentMode = .scaleAspectFit
        lockBadge.isHidden = true
        lockBadge.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(lockBadge)

        NSLayoutConstraint.activate([
            colorView.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            colorView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -4),
            colorView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 4),
            colorView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -4),

            lockBadge.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: 1),
            lockBadge.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: 1),
            lockBadge.widthAnchor.constraint(equalToConstant: 22),
            lockBadge.heightAnchor.constraint(equalToConstant: 22)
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
        colorView.layer.borderColor = (isSelected ? DesignPalette.outline : DesignPalette.borderStrong).cgColor
        colorView.layer.borderWidth = isSelected ? 3 : DesignStroke.soft
        colorView.alpha = isLocked && !isSelected ? 0.75 : 1
        lockBadge.image = DesignArt.icon(isLocked ? .lock : .check, size: 22)
        lockBadge.isHidden = !(isLocked || isSelected)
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
                self.openProgressOverview()
            case 4:
                self.openSettings()
            case 5:
                self.shareProgress()
            default:
                break
            }
        }
    }
    
    func setupMenuButton() {
        menuButton = UIButton(type: .system)
        menuButton.setImage(DesignArt.icon(.menu, size: 30), for: .normal)
        DesignChrome.styleCard(menuButton, radius: 22, borderColor: DesignPalette.borderStrong)
        DesignShadow.softPill(on: menuButton.layer)
        DesignMotion.attachPressAnimation(to: menuButton)
        menuButton.accessibilityLabel = "Menu"
        menuButton.addTarget(self, action: #selector(toggleMenu), for: .touchUpInside)
        menuButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(menuButton)

        overlayView = UIView()
        overlayView.backgroundColor = DesignPalette.scrim
        overlayView.isHidden = true
        overlayView.alpha = 0
        overlayView.translatesAutoresizingMaskIntoConstraints = false
        let tapRecognizer = UITapGestureRecognizer(target: self, action: #selector(overlayTapped))
        overlayView.addGestureRecognizer(tapRecognizer)
        view.addSubview(overlayView)

        menuView = UIView()
        DesignChrome.styleCard(menuView, radius: DesignRadius.sheet, borderColor: DesignPalette.borderStrong, shadowed: true)
        DesignChrome.addStitchBorder(to: menuView)
        menuView.accessibilityViewIsModal = true
        menuView.isHidden = true
        menuView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(menuView)

        let menuStackView = UIStackView()
        menuStackView.axis = .vertical
        menuStackView.alignment = .fill
        menuStackView.spacing = 6
        menuStackView.translatesAutoresizingMaskIntoConstraints = false
        menuView.addSubview(menuStackView)

        menuTitleLabel = UILabel()
        menuTitleLabel.text = MenuClarityCopy.panelTitle
        menuTitleLabel.font = DesignTypography.rounded(.title2, weight: .heavy, maximumPointSize: 28)
        menuTitleLabel.textColor = ConstructionTheme.ink
        menuTitleLabel.adjustsFontForContentSizeCategory = true
        menuTitleLabel.accessibilityTraits = .header

        let menuSubtitle = UILabel()
        menuSubtitle.text = MenuClarityCopy.panelSubtitle
        menuSubtitle.font = DesignTypography.hudMeta()
        menuSubtitle.textColor = ConstructionTheme.inkSecondary
        menuSubtitle.adjustsFontForContentSizeCategory = true

        let headingText = UIStackView(arrangedSubviews: [menuTitleLabel, menuSubtitle])
        headingText.axis = .vertical
        let heading = UIStackView(arrangedSubviews: [DesignArt.imageView(.hammer, size: 52), headingText])
        heading.alignment = .center
        heading.spacing = DesignSpacing.sm
        heading.isLayoutMarginsRelativeArrangement = true
        heading.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
        menuStackView.addArrangedSubview(heading)
        menuStackView.setCustomSpacing(DesignSpacing.sm, after: heading)

        let icons: [UIImage] = [
            DesignArt.icon(.star, size: 32),
            DesignArt.tile(.achievement, size: 32, wash: nil),
            DesignArt.icon(.palette, size: 32),
            DesignArt.icon(.info, size: 32),
            DesignArt.icon(.gear, size: 32),
            DesignArt.icon(.card, size: 32)
        ]
        let options = MenuClarityCopy.options
        for (index, option) in options.enumerated() {
            let button = UIButton(type: .system)
            var config = UIButton.Configuration.filled()
            config.title = option.title
            config.image = index < icons.count ? icons[index] : nil
            config.imagePadding = DesignSpacing.sm
            config.baseBackgroundColor = DesignPalette.cream
            config.baseForegroundColor = DesignPalette.walnut
            config.cornerStyle = .fixed
            config.background.cornerRadius = DesignRadius.pill
            config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
            config.titleTextAttributesTransformer = DesignTypography.transformer(
                DesignTypography.rounded(.body, weight: .bold, maximumPointSize: 22)
            )
            button.configuration = config
            button.contentHorizontalAlignment = .leading
            button.tag = index
            button.accessibilityLabel = option.title
            button.accessibilityHint = option.accessibilityHint
            button.addTarget(self, action: #selector(menuOptionSelected(_:)), for: .touchUpInside)
            DesignMotion.attachPressAnimation(to: button)
            menuStackView.addArrangedSubview(button)
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 46).isActive = true
            if index == options.count - 1 {
                menuStackView.setCustomSpacing(DesignSpacing.sm, after: button)
            }
        }

        let closeButton = UIButton(type: .system)
        DesignChrome.styleButton(closeButton, .secondary, title: "Close", font: DesignTypography.rounded(.headline, weight: .bold, maximumPointSize: 22))
        closeButton.addTarget(self, action: #selector(toggleMenu), for: .touchUpInside)
        menuStackView.addArrangedSubview(closeButton)

        let menuWidth = menuView.widthAnchor.constraint(equalToConstant: 330)
        menuWidth.priority = .init(999)
        NSLayoutConstraint.activate([
            overlayView.topAnchor.constraint(equalTo: view.topAnchor),
            overlayView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            overlayView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlayView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            menuButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            menuButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -14),
            menuButton.widthAnchor.constraint(equalToConstant: 44),
            menuButton.heightAnchor.constraint(equalToConstant: 44),
            menuView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            menuView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            menuWidth,
            menuView.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 16),
            menuView.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -16),

            menuStackView.topAnchor.constraint(equalTo: menuView.topAnchor, constant: 18),
            menuStackView.bottomAnchor.constraint(equalTo: menuView.bottomAnchor, constant: -20),
            menuStackView.leadingAnchor.constraint(equalTo: menuView.leadingAnchor, constant: 18),
            menuStackView.trailingAnchor.constraint(equalTo: menuView.trailingAnchor, constant: -18),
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
        // Stage payments land between job finishes — show the cash as soft workshop feedback.
        if resolution.jobsCompleted.isEmpty, resolution.builderBucksEarned > 0 {
            showFloatingBuilderBucksGain(amount: resolution.builderBucksEarned)
        }
        emitSawdustBurst()

        if !resolution.jobsCompleted.isEmpty {
            announceJobCompletions(resolution.jobsCompleted, bucks: NextGoalAdvisor.bannerBucks(resolution.jobsCompleted))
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
    var hudCard: UIView!
    var nailsLabel: UILabel!
    var bucksLabel: UILabel!
    var jobLabel: UILabel!
    var jobProgressView: UIProgressView!
    var rateLabel: UILabel!
    var yardButton: UIButton!
    var nailTabButton: UIButton!
    var nailTabContainer: UIView!
    var nailTabBadge: UILabel!
    private var nailTabLeading: NSLayoutConstraint!
    private var nailTabTrailing: NSLayoutConstraint!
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
    private var didPresentBannerPreview = false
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
        // AudioQueue priming can stall the main thread on simulators, which
        // leaves the launch screen up and blocks App Store screenshot UITests.
        if !DemoScreenshotSeed.isEnabled {
            HammerFeedbackPlayer.shared.prepare()
        }

        if !DemoScreenshotSeed.isEnabled {
            authenticateLocalPlayer()
        }
        if !DemoScreenshotSeed.isEnabled {
            startIdleTimer()
            startAutosaveTimer()
        }

        if DemoScreenshotSeed.isEnabled {
            // Freeze the 3D board so App Store screenshot UITests can query controls.
            scnView.isPlaying = false
            scnView.rendersContinuously = false
        } else {
            let offline = gameModel.applyOfflineProgress()
            refreshHUD()
            updateNailDepth(animated: false, presentFreshNail: false)
            if let offline, offline.nailsEarned > 0 || offline.builderBucksEarned > 0 {
                pendingOfflineSummary = offline
            }
            persistGame()
            performiCloudSync(showToast: false)
        }

        if !DemoScreenshotSeed.isEnabled {
            Task {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await storeManager.updatePurchasedStatus()
                await storeManager.requestProducts()
                syncProEntitlement()
                updateAvailableColors()
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !isRunningUnitTests else { return }
        if DemoScreenshotSeed.celebrationBannerPreviewKind != nil {
            presentCelebrationBannerPreviewIfNeeded()
            return
        }
        presentReturnSurfacesIfNeeded()
    }

    /// Debug screenshot helper: pins one celebration on screen for `-CelebrationBannerPreview=<kind>`.
    private func presentCelebrationBannerPreviewIfNeeded() {
        guard let kind = DemoScreenshotSeed.celebrationBannerPreviewKind, !didPresentBannerPreview else { return }
        didPresentBannerPreview = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self else { return }
            switch kind {
            case "mark":
                self.presentSubtleToast(title: "Craftsmanship Mark", body: "Raised the Timber Barn")
            case "golden":
                self.showCelebration(.brassBurst(amount: 2_500))
            case "rush":
                self.showCelebration(.foremanRush(
                    duration: Int(Phase3Catalog.foremanRushDuration(luckyRank: 0)), multiplier: Int(Phase3Catalog.foremanRushMultiplier)
                ))
            case "toolbox":
                self.showCelebration(.toolboxStamped(streakDay: 4, bucks: 400, jobSharePercent: 20))
            case "crate":
                self.showCelebration(.supplyCrateOpened(bucks: 1_500))
            case "yard":
                let result = self.gameModel.buyHelper(id: "crane")
                self.showCelebration(.yardPurchase(message: result.message, success: result.success, kind: .helper(id: "crane")))
            case "welcome":
                let summary = OfflineProgressSummary(
                    secondsAway: 7_200, cappedSeconds: 7_200, nailsEarned: 48_000,
                    builderBucksEarned: 12_000, jobsCompleted: 1, completedJobNames: ["Build a Picnic Table"]
                )
                self.present(WelcomeBackViewController(summary: summary), animated: false)
            case "renovated":
                let starter = Phase3Catalog.starterToolboxBuilderBucks(rank: self.gameModel.blueprintPerkRank(.starterToolbox))
                let result = self.gameModel.performBlueprintRenovation()
                CelebrationPresenter.presentFlourish(
                    .renovationComplete(blueprintsEarned: result.blueprintsEarned, message: result.message, starterToolboxBucks: starter),
                    in: self.view
                )
            default:
                // "job" shows the picnic table; any catalog job id shows that build.
                let job = GameCatalog.jobs.first { $0.id == (kind == "job" ? "picnic" : kind) } ?? GameCatalog.jobs[0]
                guard let item = JobCompletionBannerItem.from(jobs: [job], bucks: job.builderBucksReward) else { return }
                self.jobBannerView = CelebrationPresenter.presentBanner(.jobComplete(item), in: self.view, below: self.overlayView)
            }
        }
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
        scnScene.background.contents = DesignArt.sceneBackdrop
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
        // Soft warm key + cream fill — matches parchment UI without hurting performance.
        let keyLight = SCNNode()
        keyLight.light = SCNLight()
        keyLight.light?.type = .directional
        keyLight.light?.color = UIColor(red: 1.0, green: 0.97, blue: 0.92, alpha: 1)
        keyLight.light?.intensity = 860
        keyLight.light?.shadowRadius = 8
        keyLight.light?.shadowColor = DesignPalette.outline.withAlphaComponent(0.35)
        keyLight.light?.castsShadow = true
        keyLight.position = SCNVector3(x: -5, y: 5, z: 5)
        keyLight.eulerAngles = SCNVector3(x: -.pi / 3, y: -.pi / 4, z: 0)
        scnScene.rootNode.addChildNode(keyLight)

        let fillLight = SCNNode()
        fillLight.light = SCNLight()
        fillLight.light?.type = .ambient
        fillLight.light?.color = UIColor(red: 0.92, green: 0.86, blue: 0.76, alpha: 1)
        fillLight.light?.intensity = 460
        scnScene.rootNode.addChildNode(fillLight)
    }

    func setupUI() {
        func hudLabel(_ font: UIFont, _ color: UIColor) -> UILabel {
            let label = DesignChrome.makeLabel(font: font.withMonospacedDigits, color: color, alignment: .center)
            label.numberOfLines = 1
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.65
            return label
        }
        bucksLabel = hudLabel(DesignTypography.hudStat(), DesignPalette.walnut)
        nailsLabel = hudLabel(DesignTypography.hudSecondary(), DesignPalette.walnutMuted)
        nailsLabel.isHidden = true // Full totals live on Progress; HUD stays essential-only.
        jobLabel = hudLabel(DesignTypography.hudSecondary(), DesignPalette.blueprint)
        jobLabel.numberOfLines = 1
        rateLabel = hudLabel(DesignTypography.hudMeta(), DesignPalette.walnutSoft)

        jobProgressView = UIProgressView(progressViewStyle: .default)
        DesignChrome.styleProgressBar(jobProgressView)
        jobProgressView.accessibilityLabel = "Job progress"
        jobProgressView.heightAnchor.constraint(equalToConstant: 10).isActive = true
        jobProgressView.layer.cornerRadius = 5

        let wallet = UIStackView(arrangedSubviews: [DesignArt.imageView(.coin, size: 26), bucksLabel])
        wallet.alignment = .center
        wallet.spacing = 6

        // Essentials only: Builder Bucks, rate, current job progress.
        let stack = UIStackView(arrangedSubviews: [wallet, rateLabel, jobLabel, jobProgressView])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 3
        stack.setCustomSpacing(DesignSpacing.xs, after: rateLabel)
        stack.setCustomSpacing(DesignSpacing.xs, after: jobLabel)
        stack.translatesAutoresizingMaskIntoConstraints = false

        hudCard = UIView()
        hudCard.isUserInteractionEnabled = true
        DesignChrome.styleCard(hudCard, radius: DesignRadius.sheet, borderColor: DesignPalette.borderStrong, shadowed: true)
        hudCard.translatesAutoresizingMaskIntoConstraints = false
        hudCard.addSubview(stack)
        view.addSubview(hudCard)

        let hudTap = UITapGestureRecognizer(target: self, action: #selector(openProgressOverview))
        hudCard.addGestureRecognizer(hudTap)
        hudCard.accessibilityTraits.insert(.button)
        hudCard.accessibilityHint = "Opens Progress"

        // Leave room on the trailing side for the menu button.
        let fill = hudCard.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 14)
        fill.priority = .init(999)
        NSLayoutConstraint.activate([
            hudCard.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            hudCard.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -70),
            hudCard.widthAnchor.constraint(lessThanOrEqualToConstant: 560),
            fill,
            stack.topAnchor.constraint(equalTo: hudCard.topAnchor, constant: 12),
            stack.bottomAnchor.constraint(equalTo: hudCard.bottomAnchor, constant: -12),
            stack.leadingAnchor.constraint(equalTo: hudCard.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: hudCard.trailingAnchor, constant: -14),
            jobProgressView.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])

        refreshHUD()
    }

    func setupHammerButton() {
        hammerButton = UIButton(type: .custom)
        hammerButton.setTitle("  Hammer", for: .normal)
        hammerButton.setImage(DesignArt.icon(.hammer, size: 40), for: .normal)
        hammerButton.setImage(DesignArt.icon(.hammer, size: 40), for: .highlighted)
        DesignChrome.styleLegacyButton(hammerButton, .primary, font: DesignTypography.rounded(.title2, weight: .heavy, maximumPointSize: 28))
        hammerButton.layer.cornerRadius = 32
        hammerButton.layer.borderWidth = DesignStroke.bold
        hammerButton.accessibilityLabel = "Hammer"
        hammerButton.accessibilityHint = "Tap to drive a nail. Hold to keep hammering."
        hammerButton.translatesAutoresizingMaskIntoConstraints = false

        hammerButton.addTarget(self, action: #selector(hammerButtonTapped), for: .touchDown)
        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleLongPress(_:)))
        longPress.minimumPressDuration = 0.3
        hammerButton.addGestureRecognizer(longPress)

        view.addSubview(hammerButton)

        NSLayoutConstraint.activate([
            hammerButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            hammerButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            hammerButton.widthAnchor.constraint(equalToConstant: 240),
            hammerButton.heightAnchor.constraint(equalToConstant: 64)
        ])
    }

    func setupYardButton() {
        // Legacy property kept for daily-bonus / golden-nail layout anchors.
        // The big Yard CTA is replaced by the side nail Shop tab.
        yardButton = UIButton(type: .system)
        yardButton.isHidden = true
        yardButton.isUserInteractionEnabled = false
        yardButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(yardButton)
        NSLayoutConstraint.activate([
            yardButton.bottomAnchor.constraint(equalTo: hammerButton.topAnchor, constant: -12),
            yardButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            yardButton.heightAnchor.constraint(equalToConstant: 1),
            yardButton.widthAnchor.constraint(equalToConstant: 1)
        ])

        setupNailTab()
    }

    /// Nail-head peeking from the edge opposite the hammer — under the HUD, clear of crew.
    func setupNailTab() {
        nailTabContainer = UIView()
        nailTabContainer.translatesAutoresizingMaskIntoConstraints = false
        nailTabContainer.isAccessibilityElement = false
        view.addSubview(nailTabContainer)

        nailTabButton = UIButton(type: .custom)
        nailTabButton.backgroundColor = DesignPalette.card
        DesignChrome.applyContinuousCorners(nailTabButton, radius: 22)
        nailTabButton.layer.borderWidth = DesignStroke.soft
        nailTabButton.layer.borderColor = DesignPalette.borderStrong.cgColor
        DesignShadow.softPill(on: nailTabButton.layer)
        DesignMotion.attachPressAnimation(to: nailTabButton)
        nailTabButton.translatesAutoresizingMaskIntoConstraints = false
        nailTabButton.accessibilityLabel = "Shop"
        nailTabButton.accessibilityHint = "Opens Yard upgrades and Jobsite Shop"
        nailTabButton.accessibilityIdentifier = "nailShopTab"
        nailTabButton.addTarget(self, action: #selector(openYard), for: .touchUpInside)
        nailTabContainer.addSubview(nailTabButton)

        let nailIcon = UIImageView(image: DesignArt.icon(.nail, size: 40))
        nailIcon.tag = 8801
        nailIcon.contentMode = .scaleAspectFit
        nailIcon.isUserInteractionEnabled = false
        nailIcon.translatesAutoresizingMaskIntoConstraints = false
        nailTabButton.addSubview(nailIcon)

        let coinHint = UIImageView(image: DesignArt.icon(.coin, size: 16))
        coinHint.tag = 8802
        coinHint.contentMode = .scaleAspectFit
        coinHint.isUserInteractionEnabled = false
        coinHint.translatesAutoresizingMaskIntoConstraints = false
        nailTabButton.addSubview(coinHint)

        nailTabBadge = UILabel()
        nailTabBadge.font = DesignTypography.roundedFixed(size: 11, weight: .heavy)
        nailTabBadge.textColor = .white
        nailTabBadge.textAlignment = .center
        nailTabBadge.backgroundColor = DesignPalette.warmOrange
        nailTabBadge.layer.cornerRadius = 9
        nailTabBadge.clipsToBounds = true
        nailTabBadge.isHidden = true
        nailTabBadge.isAccessibilityElement = false
        nailTabBadge.translatesAutoresizingMaskIntoConstraints = false
        nailTabButton.addSubview(nailTabBadge)

        // Sit under the HUD card so we never cover mid-scene helper figures.
        // Overhang a few points so the nail head reads as hammered into the edge.
        nailTabLeading = nailTabContainer.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: -6)
        nailTabTrailing = nailTabContainer.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: 6)
        NSLayoutConstraint.activate([
            nailTabContainer.topAnchor.constraint(equalTo: hudCard.bottomAnchor, constant: 14),
            nailTabContainer.widthAnchor.constraint(equalToConstant: 56),
            nailTabContainer.heightAnchor.constraint(equalToConstant: 72),
            nailTabButton.topAnchor.constraint(equalTo: nailTabContainer.topAnchor),
            nailTabButton.bottomAnchor.constraint(equalTo: nailTabContainer.bottomAnchor),
            nailTabButton.leadingAnchor.constraint(equalTo: nailTabContainer.leadingAnchor),
            nailTabButton.trailingAnchor.constraint(equalTo: nailTabContainer.trailingAnchor),
            nailIcon.centerXAnchor.constraint(equalTo: nailTabButton.centerXAnchor),
            nailIcon.centerYAnchor.constraint(equalTo: nailTabButton.centerYAnchor, constant: -6),
            nailIcon.widthAnchor.constraint(equalToConstant: 44),
            nailIcon.heightAnchor.constraint(equalToConstant: 44),
            coinHint.centerXAnchor.constraint(equalTo: nailTabButton.centerXAnchor),
            coinHint.bottomAnchor.constraint(equalTo: nailTabButton.bottomAnchor, constant: -8),
            coinHint.widthAnchor.constraint(equalToConstant: 16),
            coinHint.heightAnchor.constraint(equalToConstant: 16),
            nailTabBadge.topAnchor.constraint(equalTo: nailTabButton.topAnchor, constant: 2),
            nailTabBadge.trailingAnchor.constraint(equalTo: nailTabButton.trailingAnchor, constant: 2),
            nailTabBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 18),
            nailTabBadge.heightAnchor.constraint(equalToConstant: 18)
        ])
        applyNailTabEdge(for: PlayerFeedbackPreferences.hammerSide)
    }

    func applyNailTabEdge(for hammerSide: HammerSide) {
        guard nailTabContainer != nil else { return }
        let edge = NailTabEdge.opposite(of: hammerSide)
        nailTabLeading.isActive = false
        nailTabTrailing.isActive = false
        // Upright nail SVG: head up. Rotate so the head peeks outward from the edge.
        let nailIcon = nailTabButton.viewWithTag(8801)
        switch edge {
        case .leading:
            nailTabLeading.isActive = true
            nailIcon?.transform = CGAffineTransform(rotationAngle: -.pi / 2)
        case .trailing:
            nailTabTrailing.isActive = true
            nailIcon?.transform = CGAffineTransform(rotationAngle: .pi / 2)
        }
        nailTabButton.accessibilityValue = edge == .leading ? "Left edge" : "Right edge"
    }

    func refreshNailTabBadge() {
        guard nailTabBadge != nil, gameModel != nil else { return }
        let affordable = NextGoalAdvisor.cue(for: gameModel).detail.contains("Open Yard")
            || NextGoalAdvisor.cue(for: gameModel).detail.contains("Ready")
        nailTabBadge.isHidden = !affordable
        nailTabBadge.text = affordable ? "!" : nil
    }

    /// Compact Phase 3 cues: Next Goal workshop tag, Foreman Rush ribbon, Golden Nail catch.
    func setupPhase3HUD() {
        nextGoalButton = UIButton(type: .system)
        var goalConfig = UIButton.Configuration.filled()
        goalConfig.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 10, bottom: 6, trailing: 14)
        goalConfig.titleLineBreakMode = .byTruncatingTail
        goalConfig.imagePadding = 6
        goalConfig.cornerStyle = .capsule
        goalConfig.baseForegroundColor = DesignPalette.walnut
        goalConfig.background.strokeWidth = DesignStroke.soft
        goalConfig.titleTextAttributesTransformer = DesignTypography.transformer(
            DesignTypography.rounded(.footnote, weight: .bold, maximumPointSize: 18)
        )
        nextGoalButton.configuration = goalConfig
        DesignShadow.softPill(on: nextGoalButton.layer)
        DesignMotion.attachPressAnimation(to: nextGoalButton)
        nextGoalButton.translatesAutoresizingMaskIntoConstraints = false
        nextGoalButton.accessibilityIdentifier = "nextGoalCue"
        nextGoalButton.addTarget(self, action: #selector(openYardForNextGoal), for: .touchUpInside)
        view.addSubview(nextGoalButton)

        foremanRushLabel = UILabel()
        foremanRushLabel.font = DesignTypography.rounded(.footnote, weight: .heavy, maximumPointSize: 18)
        foremanRushLabel.adjustsFontForContentSizeCategory = true
        foremanRushLabel.textColor = Phase3Chrome.brassInk
        foremanRushLabel.textAlignment = .center
        foremanRushLabel.backgroundColor = Phase3Chrome.brass
        DesignChrome.applyContinuousCorners(foremanRushLabel, radius: DesignRadius.hudPill)
        foremanRushLabel.clipsToBounds = true
        foremanRushLabel.layer.borderWidth = DesignStroke.hairline
        foremanRushLabel.layer.borderColor = Phase3Chrome.brassDark.cgColor
        foremanRushLabel.isHidden = true
        foremanRushLabel.accessibilityIdentifier = "foremanRushCountdown"
        foremanRushLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(foremanRushLabel)

        goldenNailButton = UIButton(type: .custom)
        var nailConfig = UIButton.Configuration.plain()
        nailConfig.image = DesignArt.tile(.goldenNail, size: 40, wash: nil)
        nailConfig.title = "Golden Nail"
        nailConfig.imagePadding = 4
        nailConfig.contentInsets = NSDirectionalEdgeInsets(top: 2, leading: 8, bottom: 2, trailing: 12)
        nailConfig.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = DesignTypography.rounded(.subheadline, weight: .heavy, maximumPointSize: 20)
            outgoing.foregroundColor = Phase3Chrome.brassInk
            return outgoing
        }
        goldenNailButton.configuration = nailConfig
        goldenNailButton.backgroundColor = Phase3Chrome.brassLight
        DesignChrome.applyContinuousCorners(goldenNailButton, radius: 22)
        DesignShadow.softPill(on: goldenNailButton.layer)
        goldenNailButton.layer.borderWidth = DesignStroke.soft
        goldenNailButton.layer.borderColor = Phase3Chrome.brassDark.cgColor
        goldenNailButton.isHidden = true
        goldenNailButton.accessibilityIdentifier = "goldenNailButton"
        goldenNailButton.accessibilityLabel = "Golden Nail — tap for Foreman Rush or Builder Bucks"
        goldenNailButton.translatesAutoresizingMaskIntoConstraints = false
        goldenNailButton.addTarget(self, action: #selector(goldenNailTapped), for: .touchUpInside)
        view.addSubview(goldenNailButton)

        goldenNailAboveYard = goldenNailButton.bottomAnchor.constraint(equalTo: yardButton.topAnchor, constant: -14)
        NSLayoutConstraint.activate([
            nextGoalButton.topAnchor.constraint(equalTo: hudCard.bottomAnchor, constant: 10),
            nextGoalButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            nextGoalButton.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            nextGoalButton.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),
            nextGoalButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 34),

            foremanRushLabel.topAnchor.constraint(equalTo: nextGoalButton.bottomAnchor, constant: 6),
            foremanRushLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            foremanRushLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 120),
            foremanRushLabel.heightAnchor.constraint(equalToConstant: 28),

            // Keep Golden Nail off the active nail — lower-right above the Yard button.
            goldenNailButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),
            goldenNailAboveYard,
            goldenNailButton.heightAnchor.constraint(equalToConstant: 44),
        ])
    }

    // --- Customization UI Setup ---
    func setupCustomizationUI() {
        customizationContainerView = UIView()
        DesignChrome.styleCard(
            customizationContainerView,
            radius: DesignRadius.sheet,
            shadowed: true
        )
        customizationContainerView.layer.borderColor = DesignPalette.borderStrong.cgColor
        customizationContainerView.accessibilityViewIsModal = true
        customizationContainerView.maximumContentSizeCategory = .extraExtraExtraLarge
        customizationContainerView.isHidden = true
        customizationContainerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(customizationContainerView)

        let closeButton = UIButton(type: .system)
        closeButton.setImage(DesignArt.icon(.close, size: 32), for: .normal)
        DesignMotion.attachPressAnimation(to: closeButton)
        closeButton.accessibilityLabel = "Close customize"
        closeButton.addTarget(self, action: #selector(hideCustomizationScreenWrapper), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        customizationContainerView.addSubview(closeButton)

        let titleLabel = UILabel()
        titleLabel.text = "Customize Workshop"
        titleLabel.font = DesignTypography.rounded(.title3, weight: .heavy, maximumPointSize: 24)
        titleLabel.textColor = ConstructionTheme.ink
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontForContentSizeCategory = true
        titleLabel.adjustsFontSizeToFitWidth = true
        titleLabel.minimumScaleFactor = 0.7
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
        DesignChrome.styleCard(previewChrome, radius: DesignRadius.card, fill: DesignPalette.cream)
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
        namePill.backgroundColor = .clear
        DesignChrome.applyContinuousCorners(namePill, radius: DesignRadius.hudPill)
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
        previewStatusBadge.font = DesignTypography.footnoteSemibold()
        previewStatusBadge.adjustsFontSizeToFitWidth = true
        previewStatusBadge.minimumScaleFactor = 0.7
        previewStatusBadge.textAlignment = .center
        previewStatusBadge.adjustsFontForContentSizeCategory = true
        DesignChrome.applyContinuousCorners(previewStatusBadge, radius: DesignRadius.hudPill)
        previewStatusBadge.clipsToBounds = true
        previewStatusBadge.translatesAutoresizingMaskIntoConstraints = false
        statusRow.addSubview(previewStatusBadge)
        previewHeader.addArrangedSubview(statusRow)

        hammerPreviewView = SCNView()
        hammerPreviewView.backgroundColor = DesignPalette.blueprintWash
        DesignChrome.applyContinuousCorners(hammerPreviewView, radius: DesignRadius.pill)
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

        customizeSaveButton = UIButton(type: .custom)
        customizeSaveButton.setTitle("Save & Close", for: .normal)
        DesignChrome.styleLegacyButton(customizeSaveButton, .primary)
        customizeSaveButton.addTarget(self, action: #selector(saveCustomizationAndClose), for: .touchUpInside)
        customizeSaveButton.translatesAutoresizingMaskIntoConstraints = false
        customizationContainerView.addSubview(customizeSaveButton)

        let finishesButton = UIButton(type: .system)
        DesignChrome.styleButton(finishesButton, .secondary, title: "Nail Finishes & Board Stains", image: DesignArt.icon(.palette, size: 26), font: DesignTypography.buttonPill())
        finishesButton.configuration?.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        finishesButton.accessibilityIdentifier = "customize.finishes"
        finishesButton.addTarget(self, action: #selector(openCosmeticPicker), for: .touchUpInside)
        finishesButton.translatesAutoresizingMaskIntoConstraints = false
        customizationContainerView.addSubview(finishesButton)

        let padding: CGFloat = 18
        let hintTop = customizeHint.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 6)
        hintTop.priority = .defaultLow
        let customizeWidth = customizationContainerView.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.92)
        customizeWidth.priority = .init(999)
        let previewHeight = hammerPreviewView.heightAnchor.constraint(equalTo: customizationContainerView.widthAnchor, multiplier: 0.48)
        previewHeight.priority = .init(700)
        let carouselHeight: CGFloat = 58

        NSLayoutConstraint.activate([
            customizationContainerView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            customizationContainerView.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            customizeWidth,
            customizationContainerView.widthAnchor.constraint(lessThanOrEqualToConstant: 480),
            customizationContainerView.topAnchor.constraint(greaterThanOrEqualTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            customizationContainerView.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),

            closeButton.topAnchor.constraint(equalTo: customizationContainerView.topAnchor, constant: 8),
            closeButton.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor, constant: 8),
            closeButton.widthAnchor.constraint(equalToConstant: 44),
            closeButton.heightAnchor.constraint(equalToConstant: 44),

            titleLabel.topAnchor.constraint(equalTo: customizationContainerView.topAnchor, constant: padding),
            customizeHint.topAnchor.constraint(greaterThanOrEqualTo: closeButton.bottomAnchor),
            titleLabel.centerXAnchor.constraint(equalTo: customizationContainerView.centerXAnchor),
            titleLabel.leadingAnchor.constraint(greaterThanOrEqualTo: closeButton.trailingAnchor, constant: 4),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: customizationContainerView.trailingAnchor, constant: -padding),

            customizeHint.topAnchor.constraint(greaterThanOrEqualTo: titleLabel.bottomAnchor, constant: 6),
            hintTop,
            customizeHint.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor, constant: padding),
            customizeHint.trailingAnchor.constraint(equalTo: customizationContainerView.trailingAnchor, constant: -padding),

            previewChrome.topAnchor.constraint(equalTo: customizeHint.bottomAnchor, constant: 10),
            previewChrome.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor, constant: padding),
            previewChrome.trailingAnchor.constraint(equalTo: customizationContainerView.trailingAnchor, constant: -padding),

            previewHeader.topAnchor.constraint(equalTo: previewChrome.topAnchor, constant: 10),
            previewHeader.leadingAnchor.constraint(equalTo: previewChrome.leadingAnchor, constant: 10),
            previewHeader.trailingAnchor.constraint(equalTo: previewChrome.trailingAnchor, constant: -10),

            previewColorNameLabel.topAnchor.constraint(equalTo: namePill.topAnchor, constant: 2),
            previewColorNameLabel.bottomAnchor.constraint(equalTo: namePill.bottomAnchor),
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
            previewHeight,
            hammerPreviewView.heightAnchor.constraint(greaterThanOrEqualToConstant: 100),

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

            customizeSaveButton.topAnchor.constraint(equalTo: finishesButton.bottomAnchor, constant: 10),
            customizeSaveButton.leadingAnchor.constraint(equalTo: customizationContainerView.leadingAnchor, constant: padding),
            customizeSaveButton.trailingAnchor.constraint(equalTo: customizationContainerView.trailingAnchor, constant: -padding),
            customizeSaveButton.heightAnchor.constraint(equalToConstant: 50),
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
        layout.minimumLineSpacing = 6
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
        previewScene.background.contents = DesignPalette.blueprintWash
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
        let headGeo = SCNBox(width: 0.85, height: CGFloat(headHeight), length: 0.42, chamferRadius: 0.1)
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
        let hammerHeadGeo = SCNBox(width: 1.0, height: 0.3, length: 0.5, chamferRadius: 0.1)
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
        activeHammerSide = side
        applyNailTabEdge(for: side)
        guard hammerNode != nil, let pivotNode = hammerNode.childNodes.first else { return }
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
        let boardGeo = SCNBox(width: 3.0, height: 1.5, length: 2, chamferRadius: 0.14)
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
        hammerButton.backgroundColor = DesignPalette.warmOrangeShade

        hammerAction(fromHold: true)
        autoHammerTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.hammerAction(fromHold: true)
        }
    }

    func stopAutoHammering() {
        autoHammerTimer?.invalidate()
        autoHammerTimer = nil
        isAutoHammering = false
        hammerButton.backgroundColor = DesignPalette.warmOrange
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
            menuView.transform = DesignMotion.entranceTransform(scale: 0.92)
            menuView.alpha = 0

            UIView.animate(withDuration: 0.3, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5, options: [], animations: {
                self.overlayView.alpha = 1
                self.menuView.transform = .identity
                self.menuView.alpha = 1
            })
        } else {
            UIView.animate(withDuration: 0.25, animations: {
                self.overlayView.alpha = 0
                self.menuView.transform = DesignMotion.entranceTransform(scale: 0.92)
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
        presentShopHub(startingAt: .jobsite, yardTab: .handles)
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
        if !DesignMotion.reduceMotion {
            previewRoot.runAction(rotateAction, forKey: "previewRotation")
        }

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
        if DemoScreenshotSeed.isEnabled || !UIView.areAnimationsEnabled {
            overlayView.alpha = 1
            customizationContainerView.alpha = 1
            customizationContainerView.transform = .identity
        } else {
            customizationContainerView.alpha = 0
            customizationContainerView.transform = DesignMotion.entranceTransform(scale: 0.9)

            UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.5, options: [], animations: {
                self.overlayView.alpha = 1
                self.customizationContainerView.alpha = 1
                self.customizationContainerView.transform = .identity
            })
        }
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
            self.customizationContainerView.transform = DesignMotion.entranceTransform(scale: 0.9)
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
        customizeSaveButton?.setTitle(canSave ? "Save & Close" : "Unlock in Shop to Save", for: .normal)
        customizeSaveButton?.setTitleColor(DesignPalette.walnutSoft, for: .disabled)
        customizeSaveButton?.backgroundColor = canSave ? DesignPalette.warmOrange : DesignPalette.parchment
        customizeSaveButton?.layer.borderColor = (canSave ? DesignPalette.warmOrangeShade : DesignPalette.borderStrong).cgColor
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
        let content: CelebrationContent
        if title == "Craftsmanship Mark" {
            content = .craftsmanshipMark(title: body)
        } else {
            content = .subtleInfo(title: title, body: body)
        }
        // Capture the toast view as the achievement toast so re-entry replaces it.
        Phase3Chrome.showCelebration(content, in: view) {
            $0.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24)
        }
        achievementToastView = view.subviews.last { $0.accessibilityIdentifier == "workshopCelebrationToast" }
        if let toast = achievementToastView {
            toast.accessibilityIdentifier = "achievementToast"
        }
    }

    func syncProEntitlement() {
        guard storeManager != nil, gameModel != nil else { return }
        gameModel.setProHammer(storeManager.hasProHammer)
    }

    func refreshHUD() {
        guard bucksLabel != nil else { return }
        let state = gameModel.state
        bucksLabel.text = ShortNumberFormatter.string(state.builderBucks)
        bucksLabel.accessibilityLabel = "\(ShortNumberFormatter.spoken(state.builderBucks)) Builder Bucks"
        rateLabel.text = "\(ShortNumberFormatter.rate(gameModel.nailsPerSecond)) · \(ShortNumberFormatter.string(gameModel.nailsPerHit))/hit"
        rateLabel.accessibilityLabel = "\(ShortNumberFormatter.rate(gameModel.nailsPerSecond)) idle, \(gameModel.nailsPerHit) per hit"

        if let job = gameModel.currentJob {
            let pct = ShortNumberFormatter.progress(
                current: state.currentJobProgress,
                total: job.nailsRequired,
                asPercent: true
            )
            jobLabel.text = "\(job.name) · \(pct)"
            jobLabel.accessibilityLabel = "\(job.name), \(pct) complete"
            let progress = Float(state.currentJobProgress) / Float(max(job.nailsRequired, 1))
            jobProgressView.setProgress(progress, animated: true)
            jobProgressView.isHidden = false
        } else {
            jobLabel.text = "Jobs done"
            jobProgressView.setProgress(1, animated: true)
        }

        refreshNextGoalCue()
        refreshForemanRushHUD()
        refreshGoldenNailHUD()
        refreshNailTabBadge()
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
                title = NextGoalAdvisor.isNudge(cue) ? "New: \(name)" : "Ready: \(name)"
            } else if let progress = cue.progress {
                // Round down so an unaffordable goal never reads 100%.
                title = "Next: \(name) · \(Int(progress * 100))%"
            } else {
                title = "Next: \(name)"
            }
        case .milestone:
            title = "Next: \(cue.title) · \(Int((cue.progress ?? 0) * 100))%"
        case .renovation:
            title = "Ready: Renovate"
        case .none:
            title = cue.title
        }
        if nextGoalButton.configuration?.title != title {
            let ready = title.hasPrefix("Ready")
            let isNew = title.hasPrefix("New:")
            var config = nextGoalButton.configuration
            config?.title = title
            config?.image = DesignArt.icon(isNew ? .star : (ready ? .sparkle : .clock), size: 20)
            if isNew {
                config?.background.backgroundColor = DesignPalette.sageWash
                config?.background.strokeColor = DesignPalette.sageSoft
            } else if ready {
                config?.background.backgroundColor = DesignPalette.honeyWash
                config?.background.strokeColor = DesignPalette.honeyShade
            } else {
                config?.background.backgroundColor = DesignPalette.card
                config?.background.strokeColor = DesignPalette.borderStrong
            }
            nextGoalButton.configuration = config
        }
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
            showCelebration(
                .foremanRush(duration: Int(duration), multiplier: Int(multiplier))
            )
        case .builderBucksBurst(let amount):
            showCelebration(.brassBurst(amount: amount))
        }
    }

    func showWorkshopToast(title: String, message: String) {
        showCelebration(.workshopToast(title: title, message: message))
    }

    func showCelebration(_ content: CelebrationContent) {
        // Below the Next Goal tag and Rush pill, so the countdown stays readable.
        Phase3Chrome.showCelebration(content, in: view) {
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
        if DemoScreenshotSeed.isEnabled {
            return
        }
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
                announceJobCompletions(result.jobsCompleted, bucks: NextGoalAdvisor.bannerBucks(result.jobsCompleted))
            } else if result.builderBucksEarned > 0 {
                showFloatingBuilderBucksGain(amount: result.builderBucksEarned)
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
        presentShopHub(startingAt: .yard, yardTab: .handles)
    }

    /// The goal button opens the Yard tab that holds the goal it names.
    @objc func openYardForNextGoal() {
        presentShopHub(
            startingAt: .yard,
            yardTab: ProgressionReveal.tab(for: NextGoalAdvisor.cue(for: gameModel).kind)
        )
    }

    @objc func openProgressOverview() {
        let progress = ProgressOverviewViewController(gameModel: gameModel)
        let nav = UINavigationController(rootViewController: progress)
        presentJobsiteSheet(nav)
    }

    private func presentShopHub(startingAt segment: ShopHubSegment, yardTab: YardTab) {
        let hub = ShopHubViewController(
            gameModel: gameModel,
            storeManager: storeManager,
            startingAt: segment,
            yardTab: yardTab
        )
        hub.delegate = self
        let nav = UINavigationController(rootViewController: hub)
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
        nailTabContainer?.isHidden = true
        present(nav, animated: true)
    }

    func restoreJobsiteChrome() {
        menuButton?.isHidden = false
        nailTabContainer?.isHidden = false
        // Page sheets can pause SceneKit updates; re-sync after dismiss so Left/Right always matches Settings.
        applyHammerSide(PlayerFeedbackPreferences.hammerSide)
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

        let content = CelebrationContent.jobComplete(item)
        let banner = CelebrationPresenter.presentBanner(
            content,
            in: view,
            below: overlayView
        )
        banner.accessibilityIdentifier = "jobCompletionBanner"
        jobBannerView = banner

        let hide = DispatchWorkItem { [weak self] in
            guard let self else { return }
            // A screen opened over the banner, so save it for when the player returns.
            if self.isJobsiteCovered { self.jobBannerQueue.requeueFirst(item) }
            self.dismissJobCompletionBanner()
        }
        jobBannerHideWorkItem = hide
        DispatchQueue.main.asyncAfter(deadline: .now() + content.intensity.holdSeconds, execute: hide)
    }

    private func dismissJobCompletionBanner() {
        guard let banner = jobBannerView else {
            jobBannerQueue.markDisplayFinished()
            flushJobCompletionBannersIfNeeded()
            return
        }
        CelebrationPresenter.dismissBanner(banner, animated: true) { [weak self] in
            self?.jobBannerView = nil
            self?.jobBannerQueue.markDisplayFinished()
            self?.flushJobCompletionBannersIfNeeded()
        }
    }

    // MARK: - Hit feedback (sound, floating +N, sawdust, scene taps)

    /// Soft cream chip for mid-job stage payments (Builder Bucks without a job banner).
    func showFloatingBuilderBucksGain(amount: Int) {
        guard amount > 0, floatingFeedbackContainer != nil else { return }
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        let label = UILabel()
        label.text = "+\(ConstructionTheme.formatBucks(amount)) Builder Bucks"
        label.font = DesignTypography.roundedFixed(size: 16, weight: .heavy)
        label.textColor = DesignPalette.walnut
        label.textAlignment = .center
        label.backgroundColor = DesignPalette.honeyWash
        label.sizeToFit()
        label.bounds.size.width += 28
        label.bounds.size.height += 12
        label.layer.cornerRadius = label.bounds.height / 2
        label.clipsToBounds = true
        label.layer.borderWidth = DesignStroke.soft
        label.layer.borderColor = DesignPalette.honeyShade.cgColor
        label.isAccessibilityElement = false
        let anchor = projectedNailScreenPoint()
        label.center = CGPoint(x: anchor.x, y: anchor.y - 56)
        floatingFeedbackContainer.addSubview(label)
        UIAccessibility.post(notification: .announcement, argument: "Plus \(amount) Builder Bucks")

        if reduceMotion {
            UIView.animate(withDuration: 0.7, animations: { label.alpha = 0 }, completion: { _ in label.removeFromSuperview() })
            return
        }
        label.alpha = 0
        label.transform = DesignMotion.entranceTransform(scale: 0.85)
        UIView.animate(withDuration: 0.2, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.6) {
            label.alpha = 1
            label.transform = .identity
        }
        UIView.animate(withDuration: 0.85, delay: 0.15, options: [.curveEaseOut]) {
            label.center = CGPoint(x: label.center.x, y: label.center.y - 48)
            label.alpha = 0
        } completion: { _ in
            label.removeFromSuperview()
        }
    }

    func playHitFeedback(resolution: HitResolution) {
        HammerFeedbackPlayer.shared.playHit(perfect: resolution.wasPerfectStrike)
    }

    func showFloatingNailGain(amount: Int, perfect: Bool) {
        guard amount > 0, floatingFeedbackContainer != nil else { return }
        let reduceMotion = UIAccessibility.isReduceMotionEnabled

        let label = UILabel()
        label.text = perfect ? "+\(amount)  Sweet Spot!" : "+\(amount)"
        label.font = DesignTypography.roundedFixed(size: perfect ? 22 : 20, weight: .heavy)
        label.textColor = perfect ? DesignPalette.orangeInk : DesignPalette.walnut
        label.textAlignment = .center
        label.sizeToFit()
        if perfect {
            label.bounds.size.width += 24
            label.bounds.size.height += 8
            label.backgroundColor = DesignPalette.honeyWash
            label.layer.cornerRadius = label.bounds.height / 2
            label.clipsToBounds = true
        } else {
            label.layer.shadowColor = DesignPalette.card.cgColor
            label.layer.shadowOpacity = 0.9
            label.layer.shadowRadius = 2
            label.layer.shadowOffset = .zero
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
        if DemoScreenshotSeed.isEnabled { return }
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
        if DemoScreenshotSeed.isEnabled { return }
        guard ProgressionReveal.showsDailyBonus(state: gameModel.state),
              let preview = gameModel.dailyBonusPreview() else { return }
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
        DesignChrome.styleCard(banner, radius: DesignRadius.card, borderColor: DesignPalette.honeyShade, borderWidth: DesignStroke.bold, shadowed: true)
        banner.translatesAutoresizingMaskIntoConstraints = false

        let header = UILabel()
        header.text = "Morning Toolbox Check-In"
        header.font = DesignTypography.hudSecondary()
        header.numberOfLines = 0
        header.textColor = ConstructionTheme.ink
        header.adjustsFontForContentSizeCategory = true
        header.translatesAutoresizingMaskIntoConstraints = false

        let payout = UILabel()
        payout.text = dailyBonusPayoutText(preview)
        payout.font = DesignTypography.hudMeta()
        payout.textColor = DesignPalette.walnutSoft
        payout.numberOfLines = 0
        payout.adjustsFontForContentSizeCategory = true
        payout.translatesAutoresizingMaskIntoConstraints = false

        let punch = Phase3Chrome.makePunchStrip(
            dayStates: Phase3Chrome.punchStates(streakDay: preview.streakDay, alreadyClaimedToday: false)
        )

        let claim = UIButton(type: .system)
        DesignChrome.styleButton(claim, .pill, title: "Stamp In")
        claim.setContentCompressionResistancePriority(.required, for: .horizontal)
        claim.setContentHuggingPriority(.required, for: .horizontal)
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

            header.topAnchor.constraint(equalTo: banner.topAnchor, constant: 12),
            header.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 12),
            header.trailingAnchor.constraint(equalTo: claim.leadingAnchor, constant: -8),

            payout.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 1),
            payout.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            payout.trailingAnchor.constraint(equalTo: header.trailingAnchor),

            punch.topAnchor.constraint(greaterThanOrEqualTo: payout.bottomAnchor, constant: 8),
            punch.topAnchor.constraint(greaterThanOrEqualTo: claim.bottomAnchor, constant: 8),
            punch.leadingAnchor.constraint(equalTo: banner.leadingAnchor, constant: 12),
            punch.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -12),
            punch.bottomAnchor.constraint(equalTo: banner.bottomAnchor, constant: -12),

            claim.trailingAnchor.constraint(equalTo: banner.trailingAnchor, constant: -10),
            claim.topAnchor.constraint(equalTo: banner.topAnchor, constant: 12),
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
        showCelebration(
            .toolboxStamped(
                streakDay: result.streakDay,
                bucks: result.builderBucksAwarded,
                jobSharePercent: pct
            )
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

extension GameViewController: ShopHubViewControllerDelegate {
    func shopHubDidChangeGameState() {
        refreshHUD()
        updateNailDepth(animated: true, presentFreshNail: false)
        persistGame()
    }

    func shopHubDidRequestBlueprintRenovation() {
        refreshHUD()
        updateNailDepth(animated: false, presentFreshNail: true)
        persistGame()
    }
}

extension GameViewController: YardViewControllerDelegate {
    func yardDidChangeGameState() {
        shopHubDidChangeGameState()
    }

    func yardDidRequestBlueprintRenovation() {
        shopHubDidRequestBlueprintRenovation()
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
