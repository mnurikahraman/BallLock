import GameKit
import UIKit
import os

/// Leaderboard ids. They must be created with the same ids in App Store Connect;
/// `daily` is a recurring leaderboard that resets every day.
enum Leaderboard: String, CaseIterable, Sendable {
    case highScore = "com.balllock.app.highscore"
    case bestLevel = "com.balllock.app.bestlevel"
    case daily = "com.balllock.app.daily"
}

@MainActor
protocol LeaderboardServing: AnyObject {
    func authenticate()
    func submit(_ score: Int, to board: Leaderboard)
    func showLeaderboards()
}

private let gameCenterLog = Logger(subsystem: "com.balllock.app", category: "gamecenter")

/// Game Center. Signing in is optional; without it scores simply stay on the device.
@MainActor
final class GameCenter: LeaderboardServing {
    func authenticate() {
        GKLocalPlayer.local.authenticateHandler = { @Sendable controller, error in
            Task { @MainActor in
                if let controller {
                    UIViewController.topMost?.present(controller, animated: true)
                } else if let error {
                    gameCenterLog.info("Game Center unavailable: \(error.localizedDescription, privacy: .public)")
                }
            }
        }
    }

    func submit(_ score: Int, to board: Leaderboard) {
        guard score > 0, GKLocalPlayer.local.isAuthenticated else { return }
        GKLeaderboard.submitScore(score, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board.rawValue]) { @Sendable error in
            if let error {
                gameCenterLog.error("Score not sent: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func showLeaderboards() {
        guard GKLocalPlayer.local.isAuthenticated else {
            authenticate()
            return
        }
        GKAccessPoint.shared.trigger(state: .leaderboards) {}
    }
}

@MainActor
final class NoLeaderboards: LeaderboardServing {
    func authenticate() {}
    func submit(_ score: Int, to board: Leaderboard) {}
    func showLeaderboards() {}
}
