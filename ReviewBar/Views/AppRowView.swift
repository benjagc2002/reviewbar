import AppKit
import SwiftUI

struct AppRowView: View {
    let item: AppReviewItem
    let iconImage: NSImage?
    let palette: ThemePalette
    let now: Date
    let isDemoMode: Bool

    @State private var isHovered = false
    @Environment(\.openURL) private var openURL

    private var ringColor: Color {
        palette.ringColor(for: item.status)
    }

    private var statusTextColor: Color {
        palette.statusTextColor(for: item.status)
    }

    var body: some View {
        Button {
            guard !isDemoMode, let url = item.appStoreConnectURL else { return }
            openURL(url)
        } label: {
            HStack(spacing: 12) {
                StatusRingView(
                    fraction: item.status.pipelineFraction,
                    color: ringColor,
                    trackColor: palette.ringTrack,
                    size: 46,
                    lineWidth: 3.5,
                    glow: palette.isDarkSurface
                ) {
                    AppIconView(appName: item.name, image: iconImage, size: 28)
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(item.name)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                            .lineLimit(1)

                        Text(item.versionString)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(palette.tertiaryText)
                            .monospacedDigit()
                            .lineLimit(1)
                    }

                    HStack(spacing: 5) {
                        Circle()
                            .fill(ringColor)
                            .frame(width: 5.5, height: 5.5)

                        Text(item.status.label)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(statusTextColor)
                            .lineLimit(1)

                        if let since = RelativeTimeFormatter.sinceText(from: item.statusSinceDate, now: now) {
                            Text("·")
                                .font(.system(size: 11))
                                .foregroundStyle(palette.tertiaryText)
                            Text(since)
                                .font(.system(size: 11))
                                .foregroundStyle(palette.secondaryText)
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                    }
                }

                Spacer(minLength: 6)

                trailingStageIndicator
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isHovered ? palette.rowHoverBackground : .clear)
            )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
        .help(isDemoMode ? "\(item.name) \(item.versionString) — \(item.status.detailedLabel)" : "Open \(item.name) in App Store Connect")
    }

    @ViewBuilder
    private var trailingStageIndicator: some View {
        switch item.status {
        case .rejected:
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13.5, weight: .bold))
                .foregroundStyle(statusTextColor)
        case .live:
            Image(systemName: "checkmark")
                .font(.system(size: 12.5, weight: .bold))
                .foregroundStyle(statusTextColor)
        default:
            Text(item.status.stageReadout)
                .font(.system(size: 15, weight: .bold))
                .tracking(-0.3)
                .foregroundStyle(palette.primaryText.opacity(0.92))
                .monospacedDigit()
        }
    }
}
