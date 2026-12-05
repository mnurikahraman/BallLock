import SwiftUI

/// Logo, spinning dial and loading bar; leaves after 1.4 s or on the first touch.
struct SplashView: View {
    let onFinish: @MainActor () -> Void
    @State private var spin = false
    @State private var loaded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            RadialGradient(colors: [Color(hex: 0x10204A), Palette.background], center: UnitPoint(x: 0.5, y: 0.45), startRadius: 0, endRadius: 520)
                .ignoresSafeArea()

            VStack(spacing: Spacing.l + 2) {
                DialIcon(style: .splash)
                    .frame(width: 110, height: 110)
                    .shadow(color: Color(hex: 0xFF3C28).opacity(0.8), radius: 18)
                    .rotationEffect(.degrees(spin ? 360 : 0))

                HStack(spacing: Spacing.m) {
                    Text(verbatim: "BALL")
                        .foregroundStyle(Color(hex: 0xFF4A4A))
                        .shadow(color: Color(hex: 0xFF3232).opacity(0.9), radius: 14)
                    Text(verbatim: "LOCK")
                        .foregroundStyle(Color(hex: 0x4AA8FF))
                        .shadow(color: Color(hex: 0x288CFF).opacity(0.9), radius: 14)
                }
                .font(.display(size: 68))
                .accessibilityElement(children: .combine)
                .accessibilityAddTraits(.isHeader)

                Capsule()
                    .fill(Color(hex: 0x1A2446))
                    .frame(width: 200, height: 8)
                    .overlay(alignment: .leading) {
                        Capsule()
                            .fill(LinearGradient(colors: [Palette.red, Palette.cyan], startPoint: .leading, endPoint: .trailing))
                            .frame(width: loaded ? 200 : 0, height: 8)
                    }
                    .accessibilityHidden(true)

                Text("Zamanla. Dokun. Kilidi aç.")
                    .font(.display(.headline, weight: .medium))
                    .foregroundStyle(Palette.mute)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { onFinish() }
        .onAppear {
            if !reduceMotion {
                withAnimation(.linear(duration: 1.4).repeatForever(autoreverses: false)) { spin = true }
            }
            withAnimation(.easeOut(duration: 1.3)) { loaded = true }
        }
        .task {
            try? await Task.sleep(for: .seconds(1.4))
            onFinish()
        }
    }
}

/// Small vector dial used on the splash screen and in the tutorial cards.
struct DialIcon: View {
    enum Style {
        case splash
        /// 1. Tap as the needle reaches the ball.
        case tapStep
        /// 2. The ball pops and the needle turns around.
        case popStep
        /// 3. Pop the next ball.
        case nextStep
    }

    let style: Style

    var body: some View {
        let style = self.style
        Canvas { context, size in
            let s = min(size.width, size.height)
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = s * (style == .splash ? 0.4 : 0.36)
            func circle(_ p: CGPoint, _ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: p.x - radius, y: p.y - radius, width: radius * 2, height: radius * 2))
            }
            let ballShading = GraphicsContext.Shading.radialGradient(
                Gradient(colors: [Color(hex: 0xFFD0C8), Color(hex: 0xFF4A3A), Color(hex: 0xC80D18), Color(hex: 0x5A0006)]),
                center: CGPoint(x: c.x - r * 0.05, y: c.y - r * 1.05),
                startRadius: 0,
                endRadius: r * 0.2
            )
            let top = CGPoint(x: c.x, y: c.y - r)
            let bottom = CGPoint(x: c.x, y: c.y + r)
            let ballRadius = r * (style == .splash ? 0.23 : 0.2)

            context.stroke(circle(c, r), with: .color(Color(hex: 0x7D8AA6)), lineWidth: max(2, r * 0.13))

            var needleEnd = CGPoint(x: c.x, y: c.y - r * 0.75)
            var needleColor = Palette.cyan
            switch style {
            case .splash, .tapStep:
                context.fill(circle(top, ballRadius), with: ballShading)
            case .popStep:
                var star = Path()
                for i in 0..<16 {
                    let angle = Double(i) / 16 * 2 * .pi
                    let radius = i.isMultiple(of: 2) ? ballRadius * 1.9 : ballRadius * 0.9
                    let p = CGPoint(x: top.x + sin(angle) * radius, y: top.y - cos(angle) * radius)
                    if i == 0 { star.move(to: p) } else { star.addLine(to: p) }
                }
                star.closeSubpath()
                context.fill(star, with: .color(Color(hex: 0xFFB21F)))
                context.fill(circle(top, ballRadius * 0.7), with: .color(Color(hex: 0xFFF6C0)))
                var arrow = Path()
                arrow.addArc(center: c, radius: r * 1.25, startAngle: .degrees(-60), endAngle: .degrees(-15), clockwise: false)
                context.stroke(arrow, with: .color(Palette.red), style: StrokeStyle(lineWidth: max(2, r * 0.09), lineCap: .round))
            case .nextStep:
                var faded = context
                faded.opacity = 0.35
                faded.fill(circle(top, ballRadius), with: ballShading)
                context.fill(circle(bottom, ballRadius), with: .color(Color(hex: 0xE0222A)))
                needleEnd = CGPoint(x: c.x, y: c.y + r * 0.75)
                needleColor = Palette.miss
            }

            var needle = Path()
            needle.move(to: c)
            needle.addLine(to: needleEnd)
            context.stroke(needle, with: .color(needleColor), style: StrokeStyle(lineWidth: max(2.5, r * 0.12), lineCap: .round))
            context.fill(circle(c, r * 0.15), with: .color(Color(hex: 0x050A18)))
            context.stroke(circle(c, r * 0.15), with: .color(needleColor), lineWidth: max(1.5, r * 0.06))
        }
        .accessibilityHidden(true)
    }
}
