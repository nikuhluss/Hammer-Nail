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
                state = "Locked — unlock in Store supplies"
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
    
    // MARK: - Shell (header, tabs, pages)

    func setupShell() {
        header = ShellHeaderView()
        header.ticker.headline = { [weak self] index in
            guard let self else { return "" }
            return NewsTicker.headline(at: index, for: self.gameModel.state)
        }
        tabBar = ShellTabBar()
        tabBar.onSelect = { [weak self] in self?.select($0) }
        pageContainer = UIView()
        pageContainer.isHidden = true

        // Bottom to top: Build screen, page, header and tabs, Customize.
        for child in [pageContainer!, header!, tabBar!] {
            child.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(child)
        }
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: view.topAnchor),
            header.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            tabBar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            tabBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            tabBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            pageContainer.topAnchor.constraint(equalTo: header.bottomAnchor),
            pageContainer.bottomAnchor.constraint(equalTo: tabBar.topAnchor),
            pageContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            pageContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    private func page(for tab: AppTab) -> PageViewController? {
        if let existing = pages[tab] { return existing }
        let made: PageViewController
        switch tab {
        case .build: return nil
        case .store: made = StoreViewController(host: self)
        case .houses: made = HousesViewController(host: self)
        case .more: made = MoreViewController(host: self)
        }
        pages[tab] = made
        return made
    }

    /// Shows one tab. The Build screen always runs underneath.
    func select(_ tab: AppTab) {
        stopAutoHammering()
        if let old = pages[activeTab], tab != activeTab {
            old.willMove(toParent: nil)
            old.view.removeFromSuperview()
            old.removeFromParent()
        }
        activeTab = tab
        tabBar.select(tab)
        let isCovered = tab != .build
        pageContainer.isHidden = !isCovered
        // Controls under a page are off, so neither a finger nor VoiceOver can land on them.
        hammerButton.isHidden = isCovered
        nextGoalButton.isHidden = isCovered
        refreshGoldenNailHUD()
        // The 3D board is covered, so don't spend battery animating it.
        if boardPhase != .warming { scnScene.isPaused = tab != .build }
        guard let page = page(for: tab) else {
            refreshHUD()
            showPendingToast()
            return
        }
        if page.parent == nil {
            addChild(page)
            page.view.translatesAutoresizingMaskIntoConstraints = false
            pageContainer.addSubview(page.view)
            NSLayoutConstraint.activate([
                page.view.topAnchor.constraint(equalTo: pageContainer.topAnchor),
                page.view.bottomAnchor.constraint(equalTo: pageContainer.bottomAnchor),
                page.view.leadingAnchor.constraint(equalTo: pageContainer.leadingAnchor),
                page.view.trailingAnchor.constraint(equalTo: pageContainer.trailingAnchor)
            ])
            page.didMove(toParent: self)
        }
        page.refresh()
    }

    func openStore(_ section: StoreSection) {
        (page(for: .store) as? StoreViewController)?.show(section)
        select(.store)
    }

    /// Call after a page changes the game: saves, then redraws everything on show.
    func gameDidChange() {
        refreshHUD()
        updateNailDepth(animated: true, presentFreshNail: false)
        persistGame()
        refreshPage()
    }

    /// Slower-moving parts: the open page, tab badges, and the sawdust pile.
    func refreshPage() {
        guard tabBar != nil else { return }
        if let nav = presentedViewController as? UINavigationController {
            (nav.topViewController as? PageViewController)?.refresh()
        } else if presentedViewController == nil {
            pages[activeTab]?.refresh()
        }

        let wallet = gameModel.state.builderBucks
        let ready = gameModel.availableUpgrades.filter { gameModel.price(of: $0) <= wallet }.count
        // A Golden Nail is worth coming back for.
        tabBar.setBadge(activeTab != .build && gameModel.activeEvents.activeNail != nil ? "!" : nil, for: .build)
        tabBar.setBadge(ready > 0 ? "\(min(ready, 99))" : nil, for: .store)
        tabBar.setBadge(gameModel.houseProgress.isDone ? "!" : nil, for: .houses)

        sawdustLayer.update(level: Sawdust.level(marks: gameModel.state.unlockedAchievementIDs.count))
    }

    /// Applies the player's wall color from the More tab.
    func applyLook() {
        let wall = DesignArt.sceneBackdrop(PlayerFeedbackPreferences.wallColor)
        boardCover?.image = wall
        if boardPhase != .warming { scnScene.background.contents = wall }
        refreshPage()
    }

    // MARK: - Saves

    /// Puts a different save in play: import, wipe, or the other workshop.
    func replaceGame(with state: GameState) {
        gameModel.replaceState(state)
        syncProEntitlement()
        resetBoard()
        persistGame()
    }

    func switchChannel(to channel: SaveChannel) {
        guard channel != GamePersistence.channel else { return }
        persistGame()
        GamePersistence.channel = channel
        gameModel.replaceState(GamePersistence.load() ?? .fresh())
        syncProEntitlement()
        pendingOfflineSummary = nil
        queueShiftReport(gameModel.applyOfflineProgress())
        resetBoard()
        persistGame()
    }

    /// Clears anything on screen that belonged to the previous save.
    private func resetBoard() {
        updateNailDepth(animated: false, presentFreshNail: false)
        refreshHUD()
        refreshPage()
    }

    /// Scores and marks only count in the live workshop.
    private var reportsToGameCenter: Bool {
        isGameCenterEnabled && GamePersistence.channel == .live
    }

    /// Scores every hit immediately — swing animation never drops taps or hold ticks.
    func hammerAction() {
        guard hammerNode != nil, nailNode != nil, gameModel != nil else { return }

        let nailsBefore = gameModel.state.totalNailsHammered
        let result = gameModel.hammer()

        animateHammerSwing(jobsCompleted: result.jobsCompleted.count)
        updateNailDepth(animated: true, presentFreshNail: finishedNail(
            jobsJustCompleted: result.jobsCompleted.count,
            nailsBefore: nailsBefore
        ))
        refreshHUD()
        HammerFeedbackPlayer.shared.playHit(perfect: false)
        showFloatingNailGain(amount: result.nailsAdded)
        emitSawdustBurst()

        if !result.jobsCompleted.isEmpty {
            announceJobCompletions(result.jobsCompleted, bucks: NextGoalAdvisor.bannerBucks(result.jobsCompleted))
        }

        if reportsToGameCenter {
            gameCenter.submitScore(gameModel.state.totalNailsHammered)
        }
    }

    @objc func hammerButtonTapped() {
        guard !isAutoHammering else { return }
        hammerAction()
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
    /// Check this before touching the scene from the main thread.
    private(set) var boardPhase = BoardPhase.building
    private var firstFrameWatcher: FirstFrameWatcher?
    #if DEBUG
    private var stallMeter: StallMeter?
    #endif
    /// The bare wall, on show until the board has drawn. Without it the screen starts black.
    private var boardCover: UIImageView?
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
    var header: ShellHeaderView!
    var tabBar: ShellTabBar!
    var pageContainer: UIView!
    private(set) var activeTab: AppTab = .build
    private var pages: [AppTab: PageViewController] = [:]
    /// Everything that only informs lives in here. It never takes touches.
    let messageLayer = UIView()
    /// The open space for the nail, the board, and the Golden Nail.
    let playArea = UILayoutGuide()
    var sawdustLayer: SawdustLayerView!
    var hudCard: UIView!
    var jobLabel: UILabel!
    var jobProgressView: UIProgressView!
    var hammerButton: UIButton!
    var autoHammerTimer: Timer?
    var isAutoHammering = false

    // Phase 1 feel — sound/haptics, nail sink, banners
    let jobBannerQueue = JobCompletionBannerQueue()
    var jobBannerView: UIView?
    var jobBannerHideWorkItem: DispatchWorkItem?
    var floatingFeedbackContainer: UIView!
    var sceneTapRecognizer: UITapGestureRecognizer?

    // Phase 3 — Golden Nail, Foreman Rush, Next Goal
    var goldenNailButton: UIButton!
    var foremanRushLabel: UILabel!
    var nextGoalButton: UIButton!
    private var didPresentBannerPreview = false
    /// A toast that came up while another screen was open. Shown on the way back.
    private var pendingToast: (title: String, body: String)?
    /// Golden Nails land somewhere new each time, so they have to be chased.
    private var goldenNailX: NSLayoutConstraint!
    private var goldenNailY: NSLayoutConstraint!
    private var placedNail: GoldenNailSpawn?
    private var pendingOfflineSummary: OfflineProgressSummary?
    var goldenNailShimmer: CABasicAnimation?

    /// Dims the screen behind Customize.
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

    /// Set before the view loads to build the whole screen from this state, with no timers,
    /// saving, sound, or Game Center. Layout tests use it.
    var stillState: GameState?

    /// Nothing should move, save, or reach a server on its own.
    private var isStill: Bool { stillState != nil || DemoScreenshotSeed.isEnabled }

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()

        if isRunningUnitTests, stillState == nil {
            return
        }

        storeManager = StoreManager()
        if let stillState {
            gameModel = GameModel(state: stillState)
        } else {
            loadOrCreateGame()
        }

        NotificationCenter.default.addObserver(self, selector: #selector(handlePurchasesUpdated(_:)), name: .purchasesUpdated, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleConsumableCredited(_:)), name: .consumableCredited, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(appDidEnterBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(appWillEnterForeground), name: UIApplication.willEnterForegroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleHammerSideDidChange(_:)), name: .hammerSideDidChange, object: nil)

        storeManager.onConsumablePurchase = { [weak self] _, bucks, transactionID in
            // Saved before StoreKit is told the purchase is finished, so a paid crate can't be lost.
            self?.creditCrate(bucks, transactionID: transactionID)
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

        setupShell()
        setupMessageLayer()
        setupUI()
        setupHammerButton()
        setupPhase3HUD()
        setupFloatingFeedbackLayer()
        view.bringSubviewToFront(goldenNailButton)
        view.bringSubviewToFront(pageContainer)
        view.bringSubviewToFront(header)
        view.bringSubviewToFront(tabBar)
        setupOverlay()
        setupCustomizationUI()
        setupSceneTapToHammer()
        refreshHUD()
        refreshPage()
        // AudioQueue priming can stall the main thread on simulators, which
        // leaves the launch screen up and blocks App Store screenshot UITests.
        if !isStill {
            HammerFeedbackPlayer.shared.prepare()
        }

        if !isStill, !DemoScreenshotSeed.isLiveBoard {
            authenticateLocalPlayer()
        }
        if !isStill {
            startIdleTimer()
            startAutosaveTimer()
        }

        if isStill {
            // Freeze the 3D board so App Store screenshot UITests can query controls.
            boardPhase = .ready
            scnView.isPlaying = false
            scnView.rendersContinuously = false
        } else {
            let offline = gameModel.applyOfflineProgress()
            refreshHUD()
            updateNailDepth(animated: false, presentFreshNail: false)
            queueShiftReport(offline)
            persistGame()
            if !DemoScreenshotSeed.isLiveBoard {
                performiCloudSync(showToast: false)
                // On a new device the save arrives a moment after the first launch.
                NotificationCenter.default.addObserver(
                    self, selector: #selector(iCloudDidChange),
                    name: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: nil
                )
            }
            coverBoard()
        }

        if !isStill {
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
        guard !isRunningUnitTests, stillState == nil else { return }
        startBoard()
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
                    duration: Int(Phase3Catalog.foremanRushBaseDuration), multiplier: Int(Phase3Catalog.foremanRushMultiplier)
                ))
            case "crate":
                self.showCelebration(.supplyCrateOpened(bucks: 1_500))
            case "store":
                let result = self.gameModel.buyHelper(id: "crane")
                self.showCelebration(.yardPurchase(message: result.message, success: result.success, kind: .helper(id: "crane")))
            case "welcome":
                let summary = OfflineProgressSummary(
                    secondsAway: 7_200, cappedSeconds: 7_200, nailsEarned: 48_000,
                    builderBucksEarned: 12_000, jobsCompleted: 1, completedJobNames: ["Build a Picnic Table"]
                )
                self.present(WelcomeBackViewController(summary: summary), animated: false)
            case "house":
                CelebrationPresenter.presentFlourish(.houseFinished(built: 1), in: self.view)
            default:
                // "job" shows the picnic table; any catalog job id shows that build.
                let job = GameCatalog.jobs.first { $0.id == (kind == "job" ? "picnic" : kind) } ?? GameCatalog.jobs[0]
                guard let item = JobCompletionBannerItem.from(jobs: [job], bucks: job.builderBucksReward) else { return }
                self.jobBannerView = CelebrationPresenter.presentBanner(.jobComplete(item), in: self.messageLayer, below: nil, under: self.foremanRushLabel.bottomAnchor)
            }
        }
    }

    // MARK: - Setup Methods (Original + New)

    // Original Setup Methods (Keep these as they are)
    func setupView() {
        // A view of its own behind the controls. SceneKit makes any layout of an SCNView wait for the frame
        // being drawn, so with the controls inside it, changing one label could freeze every button.
        view.backgroundColor = ConstructionTheme.sawdust
        scnView = SCNView(frame: view.bounds)
        scnView.accessibilityElementsHidden = true
        scnView.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(scnView, at: 0)
        NSLayoutConstraint.activate([
            scnView.topAnchor.constraint(equalTo: view.topAnchor),
            scnView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scnView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scnView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        scnView.showsStatistics = false
        scnView.backgroundColor = ConstructionTheme.sawdust
        scnView.allowsCameraControl = false
        scnView.isUserInteractionEnabled = true
    }

    func setupMessageLayer() {
        messageLayer.isUserInteractionEnabled = false
        messageLayer.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(messageLayer)
        NSLayoutConstraint.activate([
            messageLayer.topAnchor.constraint(equalTo: view.topAnchor),
            messageLayer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            messageLayer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            messageLayer.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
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
        scnScene.background.contents = DesignArt.sceneBackdrop(PlayerFeedbackPreferences.wallColor)
        // On screen, the scene is handed over in `startBoard`.
        if isStill { scnView.scene = scnScene }
    }

    private func coverBoard() {
        let cover = UIImageView(image: DesignArt.sceneBackdrop(PlayerFeedbackPreferences.wallColor))
        cover.contentMode = .scaleToFill
        cover.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(cover, aboveSubview: scnView)
        NSLayoutConstraint.activate([
            cover.topAnchor.constraint(equalTo: view.topAnchor),
            cover.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            cover.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            cover.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        boardCover = cover
    }

    /// Nothing can draw before this, so building the screen never waits for SceneKit.
    /// From here the scene is left alone until it has drawn.
    private func startBoard() {
        guard boardPhase == .building, boardCover != nil else { return }
        // Drawn once behind the cover, so the first real tap doesn't wait for sawdust.
        addSawdust()
        // TEMPORARY comparison. A: gate. B: attach before the view is in the window. E: first frame off screen.
        let way = ProcessInfo.processInfo.environment["BOARD_START"] ?? "O"
        StallMeter.note("start \(way)")
        stallMeter = StallMeter()
        let slow = DemoScreenshotSeed.hasSlowFirstFrame
        func pause(until text: String) {
            guard slow else { return }
            let end = Date().addingTimeInterval(4)
            while !StallMeter.has(text), Date() < end { Thread.sleep(forTimeInterval: 0.02) }
            StallMeter.note("main went on, \(text): \(StallMeter.has(text))")
        }
        let watcher = FirstFrameWatcher { [weak self] in self?.boardDidWarmUp() }
        firstFrameWatcher = watcher
        scnView.delegate = watcher
        scnView.rendersContinuously = true
        boardPhase = .warming
        SCNTransaction.flush()

        func attach() {
            if way.contains("B") {
                scnView.removeFromSuperview()
                scnView.scene = scnScene
                SCNTransaction.flush()
                view.insertSubview(scnView, at: 0)
                NSLayoutConstraint.activate([
                    scnView.topAnchor.constraint(equalTo: view.topAnchor),
                    scnView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                    scnView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
                    scnView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
                ])
                StallMeter.note("inserted")
                pause(until: "frame started")
            } else if way.contains("A") {
                watcher.isGated = true
                scnView.scene = scnScene
                pause(until: "gate entered")
                SCNTransaction.flush()
                StallMeter.note("flushed")
                DispatchQueue.main.async { SCNTransaction.flush(); watcher.gate.signal() }
            } else {
                scnView.scene = scnScene
                StallMeter.note("attached")
                if !way.contains("E") { pause(until: "frame started") }
            }
        }
        guard way.contains("E") else { return attach() }
        let scene: SCNScene = scnScene
        let size = scnView.bounds.size
        let device = scnView.device
        DispatchQueue.global(qos: .userInitiated).async {
            let renderer = SCNRenderer(device: device, options: nil)
            let hold = FirstFrameWatcher {}
            renderer.delegate = hold
            renderer.scene = scene
            _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .none)
            SCNTransaction.flush()
            StallMeter.note("off screen done")
            withExtendedLifetime(hold) {}
            DispatchQueue.main.async {
                watcher.holds = false
                attach()
                SCNTransaction.flush()
                StallMeter.note("attach returned")
            }
        }
    }

    /// The board is on screen, so bring it up to date with whatever was played meanwhile.
    private func boardDidWarmUp() {
        guard boardCover != nil else { return }
        boardPhase = .ready
        #if DEBUG
        stallMeter?.show(in: view)
        #endif
        scnView.delegate = nil
        firstFrameWatcher = nil
        scnView.rendersContinuously = false
        sawdustParticleNode?.removeFromParentNode()
        sawdustParticleNode = nil

        scnScene.isPaused = activeTab != .build
        scnScene.background.contents = DesignArt.sceneBackdrop(PlayerFeedbackPreferences.wallColor)
        applyHammerSide(PlayerFeedbackPreferences.hammerSide)
        applyHammerColors(headColorIndex: equippedHeadColorIndex, handleColorIndex: equippedHandleColorIndex)
        updateNailDepth(animated: false, presentFreshNail: false)
        refreshHUD()

        let cover = boardCover
        boardCover = nil
        UIView.animate(withDuration: 0.25, delay: 0, options: [.allowUserInteraction]) {
            cover?.alpha = 0
        } completion: { _ in
            cover?.removeFromSuperview()
        }
    }

    func setupCamera() {
        let cameraNode = SCNNode()
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.fieldOfView = BoardCamera.fieldOfView
        cameraNode.position = BoardCamera.position
        cameraNode.eulerAngles = SCNVector3(x: BoardCamera.pitch, y: 0, z: 0)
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
        jobLabel = ShellHeaderView.hudLabel(DesignTypography.hudSecondary(), DesignPalette.blueprint)

        jobProgressView = UIProgressView(progressViewStyle: .default)
        DesignChrome.styleProgressBar(jobProgressView)
        jobProgressView.accessibilityLabel = "Job progress"
        jobProgressView.heightAnchor.constraint(equalToConstant: 10).isActive = true
        jobProgressView.layer.cornerRadius = 5

        let stack = UIStackView(arrangedSubviews: [jobLabel, jobProgressView])
        stack.axis = .vertical
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false

        hudCard = UIView()
        DesignChrome.styleCard(hudCard, radius: DesignRadius.card, borderColor: DesignPalette.borderStrong)
        DesignShadow.softPill(on: hudCard.layer)
        hudCard.translatesAutoresizingMaskIntoConstraints = false
        hudCard.addSubview(stack)
        // Information, not a button: taps here fall through to the nail.
        hudCard.isUserInteractionEnabled = false
        hudCard.isAccessibilityElement = true
        messageLayer.addSubview(hudCard)

        // The pile sits behind every control on the Build screen.
        sawdustLayer = SawdustLayerView()
        sawdustLayer.translatesAutoresizingMaskIntoConstraints = false
        view.insertSubview(sawdustLayer, belowSubview: messageLayer)

        let fill = hudCard.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -28)
        fill.priority = .init(999)
        NSLayoutConstraint.activate([
            hudCard.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            hudCard.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            hudCard.widthAnchor.constraint(lessThanOrEqualToConstant: 480),
            fill,
            stack.topAnchor.constraint(equalTo: hudCard.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: hudCard.bottomAnchor, constant: -12),
            stack.leadingAnchor.constraint(equalTo: hudCard.leadingAnchor, constant: 14),
            stack.trailingAnchor.constraint(equalTo: hudCard.trailingAnchor, constant: -14),
            sawdustLayer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sawdustLayer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sawdustLayer.bottomAnchor.constraint(equalTo: tabBar.topAnchor),
            sawdustLayer.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.28)
        ])
    }

    func setupOverlay() {
        overlayView = UIView()
        overlayView.backgroundColor = DesignPalette.scrim
        overlayView.isHidden = true
        overlayView.alpha = 0
        overlayView.translatesAutoresizingMaskIntoConstraints = false
        overlayView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(hideCustomizationScreenWrapper)))
        view.addSubview(overlayView)
        NSLayoutConstraint.activate([
            overlayView.topAnchor.constraint(equalTo: view.topAnchor),
            overlayView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            overlayView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            overlayView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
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
            hammerButton.bottomAnchor.constraint(equalTo: tabBar.topAnchor, constant: -16),
            hammerButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            hammerButton.widthAnchor.constraint(equalToConstant: 230),
            hammerButton.heightAnchor.constraint(equalToConstant: 64)
        ])
    }

    private func placeGoldenNail() {
        view.layoutIfNeeded()
        let spot = JobsiteLayout.goldenNailCenter(
            in: playArea.layoutFrame,
            roll: (.random(in: 0...1), .random(in: 0...1))
        )
        goldenNailX.constant = spot.x
        goldenNailY.constant = spot.y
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
        nextGoalButton.addTarget(self, action: #selector(openNextGoal), for: .touchUpInside)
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
        messageLayer.addSubview(foremanRushLabel)
        view.addLayoutGuide(playArea)

        goldenNailButton = UIButton(type: .custom)
        goldenNailButton.setImage(DesignArt.tile(.goldenNail, size: 62, wash: nil), for: .normal)
        goldenNailButton.backgroundColor = Phase3Chrome.brassLight
        goldenNailButton.layer.cornerRadius = JobsiteLayout.goldenNailSide / 2
        DesignShadow.softPill(on: goldenNailButton.layer)
        goldenNailButton.layer.borderWidth = DesignStroke.soft
        goldenNailButton.layer.borderColor = Phase3Chrome.brassDark.cgColor
        goldenNailButton.isHidden = true
        goldenNailButton.accessibilityIdentifier = "goldenNailButton"
        goldenNailButton.accessibilityLabel = "Golden Nail — tap for Foreman Rush or Builder Bucks"
        goldenNailButton.translatesAutoresizingMaskIntoConstraints = false
        goldenNailButton.addTarget(self, action: #selector(goldenNailTapped), for: .touchUpInside)
        view.addSubview(goldenNailButton)

        goldenNailX = goldenNailButton.centerXAnchor.constraint(equalTo: view.leadingAnchor, constant: 80)
        goldenNailY = goldenNailButton.centerYAnchor.constraint(equalTo: view.topAnchor, constant: 320)
        NSLayoutConstraint.activate([
            nextGoalButton.topAnchor.constraint(equalTo: hudCard.bottomAnchor, constant: 10),
            nextGoalButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            nextGoalButton.leadingAnchor.constraint(greaterThanOrEqualTo: view.leadingAnchor, constant: 24),
            nextGoalButton.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -24),
            nextGoalButton.heightAnchor.constraint(greaterThanOrEqualToConstant: JobsiteLayout.minimumTarget),

            foremanRushLabel.topAnchor.constraint(equalTo: nextGoalButton.bottomAnchor, constant: 6),
            foremanRushLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            foremanRushLabel.widthAnchor.constraint(greaterThanOrEqualToConstant: 120),
            foremanRushLabel.heightAnchor.constraint(equalToConstant: 28),

            playArea.topAnchor.constraint(equalTo: foremanRushLabel.bottomAnchor, constant: 6),
            playArea.bottomAnchor.constraint(equalTo: hammerButton.topAnchor, constant: -12),
            playArea.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            playArea.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),

            goldenNailX,
            goldenNailY,
            goldenNailButton.widthAnchor.constraint(equalToConstant: JobsiteLayout.goldenNailSide),
            goldenNailButton.heightAnchor.constraint(equalToConstant: JobsiteLayout.goldenNailSide),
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
        // Disable free camera control so framing stays consistent (no accidental clip).
        hammerPreviewView.allowsCameraControl = false
        hammerPreviewView.autoenablesDefaultLighting = false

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
        guard boardPhase != .warming, hammerNode != nil, let pivotNode = hammerNode.childNodes.first else { return }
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

        hammerAction()
        autoHammerTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.hammerAction()
        }
    }

    func stopAutoHammering() {
        autoHammerTimer?.invalidate()
        autoHammerTimer = nil
        isAutoHammering = false
        hammerButton.backgroundColor = DesignPalette.warmOrange
    }

    // MARK: - Alerts

    private func showSimpleAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        // Ensure presentation happens on the main thread
        DispatchQueue.main.async {
            self.present(alert, animated: true)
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

        hammerPreviewView.scene = previewScene
        hammerPreviewView.isPlaying = true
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
            self.hammerPreviewView.isPlaying = false
            self.customizationContainerView.isHidden = true
            self.overlayView.isHidden = true // Hide overlay completely

            // Clean up preview node from scene
            self.previewHammerNode?.removeFromParentNode()
            self.previewHammerNode = nil // Release the node
            self.previewHammerHeadNode = nil
            self.previewHammerHandleNode = nil

            self.hammerButton.isUserInteractionEnabled = true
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
                message: "That paint comes in a color pack. Pick an owned color, or unlock it under Supplies in the Store."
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
        guard boardPhase != .warming else { return }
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
        if bucks > 0 { creditCrate(bucks, transactionID: txID) }
    }

    /// Paid Builder Bucks always go to the live save, even from inside the Practice Workshop.
    private func creditCrate(_ bucks: Int, transactionID: String?) {
        guard GamePersistence.channel == .live else {
            GamePersistence.creditLiveSave(builderBucks: bucks, transactionID: transactionID)
            return
        }
        _ = gameModel.creditBuilderBucks(bucks, transactionID: transactionID)
        refreshHUD()
        persistGame()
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
        customizeSaveButton?.setTitle(canSave ? "Save & Close" : "Unlock in Store to Save", for: .normal)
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
        if jobsCompleted > 0 {
            HammerFeedbackPlayer.shared.playNailSeated()
        }
        guard boardPhase != .warming, let pivotNode = hammerNode.childNodes.first else { return }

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
    }

    func updateNailDepth(animated: Bool, presentFreshNail: Bool) {
        guard boardPhase != .warming, nailNode != nil, gameModel != nil else { return }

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
        guard stillState == nil else { return }
        let grants = gameModel.grantPendingCosmeticsAndAchievements()
        gameModel.markSaved()
        GamePersistence.save(gameModel.state)
        if GamePersistence.channel == .live {
            gameCenter.reportAchievements(for: gameModel.state)
        }
        if !grants.achievements.isEmpty {
            presentAchievementToasts(grants.achievements)
        }
    }

    func presentAchievementToasts(_ achievements: [AchievementID]) {
        guard let first = achievements.first else { return }
        presentSubtleToast(title: "Craftsmanship Mark", body: first.title)
    }

    /// Toasts only show on the Build screen, where they have room. Elsewhere they wait.
    func presentSubtleToast(title: String, body: String) {
        guard !isJobsiteCovered else {
            pendingToast = (title, body)
            return
        }
        showCelebration(title == "Craftsmanship Mark" ? .craftsmanshipMark(title: body) : .subtleInfo(title: title, body: body))
    }

    private func showPendingToast() {
        guard let toast = pendingToast, !isJobsiteCovered else { return }
        pendingToast = nil
        presentSubtleToast(title: toast.title, body: toast.body)
    }

    func syncProEntitlement() {
        guard storeManager != nil, gameModel != nil, stillState == nil else { return }
        gameModel.setProHammer(storeManager.hasProHammer)
    }

    func refreshHUD() {
        guard nextGoalButton != nil else { return }
        let state = gameModel.state
        let bucksLabel = header.bucksLabel
        let rateLabel = header.rateLabel
        bucksLabel.text = ShortNumberFormatter.wallet(state.builderBucks)
        bucksLabel.accessibilityLabel = "\(ShortNumberFormatter.spoken(state.builderBucks)) Builder Bucks"
        rateLabel.text = "\(ShortNumberFormatter.string(gameModel.nailsPerSecond)) nails/s · \(ShortNumberFormatter.string(gameModel.nailsPerHit)) per hit"
        rateLabel.accessibilityLabel = "\(ShortNumberFormatter.spoken(GameNumber.int(gameModel.nailsPerSecond))) nails per second, \(ShortNumberFormatter.spoken(gameModel.nailsPerHit)) per hit"

        if let job = gameModel.currentJob {
            let count = ShortNumberFormatter.progress(
                current: state.currentJobProgress,
                total: job.nailsRequired
            )
            jobLabel.text = "\(job.name) · \(count)"
            hudCard.accessibilityLabel = "\(job.name), \(count) nails"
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
        syncBoardWoodSpeciesIfNeeded()
        syncWorkshopHelpers()
    }

    func refreshNextGoalCue() {
        guard nextGoalButton != nil else { return }
        let cue = NextGoalAdvisor.cue(for: gameModel)
        let title: String
        switch cue.kind {
        case .handle(let name, _), .helper(let name, _), .upgrade(let name, _):
            // No progress means the player can get it now.
            if cue.progress == nil {
                title = NextGoalAdvisor.isNudge(cue) ? "New: \(name)" : "Ready: \(name)"
            } else {
                title = "Next: \(name) · \(ShortNumberFormatter.string(cue.shortfall)) to go"
            }
        case .house:
            title = "Ready: Next house"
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
        nextGoalButton.accessibilityLabel = "Next goal: \(cue.title). \(cue.detail)."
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
        goldenNailButton.isHidden = !hasNail || activeTab != .build
        // Wait for layout, or the random spot is worked out from an empty screen.
        if view.window != nil, gameModel.activeEvents.activeNail != placedNail {
            placedNail = gameModel.activeEvents.activeNail
            if hasNail {
                placeGoldenNail()
                UIAccessibility.post(notification: .announcement, argument: "A Golden Nail appeared")
            }
        }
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
        // Below the goal button and Rush pill, in the layer that never takes touches.
        // One message at a time: a new one takes the place of a finished-job banner.
        if jobBannerView != nil {
            jobBannerHideWorkItem?.cancel()
            dismissJobCompletionBanner()
        }
        CelebrationPresenter.show(content, in: messageLayer) {
            $0.topAnchor.constraint(equalTo: foremanRushLabel.bottomAnchor, constant: 6)
        }
    }

    func syncBoardWoodSpeciesIfNeeded() {
        guard boardPhase != .warming, boardNode != nil, gameModel != nil else { return }
        let species = gameModel.displayWoodSpecies
        if appliedWoodSpecies != species {
            boardNode.geometry?.materials = MapleWoodStyle.boxMaterials(for: species)
            appliedWoodSpecies = species
        }
        syncNailFinishIfNeeded()
    }

    func syncNailFinishIfNeeded() {
        guard boardPhase != .warming, nailNode != nil, gameModel != nil else { return }
        let finish = EarnableCosmeticCatalog.nailFinish(id: gameModel.state.equippedNailFinishID)
        guard appliedNailFinishID != finish.id else { return }
        for child in nailNode.childNodes {
            child.geometry?.firstMaterial?.diffuse.contents = finish.color
        }
        appliedNailFinishID = finish.id
    }

    func syncWorkshopHelpers() {
        guard boardPhase != .warming, scnScene != nil, gameModel != nil else { return }
        HelperWorkshopNodes.sync(in: scnScene, helperCounts: gameModel.state.helperCounts)
        let needed = gameModel.currentJob?.nailsRequired ?? 0
        JobsiteProject.sync(in: scnScene, progress: Double(gameModel.state.currentJobProgress) / Double(max(1, needed)))
    }

    /// Who on the crew changes task next.
    private var workerShift = WorkerShift()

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
        showPendingToast()
        presentReturnSurfacesIfNeeded()

        let wasRushing = gameModel.activeEvents.foremanRush != nil
        gameModel.pruneActiveEvents(now: now)
        // A nail spawned behind another screen would expire unseen, so wait for a clear board.
        if !isJobsiteCovered {
            gameModel.updateActiveEvents(now: now)
        }
        // Expiry must clear the HUD even when no helpers are producing nails.
        refreshGoldenNailHUD()
        refreshForemanRushHUD(now: now)
        if wasRushing, gameModel.activeEvents.foremanRush == nil {
            refreshHUD()
        }

        if boardPhase == .ready, activeTab == .build, !UIAccessibility.isReduceMotionEnabled {
            workerShift.tick(in: scnScene, now: now)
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
            }
            if reportsToGameCenter {
                gameCenter.submitScore(gameModel.state.totalNailsHammered)
            }
        }
        refreshPage()
    }

    @objc func appDidEnterBackground() {
        persistGame()
        if reportsToGameCenter {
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
        queueShiftReport(offline)
        presentReturnSurfacesIfNeeded()
        adoptiCloudGameIfAhead()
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

    func openAbout() {
        let about = SettingsViewController()
        about.sections = [.about]
        about.screenTitle = "About Hammer!"
        presentJobsiteSheet(UINavigationController(rootViewController: about))
    }

    func openVersionHistory() {
        presentJobsiteSheet(UINavigationController(rootViewController: VersionHistory.makeScreen()))
    }

    func openStats() {
        presentJobsiteSheet(UINavigationController(rootViewController: StatsViewController(host: self)))
    }

    func openCustomize() {
        updateAvailableColors()
        presentCustomizationScreen()
    }

    /// The goal button goes wherever its goal can be bought.
    @objc func openNextGoal() {
        switch ProgressionReveal.destination(for: NextGoalAdvisor.cue(for: gameModel).kind) {
        case .store(let section): openStore(section)
        case .houses: select(.houses)
        }
    }

    /// Finishes the house, then celebrates over a clean board with the new crew on it.
    func startNextHouse() {
        guard gameModel.startNextHouse() != nil else { return }
        select(.build)
        updateNailDepth(animated: false, presentFreshNail: true)
        gameDidChange()
        CelebrationPresenter.presentFlourish(.houseFinished(built: gameModel.state.housesBuilt), in: view)
    }

    /// Arrives on a background thread.
    @objc func iCloudDidChange() {
        DispatchQueue.main.async { [weak self] in self?.adoptiCloudGameIfAhead() }
    }

    /// Another device got further, so take its progress without interrupting play for anything less.
    private func adoptiCloudGameIfAhead() {
        guard !isStill, !DemoScreenshotSeed.isLiveBoard,
              GamePersistence.iCloudIsAhead(of: gameModel.state) else { return }
        performiCloudSync(showToast: false)
        syncProEntitlement()
        refreshPage()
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

    func shareProgress(from source: UIView) {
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
        let caption = "I've driven \(ShortNumberFormatter.words(gameModel.state.totalNailsHammered)) nails in Hammer! — here's my Workshop Build Card!"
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
            pop.sourceView = source
            pop.sourceRect = source.bounds
            pop.permittedArrowDirections = [.up, .down]
        }
        present(activity, animated: true)
    }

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
        stopAutoHammering()
        present(nav, animated: true)
    }

    func restoreJobsiteChrome() {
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
        // Wait for the current toast to clear. The idle tick tries again.
        guard !messageLayer.subviews.contains(where: { $0.accessibilityIdentifier == CelebrationPresenter.toastID }) else { return }
        guard let item = jobBannerQueue.dequeueIfIdle() else { return }
        presentJobCompletionBanner(item)
    }

    /// Customize is an in-view panel, so `presentedViewController` alone misses it.
    private var isScreenCovered: Bool {
        presentedViewController != nil || !customizationContainerView.isHidden
    }

    /// True when the Build screen can't be seen, including behind another tab.
    private var isJobsiteCovered: Bool {
        isScreenCovered || activeTab != .build
    }

    private func presentJobCompletionBanner(_ item: JobCompletionBannerItem) {
        jobBannerHideWorkItem?.cancel()
        jobBannerView?.removeFromSuperview()

        let content = CelebrationContent.jobComplete(item)
        let banner = CelebrationPresenter.presentBanner(
            content,
            in: messageLayer,
            below: nil,
            under: foremanRushLabel.bottomAnchor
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

    func showFloatingNailGain(amount: Int) {
        guard amount > 0, floatingFeedbackContainer != nil else { return }
        let reduceMotion = UIAccessibility.isReduceMotionEnabled

        let label = UILabel()
        label.text = "+\(ShortNumberFormatter.string(amount))"
        label.font = DesignTypography.roundedFixed(size: 22, weight: .heavy)
        let onDarkWall = PlayerFeedbackPreferences.wallColor == .midnight
        label.textColor = onDarkWall ? DesignPalette.cream : DesignPalette.walnut
        label.textAlignment = .center
        label.sizeToFit()
        label.layer.shadowColor = DesignPalette.card.cgColor
        label.layer.shadowOpacity = 0.9
        label.layer.shadowRadius = 2
        label.layer.shadowOffset = .zero

        let anchor = projectedNailScreenPoint()
        // A little sideways scatter keeps fast taps readable.
        label.center = CGPoint(x: anchor.x + (reduceMotion ? 0 : .random(in: -34...34)), y: anchor.y - 24)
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
        let progress = NailProgressDepth.progress(
            currentJobProgress: gameModel.state.currentJobProgress,
            nailsRequired: gameModel.currentJob?.nailsRequired,
            isAllJobsComplete: gameModel.isAllJobsComplete,
            totalNailsHammered: gameModel.state.totalNailsHammered,
            cycleNails: postCampaignCycleNails
        )
        return BoardCamera.screenPoint(worldY: NailProgressDepth.worldY(progress: progress), in: view.bounds.size)
    }

    func emitSawdustBurst() {
        guard boardPhase == .ready, !UIAccessibility.isReduceMotionEnabled else { return }
        let node = addSawdust()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak node] in
            node?.removeFromParentNode()
        }
    }

    @discardableResult
    private func addSawdust() -> SCNNode {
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
        node.position = SCNVector3(0, nailNode.position.y - 0.15, 0)
        node.addParticleSystem(dust)
        scnScene.rootNode.addChildNode(node)
        sawdustParticleNode = node
        return node
    }

    @objc func handleSceneTap(_ gesture: UITapGestureRecognizer) {
        guard gesture.state == .ended else { return }
        guard !isAutoHammering else { return }
        guard customizationContainerView == nil || customizationContainerView.isHidden else { return }
        guard activeTab == .build else { return }

        hammerAction()
    }

    private func queueShiftReport(_ summary: OfflineProgressSummary?) {
        guard let summary, summary.nailsEarned > 0, summary.secondsAway >= WelcomeBackViewController.minimumSecondsAway else { return }
        pendingOfflineSummary = pendingOfflineSummary?.merged(with: summary) ?? summary
    }

    /// The shift report. Runs from the idle tick too, so it waits for covering screens to close.
    private func presentReturnSurfacesIfNeeded() {
        if isStill { return }
        guard view.window != nil, !isScreenCovered else { return }
        if let summary = pendingOfflineSummary {
            pendingOfflineSummary = nil
            let welcome = WelcomeBackViewController(summary: summary)
            welcome.delegate = self
            present(welcome, animated: true)
        }
    }

    deinit {
        // Views may never have loaded, so stop the timer without touching the button.
        autoHammerTimer?.invalidate()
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

extension GameViewController: WelcomeBackViewControllerDelegate {
    func welcomeBackDidDismiss() {
        presentReturnSurfacesIfNeeded()
    }

    func welcomeBackDidRequestStore() {
        openStore(.crew)
    }
}

extension GameViewController: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        // The whole play area hammers. Anything on top of the scene keeps its own touches;
        // the message layer has none to keep.
        touch.view === scnView && activeTab == .build
    }
}
