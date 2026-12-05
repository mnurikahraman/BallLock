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

/// Lets the needle reach the nearest poppable ball ahead (no bombs, no guarded balls) and taps
/// `offset` radians before it. Steps in small frames so ring spin and ice slow-downs are followed.
/// Returns the tap time and the tap's events.
@discardableResult
func popNextBall(_ session: inout GameSession, now: Double, offset: Double = 0) -> (time: Double, events: [GameEvent]) {
    func ahead(_ s: GameSession) -> Double {
        s.balls
            .filter { $0.isAlive && !$0.isGuarded && $0.kind.isTarget }
            .map { ball -> Double in
                let d = s.signedDistance(to: ball)
                return d >= 0 ? d : d + DialMath.tau
            }
            .min() ?? 0
    }
    var t = now
    for _ in 0..<100_000 {
        let remaining = ahead(session) - offset
        if remaining <= 1e-12 { break }
        let relative = session.currentSpeed - Double(session.direction) * session.ringSpin
        t += min(1.0 / 240, remaining / relative)
        session.advance(to: t)
    }
    return (t, session.tap(at: t))
}

/// A started level-1 session (needle moving) at time `t0`.
func startedLevelOne(at t0: Double = 10) -> GameSession {
    var s = GameSession()
    s.start(level: 1, mode: .new, layout: LevelLayout(angles: LevelGenerator.firstLevelAngles, direction: 1))
    s.tap(at: t0)
    return s
}
