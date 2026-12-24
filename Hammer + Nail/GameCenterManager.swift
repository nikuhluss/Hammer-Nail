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

/// Pure helpers for Settings copy and score throttling — easy to unit test without GameKit.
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

    /// Starts (or restarts) the Game Center authentication flow.
    func authenticate(from presenter: UIViewController? = nil) {
        if let presenter {
            hostViewController = presenter
        }
        isAuthenticating = true
        lastErrorDescription = nil

        localPlayer.authenticateHandler = { [weak self] viewController, error in
            guard let self else { return }

            DispatchQueue.main.async {
                if let viewController {
                    self.presentAuthViewController(viewController)
                    return
                }

                self.isAuthenticating = false

                if let error {
                    self.lastErrorDescription = Self.userFacingMessage(for: error)
                    self.refreshStatus()
                    if !self.isEnabled {
                        self.showLeaderboardAfterAuth = false
                    }
                    return
                }

                self.lastErrorDescription = nil
                self.refreshStatus()

                if !self.isEnabled {
                    self.showLeaderboardAfterAuth = false
                }

                if self.isEnabled, let score = self.pendingScoreToFlush {
                    self.submitScore(score, force: true)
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
    func signIn(from presenter: UIViewController) {
        hostViewController = presenter
        refreshStatus()

        if isEnabled {
            presentLeaderboard(from: presenter)
            return
        }

        authenticate(from: presenter)
    }

    func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true)
    }

    // MARK: - Private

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
            self.authenticate(from: presenter)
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

    private func presentAuthViewController(_ viewController: UIViewController) {
        guard let host = topPresenter() else {
            isAuthenticating = false
            refreshStatus()
            return
        }

        if host === viewController || host.presentedViewController === viewController {
            return
        }

        host.present(viewController, animated: true)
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
                return "Sign-in was cancelled. You can try again anytime from Settings."
            case GKError.Code.notAuthenticated.rawValue:
                return "Game Center is not signed in on this device."
            case GKError.Code.communicationsFailure.rawValue:
                return "Could not reach Game Center. Check your connection and try again."
            default:
                break
            }
        }
        return "Game Center is unavailable right now. You can try again from Settings."
    }
}

extension Notification.Name {
    static let gameCenterAuthStatusDidChange = Notification.Name("GameCenterAuthStatusDidChange")
}
