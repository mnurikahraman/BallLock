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

/// One row of a leaderboard as the game shows it.
struct LeaderboardRow: Equatable, Sendable, Identifiable {
    let rank: Int
    let name: String
    let score: Int
    let isLocalPlayer: Bool
    var id: Int { rank }
}

/// The top of a leaderboard plus the local player's own row (when they have a score).
struct LeaderboardPage: Equatable, Sendable {
    let rows: [LeaderboardRow]
    let localPlayer: LeaderboardRow?
}

@MainActor
protocol LeaderboardServing: AnyObject {
    /// Game Center nickname, nil while signed out.
    var playerName: String? { get }
    /// Signs in; `onChange` is called with the nickname (or nil) whenever the sign-in state changes.
    func authenticate(onChange: @escaping @MainActor (String?) -> Void)
    func submit(_ score: Int, to board: Leaderboard)
    /// The top `count` rows of a board; nil when signed out or Game Center fails.
    func loadTop(_ board: Leaderboard, count: Int) async -> LeaderboardPage?
    func showLeaderboards()
}

private let gameCenterLog = Logger(subsystem: "com.balllock.app", category: "gamecenter")

/// Game Center. Signing in is optional; without it scores simply stay on the device.
@MainActor
final class GameCenter: LeaderboardServing {
    private var onChange: (@MainActor (String?) -> Void)?

    var playerName: String? {
        GKLocalPlayer.local.isAuthenticated ? GKLocalPlayer.local.displayName : nil
    }

    func authenticate(onChange: @escaping @MainActor (String?) -> Void) {
        self.onChange = onChange
        authenticate()
    }

    private func authenticate() {
        GKLocalPlayer.local.authenticateHandler = { @Sendable controller, error in
            Task { @MainActor [weak self] in
                if let controller {
                    UIViewController.topMost?.present(controller, animated: true)
                } else if let error {
                    gameCenterLog.info("Game Center unavailable: \(error.localizedDescription, privacy: .public)")
                }
                guard let self else { return }
                self.onChange?(self.playerName)
            }
        }
    }

    func loadTop(_ board: Leaderboard, count: Int) async -> LeaderboardPage? {
        guard GKLocalPlayer.local.isAuthenticated else { return nil }
        let localID = GKLocalPlayer.local.gamePlayerID
        let range = NSRange(location: 1, length: max(1, count))
        return await withCheckedContinuation { (continuation: CheckedContinuation<LeaderboardPage?, Never>) in
            GKLeaderboard.loadLeaderboards(IDs: [board.rawValue]) { @Sendable boards, error in
                guard let leaderboard = boards?.first else {
                    if let error {
                        gameCenterLog.error("Leaderboard not loaded: \(error.localizedDescription, privacy: .public)")
                    }
                    continuation.resume(returning: nil)
                    return
                }
                leaderboard.loadEntries(for: .global, timeScope: .allTime, range: range) { @Sendable local, entries, _, error in
                    if let error {
                        gameCenterLog.error("Leaderboard entries not loaded: \(error.localizedDescription, privacy: .public)")
                        continuation.resume(returning: nil)
                        return
                    }
                    func row(_ entry: GKLeaderboard.Entry) -> LeaderboardRow {
                        LeaderboardRow(
                            rank: entry.rank,
                            name: entry.player.displayName,
                            score: entry.score,
                            isLocalPlayer: entry.player.gamePlayerID == localID
                        )
                    }
                    continuation.resume(returning: LeaderboardPage(rows: (entries ?? []).map(row), localPlayer: local.map(row)))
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
    var playerName: String? { nil }
    func authenticate(onChange: @escaping @MainActor (String?) -> Void) {}
    func submit(_ score: Int, to board: Leaderboard) {}
    func loadTop(_ board: Leaderboard, count: Int) async -> LeaderboardPage? { nil }
    func showLeaderboards() {}
}
