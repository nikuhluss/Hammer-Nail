//
//  GameCenterManager.swift
//  Hammer + Nail
//
//  Shared Game Center auth, score submission, and leaderboard presentation.
//  Leaderboard ranks lifetime nails hammered (same metric described in the privacy policy).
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
            return "Scores sync to the Hammer + Nail leaderboard (total nails hammered)."
        case .notAuthenticated:
            return "Sign in to submit scores and view the global leaderboard."
        case .unavailable(let message):
            return message
        }
    }
}

/// Pure helpers for Settings copy, score throttling, and sign-in routing — unit-tested without GameKit.
enum GameCenterPresentation {
    static let leaderboardID = "com.app.Hammer---Nail.highscores"
    static let minimumScoreSubmitInterval: TimeInterval = 5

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
    /// GameKit often will not re-invoke `authenticateHandler` after a prior silent failure,
    /// so the tap must show guidance immediately rather than waiting on a callback.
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
}

final class GameCenterManager: NSObject, GKGameCenterControllerDelegate {
    static let shared = GameCenterManager()

    private let localPlayer = GKLocalPlayer.local
    private weak var hostViewController: UIViewController?
    private var lastSubmittedScore: Int?
    private var lastSubmitDate: Date?
    private var lastErrorDescription: String?
    private var isAuthenticating = false
    private var showLeaderboardAfterAuth = false
    private var pendingScoreToFlush: Int?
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
                    self.didPresentAuthViewController = true
                    self.presentAuthViewController(viewController)
                    // GameKit may call again after the sheet dismisses; wait for that to settle status.
                    return
                }

                self.isAuthenticating = false
                self.userInitiatedSignIn = false
                self.didPresentAuthViewController = false

                if let error {
                    self.lastErrorDescription = Self.userFacingMessage(for: error)
                } else if !self.localPlayer.isAuthenticated {
                    self.lastErrorDescription = "Game Center is not signed in on this device."
                } else {
                    self.lastErrorDescription = nil
                }

                self.refreshStatus()

                if !self.isEnabled {
                    self.showLeaderboardAfterAuth = false
                }

                if self.isEnabled, let score = self.pendingScoreToFlush {
                    self.submitScore(score, force: true)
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

        guard isEnabled else {
            promptSignInThenShowLeaderboard(from: presenter)
            return
        }

        presentLeaderboard(from: presenter)
    }

    /// Settings entry when the player taps the Game Center control.
    /// Always produces visible UI when signed out. Do not wait on GameKit re-calling
    /// `authenticateHandler` — after launch auth fails it often never fires again.
    func signIn(from presenter: UIViewController) {
        hostViewController = presenter
        refreshStatus()

        if isEnabled {
            presentLeaderboard(from: presenter)
            return
        }

        // Immediate, visible path (fixes the Settings no-op).
        presentGameCenterSignInSurface(from: presenter)

        // Also retry auth in case GameKit will supply its login view controller this time.
        // If it does, `presentAuthViewController` replaces the guidance alert.
        authenticate(from: presenter, userInitiated: true)
    }

    func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true) { [weak self] in
            self?.refreshStatus()
            NotificationCenter.default.post(name: .gameCenterAuthStatusDidChange, object: self)
        }
    }

    // MARK: - Private

    /// Opens guidance so the player can reach Apple’s Game Center sign-in (separate from Restore Purchases).
    private func presentGameCenterSignInSurface(from presenter: UIViewController) {
        let alert = UIAlertController(
            title: "Sign in to Game Center",
            message: """
            Game Center isn’t signed in yet. Tap Continue to open Apple’s Game Center sign-in. You can also sign in under the iOS Settings app → Game Center, then return here.

            Restore Purchases is only for shop items — it does not sign you into Game Center.
            """,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Not Now", style: .cancel))
        alert.addAction(UIAlertAction(title: "Continue", style: .default) { [weak self] _ in
            // Wait for this alert to finish dismissing before the next presentation.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                self?.continueGameCenterSignIn(from: presenter)
            }
        })
        alert.addAction(UIAlertAction(title: "Open Settings", style: .default) { _ in
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        })

        let host = topPresenter(startingFrom: presenter) ?? presenter
        if host.presentedViewController != nil {
            host.dismiss(animated: false) {
                host.present(alert, animated: true)
            }
        } else {
            host.present(alert, animated: true)
        }
    }

    private func promptSignInThenShowLeaderboard(from presenter: UIViewController) {
        let alert = UIAlertController(
            title: "Game Center",
            message: "Sign in to Game Center to view the Hammer + Nail leaderboard and submit your nail count.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Not Now", style: .cancel))
        alert.addAction(UIAlertAction(title: "Sign In", style: .default) { [weak self] _ in
            guard let self else { return }
            self.showLeaderboardAfterAuth = true
            self.signIn(from: presenter)
        })
        presenter.present(alert, animated: true)
    }

    private func presentLeaderboard(from presenter: UIViewController) {
        let gcVC = GKGameCenterViewController(
            leaderboardID: GameCenterPresentation.leaderboardID,
            playerScope: .global,
            timeScope: .allTime
        )
        gcVC.gameCenterDelegate = self
        topPresenter(startingFrom: presenter)?.present(gcVC, animated: true)
    }

    /// After the guidance alert, open Apple’s Game Center UI; if sign-in never completes, show steps.
    private func continueGameCenterSignIn(from presenter: UIViewController) {
        refreshStatus()
        if localPlayer.isAuthenticated {
            presentGameCenterDashboard(from: presenter)
            return
        }

        // Do not wait on authenticateHandler — GameKit often won’t invoke it again.
        presentGameCenterDashboard(from: presenter, offerInstructionsIfStillSignedOut: true)
        authenticate(from: presenter, userInitiated: true)
    }

    private func presentGameCenterDashboard(
        from presenter: UIViewController,
        offerInstructionsIfStillSignedOut: Bool = false
    ) {
        let host = topPresenter(startingFrom: presenter) ?? presenter
        guard host.presentedViewController == nil else {
            host.dismiss(animated: true) { [weak self] in
                self?.presentGameCenterDashboard(
                    from: presenter,
                    offerInstructionsIfStillSignedOut: offerInstructionsIfStillSignedOut
                )
            }
            return
        }

        let gcVC = GKGameCenterViewController(state: .localPlayerProfile)
        gcVC.gameCenterDelegate = self
        host.present(gcVC, animated: true)

        guard offerInstructionsIfStillSignedOut else { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self, !self.localPlayer.isAuthenticated else { return }
            // Dismiss a blank/unavailable Game Center sheet, then explain how to sign in.
            let top = self.topPresenter(startingFrom: presenter)
            if top is GKGameCenterViewController {
                top?.dismiss(animated: true) {
                    self.presentUnableToOpenGameCenter(from: presenter)
                }
            } else {
                self.presentUnableToOpenGameCenter(from: presenter)
            }
        }
    }

    private func presentUnableToOpenGameCenter(from presenter: UIViewController) {
        let alert = UIAlertController(
            title: "Sign in via iOS Settings",
            message: """
            Game Center didn’t show a sign-in screen in the app (common in the Simulator, or when Game Center is off).

            On your iPhone: open the Settings app → Game Center → sign in with your Apple Account. Then return to Hammer + Nail and tap Sign in to Game Center again.

            Restore Purchases will not sign you into Game Center.
            """,
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "OK", style: .cancel))
        alert.addAction(UIAlertAction(title: "Open Settings", style: .default) { _ in
            guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
            UIApplication.shared.open(url)
        })
        let host = topPresenter(startingFrom: presenter) ?? presenter
        if host.presentedViewController == nil {
            host.present(alert, animated: true)
        }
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

        if let existing = host.presentedViewController {
            existing.dismiss(animated: true) {
                host.present(viewController, animated: true)
            }
        } else {
            host.present(viewController, animated: true)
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
