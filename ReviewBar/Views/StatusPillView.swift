import SwiftUI

struct StatusPillView: View {
    let status: ReviewStatus
    let palette: ThemePalette

    var body: some View {
        let style = palette.pillStyle(for: status)

        HStack(spacing: 5) {
            Circle()
                .fill(style.text)
                .frame(width: 5.5, height: 5.5)

            Text(status.label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(style.text)
                .lineLimit(1)
        }
        .padding(.horizontal, 8.5)
        .padding(.vertical, 3.5)
        .background(
            Capsule(style: .continuous)
                .fill(style.background)
        )
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(style.border, lineWidth: 0.75)
        )
        .help(status.detailedLabel)
        .accessibilityLabel(status.detailedLabel)
    }
}
