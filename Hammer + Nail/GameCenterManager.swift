//
//  GameCenterManager.swift
//  Hammer + Nail
//
//  Shared Game Center auth, score submission, and leaderboard presentation.
//  Leaderboard ranks lifetime nails hammered (same metric described in the privacy policy).
//
//  Best practice: never present GKGameCenterViewController while the local player is
//  unauthenticated — modern iOS often shows a blank blurred sheet with a letter avatar.
//

import GameKit
import UIKit

enum GameCenterAuthStatus: Equatable {
    case authenticated(displayName: String)
    case notAuthenticated
    case unavailable(message: String)

    var isReady: Bool {
        if case .authenticated = self { return true }
        return false
    }

    /// Primary Settings control title.
    var settingsActionTitle: String {
        switch self {
        case .authenticated(let name):
            return "Signed in as \(name)"
        case .notAuthenticated, .unavailable:
            return "Sign in to Game Center"
        }
    }

    /// Short status line under the Game Center control.
    var settingsStatusDetail: String {
        switch self {
        case .authenticated:
            return "Scores sync to the Hammer! leaderboard (total nails hammered)."
        case .notAuthenticated:
            return "Sign in to submit scores and view the global leaderboard."
        case .unavailable(let message):
            return message
        }
    }
}

/// Pure helpers for Settings copy, score throttling, and presentation routing — unit-tested without GameKit.
enum GameCenterPresentation {
    static let leaderboardID = "com.app.Hammer_Nail.highscores"
    static let minimumScoreSubmitInterval: TimeInterval = 5
    /// Achievement vendor ID prefix — keep in sync with `AchievementID.gameCenterID`.
    static let achievementIDPrefix = "com.app.Hammer_Nail.achievement."

    static func authStatus(
        isAuthenticated: Bool,
        displayName: String,
        lastErrorDescription: String?
    ) -> GameCenterAuthStatus {
        if isAuthenticated {
            let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            return .authenticated(displayName: name.isEmpty ? "Game Center Player" : name)
        }
        if let lastErrorDescription, !lastErrorDescription.isEmpty {
            return .unavailable(message: lastErrorDescription)
        }
        return .notAuthenticated
    }

    /// Whether another score submission should go out now.
    static func shouldSubmitScore(
        now: Date,
        lastSubmitDate: Date?,
        force: Bool,
        minimumInterval: TimeInterval = minimumScoreSubmitInterval
    ) -> Bool {
        if force { return true }
        guard let lastSubmitDate else { return true }
        return now.timeIntervalSince(lastSubmitDate) >= minimumInterval
    }

    /// What Settings should do when the player taps Sign in while signed out.
    enum SignedOutSignInAction: Equatable {
        case showGuidanceAndRetryAuth
    }

    static func signedOutSignInAction(isAuthenticated: Bool) -> SignedOutSignInAction? {
        isAuthenticated ? nil : .showGuidanceAndRetryAuth
    }

    /// After a user taps Sign In, decide what to show once GameKit finishes an auth callback.
    enum UserSignInOutcome: Equatable {
        /// Present the view controller GameKit handed us (Apple’s Game Center login UI).
        case presentAuthViewController
        /// Already signed in — open the leaderboard.
        case presentLeaderboard
        /// GameKit gave no login sheet. Prefer guidance that was already shown on tap; no second alert.
        case relyOnExistingGuidance
    }

    static func userSignInOutcome(
        providedAuthViewController: Bool,
        isAuthenticated: Bool
    ) -> UserSignInOutcome {
        if providedAuthViewController {
            return .presentAuthViewController
        }
        if isAuthenticated {
            return .presentLeaderboard
        }
        return .relyOnExistingGuidance
    }

    /// Decides whether it is safe to present Apple’s Game Center dashboard / leaderboard UI.
    /// Presenting `GKGameCenterViewController` while signed out yields the blank “U” overlay.
    enum DashboardPresentationDecision: Equatable {
        case presentLeaderboard
        case presentCachedAuthViewController
        case showSignInGuidance
    }

    static func dashboardPresentationDecision(
        isAuthenticated: Bool,
        hasCachedAuthViewController: Bool
    ) -> DashboardPresentationDecision {
        if isAuthenticated {
            return .presentLeaderboard
        }
        if hasCachedAuthViewController {
            return .presentCachedAuthViewController
        }
        return .showSignInGuidance
    }

    /// Leaderboard menu entry while signed out.
    enum LeaderboardRequestPlan: Equatable {
        case presentLeaderboard
        case promptSignInThenLeaderboard
    }

    static func leaderboardRequestPlan(isAuthenticated: Bool) -> LeaderboardRequestPlan {
        isAuthenticated ? .presentLeaderboard : .promptSignInThenLeaderboard
    }
}

final class GameCenterManager: NSObject, GKGameCenterControllerDelegate {
    static let shared = GameCenterManager()

    private let localPlayer = GKLocalPlayer.local
    private weak var hostViewController: UIViewController?
    /// GameKit’s login sheet from `authenticateHandler` — only valid presentation while signed out.
    private var cachedAuthViewController: UIViewController?
    private var lastSubmittedScore: Int?
    private var lastSubmitDate: Date?
    private var lastErrorDescription: String?
    private var isAuthenticating = false
    private var showLeaderboardAfterAuth = false
    private var pendingScoreToFlush: Int?
    /// Achievement progress waiting for Game Center auth / connectivity.
    private var pendingAchievementReports: [String: Double] = [:]
    /// When true, a Settings / menu tap is driving auth.
    private var userInitiatedSignIn = false
    /// True once this user-initiated attempt already presented GameKit’s auth view controller.
    private var didPresentAuthViewController = false

    private(set) var status: GameCenterAuthStatus = .notAuthenticated {
        didSet {
            guard status != oldValue else { return }
            NotificationCenter.default.post(name: .gameCenterAuthStatusDidChange, object: self)
            if status.isReady, showLeaderboardAfterAuth {
                showLeaderboardAfterAuth = false
                if let presenter = topPresenter() {
                    presentLeaderboard(from: presenter)
                }
            } else if !status.isReady, !isAuthenticating {
                showLeaderboardAfterAuth = false
            }
        }
    }

    var isEnabled: Bool { status.isReady }

    /// Call once from the main game screen so auth / leaderboard sheets have a presenter.
    func configure(hostViewController: UIViewController) {
        self.hostViewController = hostViewController
    }

    /// Silent / launch authentication. Prefer `signIn(from:)` for user taps so a no-op cannot happen.
    func authenticate(from presenter: UIViewController? = nil) {
        authenticate(from: presenter, userInitiated: false)
    }

    private func authenticate(from presenter: UIViewController?, userInitiated: Bool) {
        if let presenter {
            hostViewController = presenter
        }
        isAuthenticating = true
        userInitiatedSignIn = userInitiated
        didPresentAuthViewController = false
        if !userInitiated {
            lastErrorDescription = nil
        }

        localPlayer.authenticateHandler = { [weak self] viewController, error in
            guard let self else { return }

            DispatchQueue.main.async {
                let wasUserInitiated = self.userInitiatedSignIn
                let alreadyShowedAuthSheet = self.didPresentAuthViewController

                if let viewController {
                    self.cachedAuthViewController = viewController
                    self.didPresentAuthViewController = true
                    self.presentAuthViewController(viewController)
                    // GameKit may call again after the sheet dismisses; wait for that to settle status.
                    return
                }

                self.isAuthenticating = false
                self.userInitiatedSignIn = false
                self.didPresentAuthViewController = false

                if self.localPlayer.isAuthenticated {
                    self.cachedAuthViewController = nil
                    self.lastErrorDescription = nil
                } else if let error {
                    self.lastErrorDescription = Self.userFacingMessage(for: error)
                } else {
                    self.lastErrorDescription = "Game Center is not signed in on this device."
                }

                self.refreshStatus()

                if !self.isEnabled {
                    self.showLeaderboardAfterAuth = false
                }

                if self.isEnabled, let score = self.pendingScoreToFlush {
                    self.submitScore(score, force: true)
                }
                if self.isEnabled {
                    self.flushPendingAchievements()
                }

                guard wasUserInitiated else { return }

                // Prefer Apple’s login sheet if it was shown; otherwise guidance was already
                // presented synchronously from `signIn(from:)` — don’t stack a second alert.
                if alreadyShowedAuthSheet, self.isEnabled, self.showLeaderboardAfterAuth {
                    self.showLeaderboardAfterAuth = false
                    if let host = presenter ?? self.hostViewController {
                        self.presentLeaderboard(from: host)
                    }
                } else if self.isEnabled, self.showLeaderboardAfterAuth {
                    self.showLeaderboardAfterAuth = false
                    if let host = presenter ?? self.hostViewController {
                        self.presentLeaderboard(from: host)
                    }
                }
            }
        }
    }

    func refreshStatus() {
        status = GameCenterPresentation.authStatus(
            isAuthenticated: localPlayer.isAuthenticated,
            displayName: localPlayer.displayName,
            lastErrorDescription: lastErrorDescription
        )
    }

    /// Reports achievement progress from the current game state. Safe when Game Center is offline.
    func reportAchievements(for state: GameState) {
        let progressList = AchievementID.gameCenterIDs.map { AchievementEvaluator.evaluate($0, state: state) }
        for progress in progressList {
            let percent = progress.isComplete ? 100.0 : progress.percentComplete
            queueAchievement(id: progress.id.gameCenterID, percentComplete: percent)
        }
        guard isEnabled else { return }
        flushPendingAchievements()
    }

    /// Queues a single achievement percent (0...100). Never crashes if Game Center is unavailable.
    func queueAchievement(id: String, percentComplete: Double) {
        let clamped = min(100, max(0, percentComplete))
        let previous = pendingAchievementReports[id] ?? 0
        pendingAchievementReports[id] = max(previous, clamped)
    }

    private func flushPendingAchievements() {
        guard isEnabled, !pendingAchievementReports.isEmpty else { return }
        let snapshot = pendingAchievementReports
        pendingAchievementReports.removeAll()

        let achievements: [GKAchievement] = snapshot.map { id, percent in
            let achievement = GKAchievement(identifier: id)
            achievement.percentComplete = percent
            achievement.showsCompletionBanner = percent >= 100
            return achievement
        }

        GKAchievement.report(achievements) { [weak self] error in
            if let error {
                print("Error reporting achievements: \(error.localizedDescription)")
                // Re-queue so a later sign-in / sync can retry.
                DispatchQueue.main.async {
                    for achievement in achievements {
                        self?.queueAchievement(
                            id: achievement.identifier,
                            percentComplete: achievement.percentComplete
                        )
                    }
                }
            }
        }
    }

    /// Submits lifetime nails hammered. Throttled unless `force` is true (e.g. entering background).
    func submitScore(_ score: Int, force: Bool = false, now: Date = Date()) {
        guard score >= 0 else { return }

        guard isEnabled else {
            pendingScoreToFlush = score
            return
        }

        guard GameCenterPresentation.shouldSubmitScore(
            now: now,
            lastSubmitDate: lastSubmitDate,
            force: force
        ) else {
            pendingScoreToFlush = score
            return
        }

        if let lastSubmittedScore, score == lastSubmittedScore, !force {
            return
        }

        pendingScoreToFlush = nil
        lastSubmitDate = now
        lastSubmittedScore = score

        GKLeaderboard.submitScore(
            score,
            context: 0,
            player: localPlayer,
            leaderboardIDs: [GameCenterPresentation.leaderboardID]
        ) { error in
            if let error {
                print("Error submitting score: \(error.localizedDescription)")
            } else {
                print("Score \(score) submitted to \(GameCenterPresentation.leaderboardID).")
            }
        }
    }

    /// Shows the high-scores leaderboard, prompting for sign-in when needed.
    func showLeaderboard(from presenter: UIViewController) {
        hostViewController = presenter
        refreshStatus()

        switch GameCenterPresentation.leaderboardRequestPlan(isAuthenticated: isEnabled) {
        case .presentLeaderboard:
            presentLeaderboard(from: presenter)
        case .promptSignInThenLeaderboard:
            promptSignInThenShowLeaderboard(from: presenter)
        }
    }

    /// Settings entry when the player taps the Game Center control.
    /// Always produces visible UI when signed out. Never presents a Game Center dashboard
    /// while unauthenticated (that produces the blank “U” overlay on modern iOS).
    func signIn(from presenter: UIViewController) {
        hostViewController = presenter
        refreshStatus()

        if isEnabled {
            presentLeaderboard(from: presenter)
            return
        }

        let decision = GameCenterPresentation.dashboardPresentationDecision(
            isAuthenticated: false,
            hasCachedAuthViewController: cachedAuthViewController != nil
        )

        switch decision {
        case .presentLeaderboard:
            presentLeaderboard(from: presenter)
        case .presentCachedAuthViewController:
            if let authVC = cachedAuthViewController {
                presentAuthViewController(authVC)
            } else {
                presentGameCenterSignInGuidance(from: presenter)
            }
            authenticate(from: presenter, userInitiated: true)
        case .showSignInGuidance:
            presentGameCenterSignInGuidance(from: presenter)
            authenticate(from: presenter, userInitiated: true)
        }
    }

    func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true) { [weak self] in
            self?.refreshStatus()
            NotificationCenter.default.post(name: .gameCenterAuthStatusDidChange, object: self)
        }
    }

    // MARK: - Private

    /// Honest sign-in path — no `GKGameCenterViewController` until authenticated.
    private func presentGameCenterSignInGuidance(from presenter: UIViewController) {
        let alert = UIAlertController(
            title: "Sign in to Game Center",
            message: """
            Game Center isn’t signed in yet.

            Tap Open Settings to sign in under iOS Settings → Game Center, then return here and open the Leaderboard again.

            If Apple shows a Game Center sign-in sheet, we’ll present it automatically.

            Restore Purchases is only for shop items — it does not sign you into Game Center.
            """,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Not Now", style: .cancel))
        alert.addAction(UIAlertAction(title: "Open Settings", style: .default) { _ in
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        })

        presentAlertReplacingExisting(alert, from: presenter)
    }

    private func promptSignInThenShowLeaderboard(from presenter: UIViewController) {
        let alert = UIAlertController(
            title: "Game Center",
            message: "Sign in to Game Center to view the Hammer! leaderboard and submit your nail count.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Not Now", style: .cancel))
        alert.addAction(UIAlertAction(title: "Sign In", style: .default) { [weak self] _ in
            guard let self else { return }
            self.showLeaderboardAfterAuth = true
            // Wait for this alert to finish dismissing so we never stack Game Center UI on it.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                self.signIn(from: presenter)
            }
        })
        presentAlertReplacingExisting(alert, from: presenter)
    }

    /// Only call when `localPlayer.isAuthenticated` — otherwise GameKit shows a blank sheet.
    private func presentLeaderboard(from presenter: UIViewController) {
        guard localPlayer.isAuthenticated else {
            promptSignInThenShowLeaderboard(from: presenter)
            return
        }

        let gcVC = GKGameCenterViewController(
            leaderboardID: GameCenterPresentation.leaderboardID,
            playerScope: .global,
            timeScope: .allTime
        )
        gcVC.gameCenterDelegate = self
        presentGameCenterUI(gcVC, from: presenter)
    }

    private func presentAuthViewController(_ viewController: UIViewController) {
        guard let host = topPresenter() else {
            isAuthenticating = false
            userInitiatedSignIn = false
            refreshStatus()
            return
        }

        if host === viewController || host.presentedViewController === viewController {
            return
        }

        // Dismiss guidance alerts / menus so Apple’s login sheet is the only modal.
        if let existing = host.presentedViewController {
            if existing === viewController { return }
            existing.dismiss(animated: true) {
                host.present(viewController, animated: true)
            }
        } else {
            host.present(viewController, animated: true)
        }
    }

    private func presentGameCenterUI(_ viewController: UIViewController, from presenter: UIViewController) {
        let host = topPresenter(startingFrom: presenter) ?? presenter
        if let existing = host.presentedViewController {
            // Never present GC over an alert — that yields the blurred stacked screenshot.
            existing.dismiss(animated: true) { [weak self] in
                self?.presentGameCenterUI(viewController, from: presenter)
            }
            return
        }
        host.present(viewController, animated: true)
    }

    private func presentAlertReplacingExisting(_ alert: UIAlertController, from presenter: UIViewController) {
        let host = topPresenter(startingFrom: presenter) ?? presenter
        if let existing = host.presentedViewController {
            existing.dismiss(animated: false) {
                host.present(alert, animated: true)
            }
        } else {
            host.present(alert, animated: true)
        }
    }

    private func topPresenter(startingFrom root: UIViewController? = nil) -> UIViewController? {
        guard var top = root ?? hostViewController else { return nil }
        while let presented = top.presentedViewController {
            top = presented
        }
        return top
    }

    private static func userFacingMessage(for error: Error) -> String {
        let nsError = error as NSError
        if nsError.domain == GKErrorDomain {
            switch nsError.code {
            case GKError.Code.cancelled.rawValue:
                return "Sign-in was cancelled. Tap Sign in to Game Center to try again."
            case GKError.Code.notAuthenticated.rawValue:
                return "Game Center is not signed in on this device."
            case GKError.Code.communicationsFailure.rawValue:
                return "Could not reach Game Center. Check your connection and try again."
            default:
                break
            }
        }
        return "Game Center is unavailable right now. Tap Sign in to Game Center to try again."
    }
}

extension Notification.Name {
    static let gameCenterAuthStatusDidChange = Notification.Name("GameCenterAuthStatusDidChange")
}
