import Foundation
import Testing
@testable import HammerAndNail

struct GameCenterPresentationTests {

    @Test func leaderboardIDMatchesAppStoreCapability() {
        #expect(GameCenterPresentation.leaderboardID == "com.app.Hammer---Nail.highscores")
    }

    @Test func authenticatedStatusUsesDisplayName() {
        let status = GameCenterPresentation.authStatus(
            isAuthenticated: true,
            displayName: "BuilderNick",
            lastErrorDescription: "stale error should be ignored"
        )
        #expect(status == .authenticated(displayName: "BuilderNick"))
        #expect(status.isReady)
        #expect(status.settingsActionTitle == "Signed in as BuilderNick")
        #expect(status.settingsStatusDetail.contains("total nails hammered"))
    }

    @Test func authenticatedFallsBackWhenDisplayNameBlank() {
        let status = GameCenterPresentation.authStatus(
            isAuthenticated: true,
            displayName: "   ",
            lastErrorDescription: nil
        )
        #expect(status == .authenticated(displayName: "Game Center Player"))
    }

    @Test func signedOutWithoutErrorShowsSignInPrompt() {
        let status = GameCenterPresentation.authStatus(
            isAuthenticated: false,
            displayName: "",
            lastErrorDescription: nil
        )
        #expect(status == .notAuthenticated)
        #expect(!status.isReady)
        #expect(status.settingsActionTitle == "Sign in to Game Center")
        #expect(status.settingsStatusDetail.contains("Sign in"))
    }

    @Test func signedOutWithErrorShowsUnavailableCopy() {
        let status = GameCenterPresentation.authStatus(
            isAuthenticated: false,
            displayName: "",
            lastErrorDescription: "Sign-in was cancelled. You can try again anytime from Settings."
        )
        #expect(status == .unavailable(message: "Sign-in was cancelled. You can try again anytime from Settings."))
        #expect(status.settingsActionTitle == "Sign in to Game Center")
        #expect(status.settingsStatusDetail.contains("cancelled"))
    }

    @Test func scoreSubmitThrottlingRespectsIntervalUnlessForced() {
        let start = Date(timeIntervalSince1970: 1_000)
        #expect(
            GameCenterPresentation.shouldSubmitScore(
                now: start,
                lastSubmitDate: nil,
                force: false
            )
        )

        let soon = start.addingTimeInterval(2)
        #expect(
            !GameCenterPresentation.shouldSubmitScore(
                now: soon,
                lastSubmitDate: start,
                force: false
            )
        )
        #expect(
            GameCenterPresentation.shouldSubmitScore(
                now: soon,
                lastSubmitDate: start,
                force: true
            )
        )

        let later = start.addingTimeInterval(GameCenterPresentation.minimumScoreSubmitInterval)
        #expect(
            GameCenterPresentation.shouldSubmitScore(
                now: later,
                lastSubmitDate: start,
                force: false
            )
        )
    }

    @Test func signedOutSettingsTapShowsGuidanceImmediately() {
        #expect(
            GameCenterPresentation.signedOutSignInAction(isAuthenticated: false)
                == .showGuidanceAndRetryAuth
        )
        #expect(GameCenterPresentation.signedOutSignInAction(isAuthenticated: true) == nil)
    }

    @Test func userSignInPresentsAuthVCWhenGameKitProvidesOne() {
        #expect(
            GameCenterPresentation.userSignInOutcome(
                providedAuthViewController: true,
                isAuthenticated: false
            ) == .presentAuthViewController
        )
    }

    @Test func userSignInOpensLeaderboardWhenAlreadyAuthenticated() {
        #expect(
            GameCenterPresentation.userSignInOutcome(
                providedAuthViewController: false,
                isAuthenticated: true
            ) == .presentLeaderboard
        )
    }

    @Test func userSignInDoesNotStackAlertWhenGuidanceAlreadyShown() {
        // Settings already presented guidance synchronously; GameKit's no-op callback
        // must not present another alert.
        #expect(
            GameCenterPresentation.userSignInOutcome(
                providedAuthViewController: false,
                isAuthenticated: false
            ) == .relyOnExistingGuidance
        )
    }

    @Test func neverPresentsDashboardWhileSignedOutWithoutAuthVC() {
        // Root cause of the blank “U” Game Center overlay on TestFlight.
        #expect(
            GameCenterPresentation.dashboardPresentationDecision(
                isAuthenticated: false,
                hasCachedAuthViewController: false
            ) == .showSignInGuidance
        )
    }

    @Test func signedOutWithCachedAuthVCPresentsThatSheetOnly() {
        #expect(
            GameCenterPresentation.dashboardPresentationDecision(
                isAuthenticated: false,
                hasCachedAuthViewController: true
            ) == .presentCachedAuthViewController
        )
    }

    @Test func authenticatedDashboardOpensLeaderboard() {
        #expect(
            GameCenterPresentation.dashboardPresentationDecision(
                isAuthenticated: true,
                hasCachedAuthViewController: false
            ) == .presentLeaderboard
        )
        #expect(
            GameCenterPresentation.dashboardPresentationDecision(
                isAuthenticated: true,
                hasCachedAuthViewController: true
            ) == .presentLeaderboard
        )
    }

    @Test func leaderboardMenuPromptsSignInWhenSignedOut() {
        #expect(
            GameCenterPresentation.leaderboardRequestPlan(isAuthenticated: false)
                == .promptSignInThenLeaderboard
        )
        #expect(
            GameCenterPresentation.leaderboardRequestPlan(isAuthenticated: true)
                == .presentLeaderboard
        )
    }
}
