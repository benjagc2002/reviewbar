import AppKit
import SwiftUI

struct HeroAppCardView: View {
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
            HStack(spacing: 14) {
                StatusRingView(
                    fraction: item.status.pipelineFraction,
                    color: ringColor,
                    trackColor: palette.ringTrack,
                    size: 68,
                    lineWidth: 5,
                    glow: palette.isDarkSurface
                ) {
                    AppIconView(appName: item.name, image: iconImage, size: 42)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("LATEST CHANGE")
                            .font(.system(size: 9.5, weight: .bold))
                            .tracking(0.8)
                            .foregroundStyle(palette.tertiaryText)

                        Spacer(minLength: 4)

                        if let since = RelativeTimeFormatter.sinceText(from: item.statusSinceDate, now: now) {
                            Text(since)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(palette.secondaryText)
                                .monospacedDigit()
                        }
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 7) {
                        Text(item.status.label)
                            .font(.system(size: 22, weight: .bold))
                            .tracking(-0.4)
                            .foregroundStyle(palette.primaryText)
                            .lineLimit(1)

                        Text(item.status.stageReadout)
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(statusTextColor)
                            .monospacedDigit()
                    }

                    HStack(spacing: 5) {
                        Text(item.name)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.primaryText.opacity(0.88))
                            .lineLimit(1)

                        Text("·")
                            .font(.system(size: 11.5))
                            .foregroundStyle(palette.tertiaryText)

                        Text(item.versionString)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.secondaryText)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(isHovered ? palette.rowHoverBackground : palette.heroCardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        isHovered ? ringColor.opacity(0.45) : palette.heroCardBorder,
                        lineWidth: 1
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.14)) {
                isHovered = hovering
            }
        }
        .help(isDemoMode ? "\(item.name) \(item.versionString) — \(item.status.detailedLabel)" : "Open \(item.name) in App Store Connect")
    }
}
