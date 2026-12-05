@testable import BallLockCore

func isClose(_ a: Double, _ b: Double, _ tolerance: Double = 1e-9) -> Bool {
    abs(a - b) <= tolerance
}

/// Drives the session's clock from `from` to `to` in small frames, collecting events.
@discardableResult
func play(_ session: inout GameSession, from: Double, to: Double, frame: Double = 1.0 / 120) -> [GameEvent] {
    var events: [GameEvent] = []
    var t = from
    while t < to {
        t = min(t + frame, to)
        events += session.advance(to: t)
    }
    return events
}

/// Lets the needle reach the nearest ball ahead and taps exactly on it.
/// Returns the tap time and the tap's events.
@discardableResult
func popNextBall(_ session: inout GameSession, now: Double, offset: Double = 0) -> (time: Double, events: [GameEvent]) {
    // Distance the needle still has to travel in its direction (may be more than half a turn).
    let ahead = session.balls
        .filter(\.isAlive)
        .map { ball -> Double in
            let d = session.signedDistance(to: ball)
            return d >= 0 ? d : d + DialMath.tau
        }
        .min() ?? 0
    let target = now + (ahead - offset) / session.speed
    play(&session, from: now, to: target)
    return (target, session.tap(at: target))
}

/// A started level-1 session (needle moving) at time `t0`.
func startedLevelOne(at t0: Double = 10) -> GameSession {
    var s = GameSession()
    s.start(level: 1, mode: .new, layout: LevelLayout(angles: LevelGenerator.firstLevelAngles, direction: 1))
    s.tap(at: t0)
    return s
}
