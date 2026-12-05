import BallLockCore
import Foundation
import os

/// Keeps `PlayerProgress` in UserDefaults as JSON.
@MainActor
final class ProgressStore {
    private static let key = "ballLock.progress.v1"
    private let defaults: UserDefaults
    private let logger = Logger(subsystem: "com.balllock.app", category: "progress")

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    func load() -> PlayerProgress {
        guard let data = defaults.data(forKey: Self.key) else { return PlayerProgress() }
        do {
            return try JSONDecoder().decode(PlayerProgress.self, from: data)
        } catch {
            logger.error("Progress could not be decoded: \(error.localizedDescription, privacy: .public)")
            return PlayerProgress()
        }
    }

    func save(_ progress: PlayerProgress) {
        do {
            defaults.set(try JSONEncoder().encode(progress), forKey: Self.key)
        } catch {
            logger.error("Progress could not be encoded: \(error.localizedDescription, privacy: .public)")
        }
    }
}
