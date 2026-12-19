import AppKit
import SwiftUI

/// Window-sized; the right edge is the screen edge. Collapsed it is a nub on the bezel, hovering springs it open.
struct EdgeNubView: View {
    @Bindable var model: EdgeNubModel

    var body: some View {
        EdgeNubBody(open: model.hovering ? 1 : 0, hovering: model.hovering, summary: model.summary,
                    reduceMotion: model.reduceMotion, liveGlass: model.liveGlass)
            .frame(width: NubMetrics.windowSize.width, height: NubMetrics.windowSize.height)
            .animation(openAnimation, value: model.hovering)
    }

    private var openAnimation: Animation {
        if model.reduceMotion { return .easeOut(duration: 0.12) }
        return model.hovering ? .spring(response: 0.42, dampingFraction: 0.74)
                              : .spring(response: 0.32, dampingFraction: 0.95)
    }
}

@Observable
@MainActor
final class EdgeNubModel {
    var hovering = false
    var reduceMotion = false
    var summary = NubSummary(live: 0, total: 0, tint: .identity)
    /// Real behind-window glass. Offscreen snapshots draw nothing for the material, so they fake it.
    var liveGlass = true
}

/// Everything that depends on how open the nub is; `open` animates per frame.
struct EdgeNubBody: View, Animatable {
    var open: Double
    var hovering: Bool
    var summary: NubSummary
    var reduceMotion: Bool
    var liveGlass: Bool

    nonisolated var animatableData: Double {
        get { open }
        set { open = newValue }
    }

    var body: some View {
        let geo = NubMetrics.collapsed.mixed(with: NubMetrics.open, CGFloat(open))
        // Content waits until the shape is mostly out, then fades and settles in.
        let c = max(0, min(1, (open - 0.45) / 0.55))
        let edge = NubMetrics.edgePoint
        ZStack {
            NubSurface(geometry: geo, liveGlass: liveGlass, open: open)

            // Resting hint: a short line in the state colour.
            Capsule()
                .fill(summary.tint.color)
                .frame(width: 2, height: 14)
                .position(x: edge.x - 3.5, y: edge.y)
                .opacity(max(0, 1 - open * 3))

            if c > 0.001 {
                NubReadout(summary: summary, animated: !reduceMotion)
                    .position(x: edge.x - NubMetrics.readoutInset, y: edge.y + NubMetrics.readoutDrop)
                    .opacity(c)
                    .scaleEffect(0.92 + 0.08 * c, anchor: UnitPoint(x: 1, y: 0.5))
            }
        }
        .frame(width: NubMetrics.windowSize.width, height: NubMetrics.windowSize.height)
        .accessibilityLabel(Text("ReviewBar: \(summary.valueText) apps live"))
    }
}

/// One piece: solid bezel black at the screen edge dissolving into smoked glass toward the middle,
/// with a hairline catch-light on the outer arc.
struct NubSurface: View {
    var geometry: BulgeGeometry
    var liveGlass: Bool
    var open: Double

    var body: some View {
        let shape = BulgeShape(geometry: geometry)
        let r = geometry.radius
        ZStack {
            Group {
                if liveGlass {
                    NubBehindWindowGlass()
                } else {
                    LinearGradient(colors: [Color(hex: 0x6A3550), Color(hex: 0x2B3F6E), Color(hex: 0x1D5560)],
                                   startPoint: .top, endPoint: .bottom)
                }
            }
            .clipShape(shape)
            shape.fill(Color.black.opacity(0.25))
            shape.fill(Color.black)
                .mask(
                    RadialGradient(stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .clear, location: NubMetrics.glassClear),
                        .init(color: .black, location: NubMetrics.glassSolid),
                        .init(color: .black, location: 1),
                    ], center: UnitPoint(x: 1, y: 0.5), startRadius: 0, endRadius: max(r, 1))
                )
            // Collapsed it is just bezel: solid black, the glass only appears as it opens.
            shape.fill(Color.black).opacity(max(0, 1 - open * 2.2))
            NubCatchLight(radius: r)
                .opacity(max(0, min(1, open * 1.3)))
        }
    }
}

/// Hairline highlight along the outer arc: brighter at the top, faint in the middle.
struct NubCatchLight: View {
    var radius: CGFloat

    var body: some View {
        let edge = NubMetrics.edgePoint
        let span = 74.0
        Path { path in
            let steps = 56
            for i in 0...steps {
                let a = (-span + 2 * span * Double(i) / Double(steps)) * .pi / 180
                let pt = CGPoint(x: edge.x - (radius - 0.5) * CGFloat(cos(a)), y: edge.y + (radius - 0.5) * CGFloat(sin(a)))
                if i == 0 { path.move(to: pt) } else { path.addLine(to: pt) }
            }
        }
        .stroke(LinearGradient(stops: [
            .init(color: .white.opacity(0.36), location: 0.1),
            .init(color: .white.opacity(0.05), location: 0.5),
            .init(color: .white.opacity(0.16), location: 0.9),
        ], startPoint: .top, endPoint: .bottom), lineWidth: 0.75)
    }
}

/// System material blurred from whatever is behind the panel (wallpaper, windows).
struct NubBehindWindowGlass: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .hudWindow
        v.blendingMode = .behindWindow
        v.state = .active
        v.appearance = NSAppearance(named: .darkAqua)
        return v
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

/// Symbol on a round black tile inside a ring that is the live fraction, the count in mono, and a ten-dot bar.
struct NubReadout: View {
    var summary: NubSummary
    var animated: Bool
    @State private var shownText: String
    @State private var shownFraction: Double

    init(summary: NubSummary, animated: Bool) {
        self.summary = summary
        self.animated = animated
        _shownText = State(initialValue: animated ? NubSummary.zeroed(summary.valueText) : summary.valueText)
        _shownFraction = State(initialValue: animated ? 0 : summary.fraction)
    }

    var body: some View {
        let tint = summary.tint
        VStack(spacing: 0) {
            ZStack {
                NubRing(fraction: shownFraction, color: tint.color)
                    .frame(width: NubMetrics.ringSide, height: NubMetrics.ringSide)
                Circle()
                    .fill(LinearGradient(colors: [Color(hex: 0x232326), Color(hex: 0x050506)], startPoint: .top, endPoint: .bottom))
                    .overlay(Circle().strokeBorder(Color.white.opacity(0.12), lineWidth: 0.8))
                    .frame(width: NubMetrics.tileSide, height: NubMetrics.tileSide)
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(LinearGradient(colors: tint.symbolGradient, startPoint: .top, endPoint: .bottom))
            }
            .padding(.bottom, 4)

            Text(shownText)
                .monospacedDigit()
                .contentTransition(.numericText())
                .font(.system(size: 22, weight: .semibold, design: .monospaced))
                .tracking(-1)
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .frame(width: 64)

            DotBar(fraction: summary.fraction, color: tint.color, dots: NubMetrics.dots)
                .padding(.top, 6)
        }
        .onAppear {
            guard animated else { return }
            withAnimation(.easeOut(duration: 0.55)) { shownText = summary.valueText }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.72)) { shownFraction = summary.fraction }
        }
        .onChange(of: summary) { _, new in
            if animated {
                withAnimation(.easeOut(duration: 0.4)) { shownText = new.valueText }
                withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { shownFraction = new.fraction }
            } else {
                shownText = new.valueText
                shownFraction = new.fraction
            }
        }
    }
}

/// Circular progress over a dim track, starting at 12 o'clock. No glow: colour only.
struct NubRing: View {
    var fraction: Double
    var color: Color

    var body: some View {
        let f = min(0.999, max(0, fraction))
        let shape = Circle().inset(by: NubMetrics.ringWidth / 2)
        ZStack {
            shape.stroke(Color(hex: 0x202023), lineWidth: NubMetrics.ringWidth)
            shape.trim(from: 0, to: f)
                .stroke(color, style: StrokeStyle(lineWidth: NubMetrics.ringWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(min(1, f * 60))
        }
    }
}

/// Ten dots; the lit ones in the state colour. Unlit colour adapts to the surface.
struct DotBar: View {
    var fraction: Double
    var color: Color
    var dots: Int = 10
    var unlit: Color = Color.white.opacity(0.15)
    var size: CGFloat = 4
    var spacing: CGFloat = 2

    var body: some View {
        let lit = Int((fraction * Double(dots)).rounded())
        HStack(spacing: spacing) {
            ForEach(0..<dots, id: \.self) { i in
                Circle()
                    .fill(i < lit ? color : unlit)
                    .frame(width: size, height: size)
            }
        }
        .animation(.easeOut(duration: 0.3), value: lit)
    }
}
