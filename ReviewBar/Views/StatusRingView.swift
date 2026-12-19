import SwiftUI

/// Circular hardware-style neon status ring with an optional centered view (app icon or glyph).
struct StatusRingView<CenterContent: View>: View {
    let fraction: Double
    let color: Color
    let trackColor: Color
    let size: CGFloat
    let lineWidth: CGFloat
    let glow: Bool
    @ViewBuilder let centerContent: () -> CenterContent

    init(
        fraction: Double,
        color: Color,
        trackColor: Color,
        size: CGFloat,
        lineWidth: CGFloat = 3.5,
        glow: Bool = true,
        @ViewBuilder centerContent: @escaping () -> CenterContent
    ) {
        self.fraction = min(max(fraction, 0), 1)
        self.color = color
        self.trackColor = trackColor
        self.size = size
        self.lineWidth = lineWidth
        self.glow = glow
        self.centerContent = centerContent
    }

    var body: some View {
        ZStack {
            Circle()
                .stroke(trackColor, lineWidth: lineWidth)
                .padding(lineWidth / 2)

            Circle()
                .trim(from: 0, to: fraction)
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .padding(lineWidth / 2)
                .shadow(color: glow ? color.opacity(0.35) : .clear, radius: lineWidth * 1.15)

            centerContent()
        }
        .frame(width: size, height: size)
    }
}
