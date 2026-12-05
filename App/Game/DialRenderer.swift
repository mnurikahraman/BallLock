import BallLockCore
import Foundation
import SwiftUI

/// Everything the dial needs for one frame. A plain value, so the `Canvas` closure
/// never touches the model.
struct DialFrame: Sendable {
    enum NeedleTint: Sendable { case normal, flash, miss }

    struct BallSprite: Sendable {
        let angle: Double
        var kind: BallKind = .normal
        /// A double ball that took its first hit.
        var cracked = false
        /// 0…1 grow-in progress after the level starts.
        let growth: Double
        /// Inside the hit window right now (for a bomb: a warning).
        let highlighted: Bool
    }

    /// Extra lines on the ready screen.
    enum ReadyIntro: Sendable {
        case boss(pattern: String)
        case newBall(BallKind, name: String, hint: String)
        case daily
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
    var readyIntro: ReadyIntro?
    let texts: [TextSprite]
    let effects: DialEffects
    let time: Double
    var theme = VaultTheme.forChapter(0)
    /// Padlock shackle: 0 closed … 1 fully open.
    var lockOpen = 0.0
    /// Ice slow-down still running: 1 … 0.
    var frost = 0.0
    /// High combo: 0 … 1.
    var fever = 0.0
}

/// Draws the safe dial: face, neon halo, metal ring, ticks, balls, needle and labels.
/// Geometry follows the HTML prototype (`buildLayers`, `drawNeedle`, `render`).
enum DialRenderer {
    static func draw(_ frame: DialFrame, in context: inout GraphicsContext, size: CGSize) {
        // Room above the ring for the padlock shackle.
        let radius = max(40, min(size.width * 0.41, size.height * 0.33))
        let center = CGPoint(x: size.width / 2, y: size.height / 2 + radius * 0.2)
        let geometry = Geometry(center: center, radius: radius)

        var scene = context
        let shake = frame.effects.shake
        if shake > 0 {
            // Deterministic jitter from the clock keeps the frame a pure function of its inputs.
            let magnitude = shake * radius * 0.05
            scene.translateBy(x: sin(frame.time * 91.3) * magnitude * 0.5, y: cos(frame.time * 77.7) * magnitude * 0.5)
        }

        let theme = frame.theme
        drawShackle(open: frame.lockOpen, theme: theme, geometry, in: &scene)
        drawFace(theme, frost: frame.frost, geometry, in: &scene)
        drawHalo(theme, fever: frame.fever, time: frame.time, geometry, in: &scene)
        drawRing(theme, frost: frame.frost, geometry, in: &scene)
        drawSockets(open: frame.lockOpen, geometry, in: &scene)
        drawTicks(geometry, in: &scene)
        drawRingFlash(frame.effects.ringFlash, geometry, in: &scene)
        drawBalls(frame, geometry, in: &scene)
        drawMissMarks(frame.effects.missMarks, geometry, in: &scene)
        drawNeedle(frame, geometry, in: &scene)
        drawEffects(frame.effects, geometry, in: &scene)
        drawTexts(frame, geometry, in: &scene)
        if let level = frame.readyLevel {
            drawReady(level: level, intro: frame.readyIntro, time: frame.time, geometry, in: &scene)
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

    private static func drawFace(_ theme: VaultTheme, frost: Double, _ g: Geometry, in context: inout GraphicsContext) {
        let r = g.radius
        context.fill(
            circle(g.center, r * 0.96),
            with: .radialGradient(
                gradient([(theme.face.0, 0), (theme.face.1, 0.7), (theme.face.2, 1)]),
                center: CGPoint(x: g.center.x, y: g.center.y - r * 0.2),
                startRadius: r * 0.1,
                endRadius: r * 0.96
            )
        )
        for k in [0.35, 0.6, 0.8] {
            context.stroke(circle(g.center, r * k), with: .color(Color(hex: 0x78A0FF, opacity: 0.08)), lineWidth: 1)
        }
        if frost > 0 {
            // Ice ball: the face frosts over while the needle is slowed.
            context.fill(
                circle(g.center, r * 0.96),
                with: .radialGradient(
                    Gradient(colors: [Color(hex: 0xBFF4FF, opacity: 0), Color(hex: 0x9FE8FF, opacity: 0.32 * frost)]),
                    center: g.center,
                    startRadius: r * 0.3,
                    endRadius: r * 0.96
                )
            )
        }
    }

    private static func drawHalo(_ theme: VaultTheme, fever: Double, time: Double, _ g: Geometry, in context: inout GraphicsContext) {
        let haloRadius = g.radius + g.ringWidth * 0.6
        let style = StrokeStyle(lineWidth: g.ringWidth * 0.5, lineCap: .round)
        // Theme's left colour on the left half (dial angles π…2π), right colour on the right (0…π).
        let left = Color(hex: theme.neonLeft), right = Color(hex: theme.neonRight)
        for (color, from, to) in [(left, Double.pi, 2 * Double.pi), (right, 0, Double.pi)] {
            context.drawLayer { layer in
                layer.addFilter(.shadow(color: color, radius: g.radius * 0.1))
                layer.stroke(arc(g, haloRadius, from: from, to: to), with: .color(color), style: style)
            }
        }
        if fever > 0 {
            // Combo fever: a pulsing gold corona around the halo.
            var layer = context
            layer.blendMode = .plusLighter
            layer.opacity = fever * (0.55 + 0.45 * sin(time * 9))
            layer.addFilter(.shadow(color: Palette.gold, radius: g.radius * 0.14))
            layer.stroke(circle(g.center, haloRadius + g.ringWidth * 0.3), with: .color(Palette.gold), lineWidth: g.ringWidth * 0.35)
        }
    }

    private static func drawRing(_ theme: VaultTheme, frost: Double, _ g: Geometry, in context: inout GraphicsContext) {
        let c = g.center, r = g.radius, w = g.ringWidth
        let metal = theme.metal
        let stops = metal.enumerated().map { i, hex in (hex, Double(i) / Double(max(1, metal.count - 1))) }
        context.stroke(
            circle(c, r),
            with: .linearGradient(
                gradient(stops),
                startPoint: CGPoint(x: c.x, y: c.y - r),
                endPoint: CGPoint(x: c.x, y: c.y + r)
            ),
            lineWidth: w
        )
        context.stroke(circle(c, r), with: .color(Color(hex: 0x080C1A, opacity: 0.88)), lineWidth: w * 0.42)
        context.stroke(circle(c, r + w / 2), with: .color(.white.opacity(0.6)), lineWidth: 1.5)
        context.stroke(circle(c, r - w / 2), with: .color(.white.opacity(0.25)), lineWidth: 1.5)
        context.stroke(circle(c, r - w * 0.78), with: .color(Color(hex: 0x27304C)), lineWidth: w * 0.16)
        if frost > 0 {
            context.stroke(circle(c, r), with: .color(Color(hex: 0xDFF8FF, opacity: 0.45 * frost)), lineWidth: w * 0.5)
        }
    }

    // MARK: - Padlock

    /// Half the distance between the shackle's legs, and its bar thickness, in dial radii.
    static let shackleHalfWidth = 0.4
    static let shackleThickness = 0.11
    /// Where the shackle's left leg leaves the lock body, in dial units (for unlock sparks).
    static let shackleTip = (x: -shackleHalfWidth, y: -0.97)

    /// The U-shaped shackle on top of the ring: the whole dial reads as a round padlock.
    /// Opening lifts it out of the body, then swings it about the right leg.
    private static func drawShackle(open: Double, theme: VaultTheme, _ g: Geometry, in context: inout GraphicsContext) {
        let c = g.center, r = g.radius
        let s = r * CGFloat(shackleHalfWidth)
        let thick = r * CGFloat(shackleThickness)
        let baseY = c.y - r * 0.88
        let arcY = c.y - r * 1.08
        let lift = CGFloat(easeOutBack(min(1, open * 1.6))) * r * 0.2
        let swing = easeOutBack(max(0, open * 1.6 - 0.6))

        var path = Path()
        path.move(to: CGPoint(x: c.x - s, y: baseY))
        path.addLine(to: CGPoint(x: c.x - s, y: arcY))
        let segments = 32
        for i in 0...segments {
            let a = Double.pi + Double.pi * Double(i) / Double(segments)
            path.addLine(to: CGPoint(x: c.x + s * CGFloat(cos(a)), y: arcY + s * CGFloat(sin(a))))
        }
        path.addLine(to: CGPoint(x: c.x + s, y: baseY))

        var layer = context
        layer.translateBy(x: 0, y: -lift)
        // Swing about the bottom of the right leg.
        layer.translateBy(x: c.x + s, y: baseY)
        layer.rotate(by: .radians(swing * 0.38))
        layer.translateBy(x: -(c.x + s), y: -baseY)

        if open > 0 {
            var glow = layer
            glow.opacity = min(1, open * 2)
            glow.addFilter(.shadow(color: Palette.gold, radius: r * 0.12))
            glow.stroke(path, with: .color(Palette.gold.opacity(0.6)), style: StrokeStyle(lineWidth: thick * 1.1, lineCap: .round))
        }
        let metal = theme.metal
        let stops = metal.enumerated().map { i, hex in (hex, Double(i) / Double(max(1, metal.count - 1))) }
        layer.stroke(path, with: .color(Color(hex: 0x080C1A, opacity: 0.6)), style: StrokeStyle(lineWidth: thick + 3, lineJoin: .round))
        layer.stroke(
            path,
            with: .linearGradient(gradient(stops), startPoint: CGPoint(x: c.x - s - thick, y: arcY), endPoint: CGPoint(x: c.x + s + thick, y: arcY)),
            style: StrokeStyle(lineWidth: thick, lineJoin: .round)
        )
        layer.stroke(path, with: .color(.white.opacity(0.5)), style: StrokeStyle(lineWidth: max(1, thick * 0.12), lineJoin: .round))
    }

    /// Dark holes in the ring where the shackle's legs go in; visible once it lifts.
    private static func drawSockets(open: Double, _ g: Geometry, in context: inout GraphicsContext) {
        let c = g.center, r = g.radius
        let s = r * CGFloat(shackleHalfWidth)
        let thick = r * CGFloat(shackleThickness)
        let y = c.y - sqrt(max(0, (r + g.ringWidth * 0.5) * (r + g.ringWidth * 0.5) - s * s))
        for x in [c.x - s, c.x + s] {
            let rect = CGRect(x: x - thick * 0.62, y: y - thick * 0.2, width: thick * 1.24, height: thick * 0.55)
            context.fill(Path(roundedRect: rect, cornerRadius: thick * 0.2), with: .color(Color(hex: 0x05070F, opacity: 0.85)))
            context.stroke(Path(roundedRect: rect, cornerRadius: thick * 0.2), with: .color(.white.opacity(0.35)), lineWidth: 1)
        }
    }

    private static func easeOutBack(_ t: Double) -> Double {
        guard t > 0 else { return 0 }
        guard t < 1 else { return 1 }
        let u = t - 1
        return 1 + 2.7 * u * u * u + 1.7 * u * u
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

    /// Gradient stops (highlight → rim) and outer glow colour of each kind.
    private static func ballColors(_ kind: BallKind) -> (stops: [(UInt32, Double)], glow: UInt32) {
        switch kind {
        case .normal: ([(0xFFD6CE, 0), (0xFF4A3A, 0.28), (0xCC0E19, 0.78), (0x600007, 1)], 0xFF3C28)
        case .gold: ([(0xFFFBE0, 0), (0xFFD84A, 0.3), (0xD08C00, 0.78), (0x5A3800, 1)], 0xFFC020)
        case .ice: ([(0xFFFFFF, 0), (0xC8F6FF, 0.3), (0x3AB8EC, 0.78), (0x0A3C6A, 1)], 0x7FDCFF)
        case .double: ([(0xF8DAFF, 0), (0xC85CFF, 0.3), (0x7A1AB8, 0.78), (0x2C0848, 1)], 0xB04CFF)
        case .bomb: ([(0x9AA0B0, 0), (0x3A3F4E, 0.3), (0x14161E, 0.78), (0x000000, 1)], 0xFF2020)
        }
    }

    private static func drawBalls(_ frame: DialFrame, _ g: Geometry, in context: inout GraphicsContext) {
        for ball in frame.balls {
            let scale = spawnScale(ball.growth)
            guard scale > 0.01 else { continue }
            let p = g.point(ball.angle, g.radius)
            let r = g.ballRadius * CGFloat(scale)
            let colors = ballColors(ball.kind)
            let isBomb = ball.kind == .bomb

            if ball.highlighted {
                let ringColor = isBomb ? Palette.miss : Palette.gold
                context.drawLayer { layer in
                    layer.addFilter(.shadow(color: ringColor, radius: 6))
                    layer.stroke(
                        circle(p, g.ballRadius * 1.45),
                        with: .color(isBomb ? Palette.miss : Color(hex: 0xFFF0C8, opacity: 0.85)),
                        lineWidth: 2
                    )
                }
            }
            var glowOpacity = ball.cracked ? 0.35 : 0.65
            if isBomb { glowOpacity = 0.35 + 0.3 * (0.5 + 0.5 * sin(frame.time * 8)) }
            context.fill(
                circle(p, r * 2.3),
                with: .radialGradient(
                    Gradient(colors: [Color(hex: colors.glow, opacity: glowOpacity), Color(hex: colors.glow, opacity: 0)]),
                    center: p,
                    startRadius: r * 0.6,
                    endRadius: r * 2.3
                )
            )
            context.fill(
                circle(p, r),
                with: .radialGradient(
                    gradient(colors.stops),
                    center: CGPoint(x: p.x - r * 0.35, y: p.y - r * 0.4),
                    startRadius: r * 0.1,
                    endRadius: r
                )
            )
            drawBallMark(ball, at: p, radius: r, time: frame.time, in: &context)
            let shine = CGRect(x: p.x - r * 0.66, y: p.y - r * 0.6, width: r * 0.68, height: r * 0.36)
            context.fill(Path(ellipseIn: shine), with: .color(.white.opacity(ball.cracked ? 0.4 : 0.78)))
        }
    }

    /// Small symbol on special balls so they read without colour too.
    private static func drawBallMark(_ ball: DialFrame.BallSprite, at p: CGPoint, radius r: CGFloat, time: Double, in context: inout GraphicsContext) {
        switch ball.kind {
        case .normal:
            break
        case .gold:
            // Four-point star.
            var star = Path()
            for i in 0..<8 {
                let a = Double(i) * .pi / 4 - .pi / 2
                let k = i % 2 == 0 ? r * 0.55 : r * 0.2
                let q = CGPoint(x: p.x + k * CGFloat(cos(a)), y: p.y + k * CGFloat(sin(a)))
                if i == 0 { star.move(to: q) } else { star.addLine(to: q) }
            }
            star.closeSubpath()
            context.fill(star, with: .color(.white.opacity(0.85)))
        case .ice:
            var flake = Path()
            for i in 0..<3 {
                let a = Double(i) * .pi / 3
                let dx = r * 0.6 * CGFloat(cos(a)), dy = r * 0.6 * CGFloat(sin(a))
                flake.move(to: CGPoint(x: p.x - dx, y: p.y - dy))
                flake.addLine(to: CGPoint(x: p.x + dx, y: p.y + dy))
            }
            context.stroke(flake, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: max(1, r * 0.12), lineCap: .round))
        case .double:
            if ball.cracked {
                var crack = Path()
                crack.move(to: CGPoint(x: p.x - r * 0.1, y: p.y - r * 0.9))
                crack.addLine(to: CGPoint(x: p.x + r * 0.15, y: p.y - r * 0.3))
                crack.addLine(to: CGPoint(x: p.x - r * 0.2, y: p.y + r * 0.1))
                crack.addLine(to: CGPoint(x: p.x + r * 0.1, y: p.y + r * 0.85))
                crack.move(to: CGPoint(x: p.x + r * 0.15, y: p.y - r * 0.3))
                crack.addLine(to: CGPoint(x: p.x + r * 0.6, y: p.y - r * 0.15))
                context.stroke(crack, with: .color(.white.opacity(0.9)), style: StrokeStyle(lineWidth: max(1, r * 0.12), lineCap: .round, lineJoin: .round))
            } else {
                context.stroke(circle(p, r * 0.5), with: .color(.white.opacity(0.85)), lineWidth: max(1, r * 0.13))
            }
        case .bomb:
            // Fuse with a flickering spark.
            var fuse = Path()
            fuse.move(to: CGPoint(x: p.x + r * 0.45, y: p.y - r * 0.75))
            fuse.addQuadCurve(to: CGPoint(x: p.x + r * 0.95, y: p.y - r * 1.25), control: CGPoint(x: p.x + r * 0.9, y: p.y - r * 0.8))
            context.stroke(fuse, with: .color(Color(hex: 0xC8B89A)), style: StrokeStyle(lineWidth: max(1, r * 0.14), lineCap: .round))
            let flicker = 0.7 + 0.3 * sin(time * 31)
            context.fill(circle(CGPoint(x: p.x + r * 0.95, y: p.y - r * 1.25), r * 0.26 * CGFloat(flicker)), with: .color(Palette.gold))
            context.fill(circle(CGPoint(x: p.x + r * 0.95, y: p.y - r * 1.25), r * 0.12), with: .color(.white))
            // Blinking red light.
            let blink = sin(time * 8) > 0
            context.fill(circle(CGPoint(x: p.x, y: p.y + r * 0.15), r * 0.2), with: .color(blink ? Palette.miss : Color(hex: 0x501010)))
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
        case .normal: frame.frost > 0 ? Color(hex: 0xBFF4FF) : (frame.fever > 0.5 ? Palette.gold : Color(hex: frame.theme.needle))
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
        drawKeyhole(open: frame.lockOpen, center: c, hub: hub, in: &context)
    }

    /// Keyhole in the hub; it lights up gold as the lock opens.
    private static func drawKeyhole(open: Double, center c: CGPoint, hub: CGFloat, in context: inout GraphicsContext) {
        var hole = Path()
        hole.addEllipse(in: CGRect(x: c.x - hub * 0.2, y: c.y - hub * 0.38, width: hub * 0.4, height: hub * 0.4))
        hole.move(to: CGPoint(x: c.x - hub * 0.1, y: c.y - hub * 0.05))
        hole.addLine(to: CGPoint(x: c.x + hub * 0.1, y: c.y - hub * 0.05))
        hole.addLine(to: CGPoint(x: c.x + hub * 0.17, y: c.y + hub * 0.42))
        hole.addLine(to: CGPoint(x: c.x - hub * 0.17, y: c.y + hub * 0.42))
        hole.closeSubpath()
        context.fill(hole, with: .color(Color(hex: 0x5A6A8E, opacity: 0.55)))
        if open > 0 {
            context.drawLayer { layer in
                layer.opacity = min(1, open * 1.5)
                layer.addFilter(.shadow(color: Palette.gold, radius: hub * 0.5))
                layer.fill(hole, with: .color(Palette.gold))
            }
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

    private static func drawReady(level: Int, intro: DialFrame.ReadyIntro?, time: Double, _ g: Geometry, in context: inout GraphicsContext) {
        let c = g.center, r = g.radius

        var titleText = Text("LEVEL \(level)")
        var titleColor = Palette.gold
        var subtitle: Text?
        var subtitleColor = Palette.ink
        switch intro {
        case let .boss(pattern):
            titleText = Text("BOSS KİLİDİ")
            titleColor = Palette.miss
            subtitle = Text(verbatim: "\(pattern) · LEVEL \(level)")
        case let .newBall(kind, name, hint):
            titleText = Text("YENİ: \(name)")
            subtitle = Text(verbatim: hint)
            subtitleColor = Color(hex: ballColors(kind).glow)
            // Sample ball under the title.
            let sample = DialFrame.BallSprite(angle: 0, kind: kind, growth: 1, highlighted: false)
            drawBallMarkSample(sample, at: CGPoint(x: c.x, y: c.y + r * 0.24), radius: g.ballRadius * 1.5, time: time, in: &context)
        case .daily:
            titleText = Text("GÜNLÜK KİLİT")
            titleColor = Palette.cyan
            subtitle = Text("LEVEL \(level) · Herkese aynı kilit")
        case nil:
            break
        }

        var title = context
        title.addFilter(.shadow(color: titleColor, radius: 7))
        title.draw(
            titleText.font(.display(size: r * (intro == nil ? 0.22 : 0.16))).foregroundStyle(titleColor),
            at: CGPoint(x: c.x, y: c.y - r * 0.48)
        )
        if let subtitle {
            var sub = context
            sub.addFilter(.shadow(color: subtitleColor, radius: 5))
            sub.draw(
                subtitle.font(.display(size: r * 0.1, weight: .semibold)).foregroundStyle(subtitleColor),
                at: CGPoint(x: c.x, y: c.y - r * 0.3)
            )
        }

        var hint = context
        hint.opacity = 0.6 + 0.4 * sin(time * 5)
        hint.addFilter(.shadow(color: Palette.cyan, radius: 7))
        hint.draw(
            Text("DOKUN VE BAŞLA").font(.display(size: r * 0.12, weight: .semibold)).foregroundStyle(.white),
            at: CGPoint(x: c.x, y: c.y + r * 0.5)
        )
    }

    private static func drawBallMarkSample(_ ball: DialFrame.BallSprite, at p: CGPoint, radius r: CGFloat, time: Double, in context: inout GraphicsContext) {
        let colors = ballColors(ball.kind)
        context.fill(
            circle(p, r * 2.2),
            with: .radialGradient(
                Gradient(colors: [Color(hex: colors.glow, opacity: 0.6), Color(hex: colors.glow, opacity: 0)]),
                center: p, startRadius: r * 0.6, endRadius: r * 2.2
            )
        )
        context.fill(
            circle(p, r),
            with: .radialGradient(gradient(colors.stops), center: CGPoint(x: p.x - r * 0.35, y: p.y - r * 0.4), startRadius: r * 0.1, endRadius: r)
        )
        drawBallMark(ball, at: p, radius: r, time: time, in: &context)
        context.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.66, y: p.y - r * 0.6, width: r * 0.68, height: r * 0.36)), with: .color(.white.opacity(0.78)))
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
