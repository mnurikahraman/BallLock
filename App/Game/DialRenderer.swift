import BallLockCore
import Foundation
import SwiftUI

/// Everything the dial needs for one frame. A plain value, so the `Canvas` closure
/// never touches the model.
struct DialFrame: Sendable {
    enum NeedleTint: Sendable { case normal, flash, miss }

    struct BallSprite: Sendable {
        let angle: Double
        /// 0…1 grow-in progress after the level starts.
        let growth: Double
        /// Inside the hit window right now.
        let highlighted: Bool
    }

    struct TextSprite: Sendable {
        let text: String
        let style: FloatingText.Style
        let angle: Double?
        /// 0…1 through its lifetime.
        let age: Double
    }

    let balls: [BallSprite]
    let needleAngle: Double
    let direction: Int
    let speed: Double
    let showTrail: Bool
    let needleTint: NeedleTint
    /// Non-nil while waiting for the first tap: shows "LEVEL n / DOKUN VE BAŞLA".
    let readyLevel: Int?
    let texts: [TextSprite]
    let effects: DialEffects
    let time: Double
}

/// Draws the safe dial: face, neon halo, metal ring, ticks, balls, needle and labels.
/// Geometry follows the HTML prototype (`buildLayers`, `drawNeedle`, `render`).
enum DialRenderer {
    static func draw(_ frame: DialFrame, in context: inout GraphicsContext, size: CGSize) {
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let radius = max(40, min(size.width * 0.41, size.height * 0.43))
        let geometry = Geometry(center: center, radius: radius)

        var scene = context
        let shake = frame.effects.shake
        if shake > 0 {
            // Deterministic jitter from the clock keeps the frame a pure function of its inputs.
            let magnitude = shake * radius * 0.05
            scene.translateBy(x: sin(frame.time * 91.3) * magnitude * 0.5, y: cos(frame.time * 77.7) * magnitude * 0.5)
        }

        drawFace(geometry, in: &scene)
        drawHalo(geometry, in: &scene)
        drawRing(geometry, in: &scene)
        drawTicks(geometry, in: &scene)
        drawRingFlash(frame.effects.ringFlash, geometry, in: &scene)
        drawBalls(frame, geometry, in: &scene)
        drawMissMarks(frame.effects.missMarks, geometry, in: &scene)
        drawNeedle(frame, geometry, in: &scene)
        drawEffects(frame.effects, geometry, in: &scene)
        drawTexts(frame, geometry, in: &scene)
        if let level = frame.readyLevel {
            drawReady(level: level, time: frame.time, geometry, in: &scene)
        }
        drawRedFlash(frame.effects.redFlash, geometry, size: size, in: &context)
    }

    private struct Geometry {
        let center: CGPoint
        let radius: CGFloat
        var ballRadius: CGFloat { radius * CGFloat(LevelConfig.ballRadiusRatio) }
        var ringWidth: CGFloat { radius * 0.1 }
        /// Text scale relative to the prototype's 160 pt reference dial.
        var textScale: CGFloat { max(0.8, radius / 160) }

        func point(_ angle: Double, _ distance: CGFloat) -> CGPoint {
            let p = DialMath.dialPoint(angle)
            return CGPoint(x: center.x + CGFloat(p.x) * distance, y: center.y + CGFloat(p.y) * distance)
        }
    }

    // MARK: - Static parts

    private static func drawFace(_ g: Geometry, in context: inout GraphicsContext) {
        let r = g.radius
        context.fill(
            circle(g.center, r * 0.96),
            with: .radialGradient(
                gradient([(0x0E1C44, 0), (0x060C22, 0.7), (0x02040C, 1)]),
                center: CGPoint(x: g.center.x, y: g.center.y - r * 0.2),
                startRadius: r * 0.1,
                endRadius: r * 0.96
            )
        )
        for k in [0.35, 0.6, 0.8] {
            context.stroke(circle(g.center, r * k), with: .color(Color(hex: 0x78A0FF, opacity: 0.08)), lineWidth: 1)
        }
    }

    private static func drawHalo(_ g: Geometry, in context: inout GraphicsContext) {
        let haloRadius = g.radius + g.ringWidth * 0.6
        let style = StrokeStyle(lineWidth: g.ringWidth * 0.5, lineCap: .round)
        // Red on the left half (dial angles π…2π), blue on the right (0…π).
        for (color, from, to) in [(Palette.neonRed, Double.pi, 2 * Double.pi), (Palette.neonBlue, 0, Double.pi)] {
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: color, radius: g.radius * 0.1))
                layer.stroke(arc(g, haloRadius, from: from, to: to), with: .color(color), style: style)
            }
        }
    }

    private static func drawRing(_ g: Geometry, in context: inout GraphicsContext) {
        let c = g.center, r = g.radius, w = g.ringWidth
        context.stroke(
            circle(c, r),
            with: .linearGradient(
                gradient([(0xE4EBF6, 0), (0x6C778C, 0.22), (0xC6CFDD, 0.5), (0x4A5366, 0.78), (0xB3BDCD, 1)]),
                startPoint: CGPoint(x: c.x, y: c.y - r),
                endPoint: CGPoint(x: c.x, y: c.y + r)
            ),
            lineWidth: w
        )
        context.stroke(circle(c, r), with: .color(Color(hex: 0x080C1A, opacity: 0.88)), lineWidth: w * 0.42)
        context.stroke(circle(c, r + w / 2), with: .color(.white.opacity(0.6)), lineWidth: 1.5)
        context.stroke(circle(c, r - w / 2), with: .color(.white.opacity(0.25)), lineWidth: 1.5)
        context.stroke(circle(c, r - w * 0.78), with: .color(Color(hex: 0x27304C)), lineWidth: w * 0.16)
    }

    private static func drawTicks(_ g: Geometry, in context: inout GraphicsContext) {
        let w = g.ringWidth
        for i in 0..<36 {
            let angle = Double(i) / 36 * DialMath.tau
            let major = i % 3 == 0
            var tick = Path()
            tick.move(to: g.point(angle, g.radius - w))
            tick.addLine(to: g.point(angle, g.radius - w * (major ? 1.6 : 1.3)))
            context.stroke(
                tick,
                with: .color(major ? Color(hex: 0xD2DCF0, opacity: 0.75) : Color(hex: 0xA0AFCD, opacity: 0.35)),
                style: StrokeStyle(lineWidth: major ? 2.5 : 1.5, lineCap: .round)
            )
        }
    }

    // MARK: - Balls

    private static func drawBalls(_ frame: DialFrame, _ g: Geometry, in context: inout GraphicsContext) {
        for ball in frame.balls {
            let scale = spawnScale(ball.growth)
            guard scale > 0.01 else { continue }
            let p = g.point(ball.angle, g.radius)
            let r = g.ballRadius * CGFloat(scale)

            if ball.highlighted {
                context.drawLayer { layer in
                    layer.addFilter(.shadow(color: Palette.gold, radius: 6))
                    layer.stroke(circle(p, g.ballRadius * 1.45), with: .color(Color(hex: 0xFFF0C8, opacity: 0.85)), lineWidth: 2)
                }
            }
            context.fill(
                circle(p, r * 2.3),
                with: .radialGradient(
                    Gradient(colors: [Color(hex: 0xFF3C28, opacity: 0.65), Color(hex: 0xFF1E1E, opacity: 0)]),
                    center: p,
                    startRadius: r * 0.6,
                    endRadius: r * 2.3
                )
            )
            context.fill(
                circle(p, r),
                with: .radialGradient(
                    gradient([(0xFFD6CE, 0), (0xFF4A3A, 0.28), (0xCC0E19, 0.78), (0x600007, 1)]),
                    center: CGPoint(x: p.x - r * 0.35, y: p.y - r * 0.4),
                    startRadius: r * 0.1,
                    endRadius: r
                )
            )
            let shine = CGRect(x: p.x - r * 0.66, y: p.y - r * 0.6, width: r * 0.68, height: r * 0.36)
            context.fill(Path(ellipseIn: shine), with: .color(.white.opacity(0.78)))
        }
    }

    /// Back-out ease from the prototype: 0 → overshoot → 1.
    private static func spawnScale(_ t: Double) -> Double {
        guard t < 1 else { return 1 }
        let u = t - 1
        return 1 + 2.7 * u * u * u + 1.7 * u * u
    }

    // MARK: - Needle

    private static func drawNeedle(_ frame: DialFrame, _ g: Geometry, in context: inout GraphicsContext) {
        let c = g.center, r = g.radius
        let tint: Color = switch frame.needleTint {
        case .normal: Palette.cyan
        case .flash: Palette.needleFlash
        case .miss: Palette.miss
        }
        let unit = DialMath.dialPoint(frame.needleAngle)
        let ux = CGFloat(unit.x), uy = CGFloat(unit.y)
        let px = -uy, py = ux
        let length = r - g.ballRadius * 0.2
        let width = r * 0.036
        let tip = CGPoint(x: c.x + ux * length, y: c.y + uy * length)

        var glow = context
        glow.blendMode = .plusLighter
        if frame.showTrail {
            for i in 1...5 {
                let angle = frame.needleAngle - Double(frame.direction) * Double(i) * 0.03 * (frame.speed / 1.4)
                var trail = Path()
                trail.move(to: c)
                trail.addLine(to: g.point(angle, length * 0.97))
                var layer = glow
                layer.opacity = 0.13 * (1 - Double(i) / 6)
                layer.stroke(trail, with: .color(tint), lineWidth: width * 1.3)
            }
        }
        glow.drawLayer { layer in
            layer.addFilter(.shadow(color: tint, radius: r * 0.065))
            var body = Path()
            body.move(to: CGPoint(x: c.x + px * width, y: c.y + py * width))
            body.addLine(to: CGPoint(x: tip.x + px * 1.3, y: tip.y + py * 1.3))
            body.addLine(to: CGPoint(x: tip.x - px * 1.3, y: tip.y - py * 1.3))
            body.addLine(to: CGPoint(x: c.x - px * width, y: c.y - py * width))
            body.closeSubpath()
            layer.fill(body, with: .linearGradient(Gradient(colors: [tint, .white]), startPoint: c, endPoint: tip))
        }

        var spine = Path()
        spine.move(to: CGPoint(x: c.x + ux * r * 0.14, y: c.y + uy * r * 0.14))
        spine.addLine(to: tip)
        context.stroke(spine, with: .color(.white.opacity(0.85)), lineWidth: max(1, width * 0.3))

        let hub = r * 0.13
        context.stroke(
            circle(c, hub),
            with: .linearGradient(
                gradient([(0xE8EEF8, 0), (0x5D6880, 0.5), (0xC2CAD8, 1)]),
                startPoint: CGPoint(x: c.x, y: c.y - hub),
                endPoint: CGPoint(x: c.x, y: c.y + hub)
            ),
            lineWidth: hub * 0.38
        )
        context.fill(circle(c, hub * 0.8), with: .color(Color(hex: 0x050A18)))
        context.drawLayer { layer in
            layer.addFilter(.shadow(color: tint, radius: r * 0.035))
            layer.stroke(circle(c, hub * 0.82), with: .color(tint), lineWidth: 2)
        }
    }

    // MARK: - Effects

    private static let sparkColors: [Color] = [
        Color(hex: 0xFFF6C0), Color(hex: 0xFFD23F), Color(hex: 0xFF9A1F),
        Color(hex: 0xFF5A1F), Color(hex: 0xFF2A2A), .white,
    ]

    private static func ringColor(_ tint: DialEffects.RingTint) -> Color {
        switch tint {
        case .hit: Color(hex: 0xFF9A3A)
        case .perfect: Color(hex: 0xFFE680)
        case .burst: Color(hex: 0x7FD8FF)
        case .unlock: Palette.gold
        }
    }

    private static func drawRingFlash(_ flash: Double, _ g: Geometry, in context: inout GraphicsContext) {
        guard flash > 0 else { return }
        var layer = context
        layer.blendMode = .plusLighter
        layer.opacity = flash
        layer.addFilter(.shadow(color: Color(hex: 0x7FD8FF), radius: g.radius * 0.18))
        let r = g.radius * (1 + (1 - flash) * 0.04)
        layer.stroke(circle(g.center, r), with: .color(.white), lineWidth: g.radius * 0.06)
    }

    private static func drawMissMarks(_ marks: [DialEffects.MissMark], _ g: Geometry, in context: inout GraphicsContext) {
        for mark in marks {
            var layer = context
            layer.opacity = min(1, mark.remaining * 2)
            let p = g.point(mark.angle, g.radius)
            layer.stroke(circle(p, g.ballRadius * (1.4 + (0.7 - mark.remaining))), with: .color(Color(hex: 0xFF2A2A)), lineWidth: 3)
        }
    }

    private static func drawEffects(_ fx: DialEffects, _ g: Geometry, in context: inout GraphicsContext) {
        var light = context
        light.blendMode = .plusLighter
        let r = g.radius
        func point(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: g.center.x + CGFloat(x) * r, y: g.center.y + CGFloat(y) * r)
        }

        for glow in fx.glows {
            let k = 1 - glow.age / DialEffects.Glow.life
            let size = g.ballRadius * 9 * CGFloat(glow.scale) * CGFloat(0.6 + 0.4 * (1 - k))
            let p = point(glow.x, glow.y)
            var layer = light
            layer.opacity = k
            layer.fill(
                circle(p, size / 2),
                with: .radialGradient(
                    Gradient(stops: [
                        .init(color: Color(hex: 0xFFFFEB), location: 0),
                        .init(color: Color(hex: 0xFFD25A, opacity: 0.85), location: 0.2),
                        .init(color: Color(hex: 0xFF5A1E, opacity: 0.3), location: 0.5),
                        .init(color: Color(hex: 0xFF2800, opacity: 0), location: 1),
                    ]),
                    center: p,
                    startRadius: 0,
                    endRadius: size / 2
                )
            )
        }

        for particle in fx.particles {
            var spark = Path()
            let p = point(particle.x, particle.y)
            spark.move(to: p)
            spark.addLine(to: point(particle.x - particle.vx * 0.035, particle.y - particle.vy * 0.035))
            var layer = light
            layer.opacity = 1 - particle.age / particle.life
            layer.stroke(
                spark,
                with: .color(sparkColors[particle.colorIndex % sparkColors.count]),
                style: StrokeStyle(lineWidth: particle.width, lineCap: .round)
            )
        }

        for ring in fx.rings {
            let t = ring.age / ring.life
            let eased = 1 - pow(1 - t, 3)
            var layer = light
            layer.opacity = 1 - t
            layer.stroke(
                circle(point(ring.x, ring.y), CGFloat(ring.from + (ring.to - ring.from) * eased) * r),
                with: .color(ringColor(ring.tint)),
                lineWidth: max(1, 4 * (1 - t))
            )
        }
    }

    private static func drawRedFlash(_ flash: Double, _ g: Geometry, size: CGSize, in context: inout GraphicsContext) {
        guard flash > 0 else { return }
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .radialGradient(
                Gradient(colors: [Color(hex: 0xFF0000, opacity: 0), Color(hex: 0xFF1414, opacity: 0.45 * flash)]),
                center: g.center,
                startRadius: g.radius * 0.6,
                endRadius: max(size.width, size.height) * 0.75
            )
        )
    }

    // MARK: - Labels

    private static func drawTexts(_ frame: DialFrame, _ g: Geometry, in context: inout GraphicsContext) {
        let c = g.center, r = g.radius
        for label in frame.texts {
            let k = label.age
            let pop = k < 0.15 ? 0.6 + (k / 0.15) * 0.5 : 1.1 - min(0.1, k - 0.15)

            let baseSize: CGFloat
            let color: Color
            var origin: CGPoint
            switch label.style {
            case .points:
                baseSize = 22
                color = .white
                let p = g.point(label.angle ?? 0, r)
                origin = CGPoint(x: p.x, y: p.y - g.ballRadius * 2.4)
            case .miss:
                baseSize = 26
                color = Palette.miss
                origin = g.point(label.angle ?? 0, r * 0.8)
            case .perfect:
                baseSize = 30
                color = Palette.gold
                origin = CGPoint(x: c.x, y: c.y - r * 0.42)
            case .combo:
                baseSize = 26
                color = Palette.cyan
                origin = CGPoint(x: c.x, y: c.y - r * 0.42)
            case .unlocked:
                baseSize = 34
                color = Palette.gold
                origin = CGPoint(x: c.x, y: c.y - r * 0.42)
            }
            let margin = r * 0.38
            origin.x = min(max(origin.x, c.x - r + margin), c.x + r - margin)
            origin.y -= CGFloat(k) * 34

            var layer = context
            layer.opacity = k > 0.7 ? (1 - k) / 0.3 : 1
            layer.addFilter(.shadow(color: color, radius: 6))
            let size = baseSize * CGFloat(pop) * g.textScale
            layer.draw(
                Text(verbatim: label.text).font(.display(size: size)).foregroundStyle(color),
                at: origin
            )
        }
    }

    private static func drawReady(level: Int, time: Double, _ g: Geometry, in context: inout GraphicsContext) {
        let c = g.center, r = g.radius

        var title = context
        title.addFilter(.shadow(color: Color(hex: 0xFFB000), radius: 7))
        title.draw(
            Text("LEVEL \(level)").font(.display(size: r * 0.22)).foregroundStyle(Palette.gold),
            at: CGPoint(x: c.x, y: c.y - r * 0.42)
        )

        var hint = context
        hint.opacity = 0.6 + 0.4 * sin(time * 5)
        hint.addFilter(.shadow(color: Palette.cyan, radius: 7))
        hint.draw(
            Text("DOKUN VE BAŞLA").font(.display(size: r * 0.12, weight: .semibold)).foregroundStyle(.white),
            at: CGPoint(x: c.x, y: c.y + r * 0.42)
        )
    }

    // MARK: - Helpers

    private static func circle(_ center: CGPoint, _ radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    /// Arc in dial angles (0 = top, clockwise), built from line segments to avoid
    /// `addArc`'s flipped-coordinate direction rules.
    private static func arc(_ g: Geometry, _ radius: CGFloat, from start: Double, to end: Double) -> Path {
        var path = Path()
        let segments = 64
        for i in 0...segments {
            let angle = start + (end - start) * Double(i) / Double(segments)
            let p = g.point(angle, radius)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        return path
    }

    private static func gradient(_ stops: [(UInt32, Double)]) -> Gradient {
        Gradient(stops: stops.map { Gradient.Stop(color: Color(hex: $0.0), location: $0.1) })
    }
}
