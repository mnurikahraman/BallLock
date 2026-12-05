import BallLockCore
import Foundation

/// Particles, shock rings, flashes and shake around the dial, ported from the prototype's `FX`.
/// Positions are in dial units: centre (0, 0), ring radius 1, y grows downward.
struct DialEffects: Sendable {
    enum RingTint: Sendable { case hit, perfect, burst, unlock }

    struct Particle: Sendable {
        var x: Double
        var y: Double
        var vx: Double
        var vy: Double
        var age = 0.0
        let life: Double
        /// Stroke width in points.
        let width: Double
        /// Index into the spark palette.
        let colorIndex: Int
    }

    struct Ring: Sendable {
        let x: Double
        let y: Double
        let tint: RingTint
        let from: Double
        let to: Double
        var age = 0.0
        let life: Double
    }

    struct Glow: Sendable {
        let x: Double
        let y: Double
        let scale: Double
        var age = 0.0
        static let life = 0.3
    }

    struct MissMark: Sendable {
        let angle: Double
        var remaining = 0.7
    }

    private struct PendingBurst: Sendable {
        let due: Double
        let x: Double
        let y: Double
    }

    static let maxParticles = 500
    static let sparkPaletteCount = 6
    static let ball = LevelConfig.ballRadiusRatio
    /// The prototype tuned speeds in pixels for a 150 pt dial.
    private static let referenceRadius = 150.0

    private(set) var particles: [Particle] = []
    private(set) var rings: [Ring] = []
    private(set) var glows: [Glow] = []
    private(set) var missMarks: [MissMark] = []
    private var pending: [PendingBurst] = []

    /// 0…1 strengths that decay on their own.
    var shake = 0.0
    var ringFlash = 0.0
    var redFlash = 0.0

    mutating func clear() {
        self = DialEffects()
    }

    // MARK: - Spawning

    mutating func burst(x: Double, y: Double, count: Int, power: Double, using rng: inout some RandomNumberGenerator) {
        for _ in 0..<count where particles.count < Self.maxParticles {
            let angle = Double.random(in: 0..<DialMath.tau, using: &rng)
            let speed = (70 + Double.random(in: 0..<360, using: &rng)) * power / Self.referenceRadius
            particles.append(Particle(
                x: x,
                y: y,
                vx: cos(angle) * speed,
                vy: sin(angle) * speed,
                life: 0.35 + Double.random(in: 0..<0.55, using: &rng),
                width: 1 + Double.random(in: 0..<2.6, using: &rng),
                colorIndex: Int.random(in: 0..<Self.sparkPaletteCount, using: &rng)
            ))
        }
    }

    mutating func ring(x: Double, y: Double, tint: RingTint, from: Double = DialEffects.ball, to: Double = DialEffects.ball * 4.5, life: Double = 0.45) {
        rings.append(Ring(x: x, y: y, tint: tint, from: from, to: to, life: life))
    }

    mutating func glow(x: Double, y: Double, scale: Double) {
        glows.append(Glow(x: x, y: y, scale: scale))
    }

    mutating func markMiss(angle: Double) {
        missMarks.append(MissMark(angle: angle))
    }

    /// A smaller burst + ring that fires at `due` (used for the level-clear cascade).
    mutating func scheduleBurst(x: Double, y: Double, at due: Double) {
        pending.append(PendingBurst(due: due, x: x, y: y))
    }

    // MARK: - Simulation

    mutating func update(dt: Double, now: Double, using rng: inout some RandomNumberGenerator) {
        shake = max(0, shake - dt * 2.6)
        ringFlash = max(0, ringFlash - dt * 1.2)
        redFlash = max(0, redFlash - dt * 2.2)

        if !pending.isEmpty {
            let ready = pending.filter { now >= $0.due }
            pending.removeAll { now >= $0.due }
            for item in ready {
                burst(x: item.x, y: item.y, count: 30, power: 0.9, using: &rng)
                ring(x: item.x, y: item.y, tint: .burst)
            }
        }

        let drag = pow(0.04, dt)
        let gravity = 140 / Self.referenceRadius * dt
        for i in particles.indices {
            particles[i].age += dt
            particles[i].vx *= drag
            particles[i].vy = particles[i].vy * drag + gravity
            particles[i].x += particles[i].vx * dt
            particles[i].y += particles[i].vy * dt
        }
        particles.removeAll { $0.age >= $0.life }

        for i in rings.indices { rings[i].age += dt }
        rings.removeAll { $0.age >= $0.life }
        for i in glows.indices { glows[i].age += dt }
        glows.removeAll { $0.age >= Glow.life }
        for i in missMarks.indices { missMarks[i].remaining -= dt }
        missMarks.removeAll { $0.remaining <= 0 }
    }
}
