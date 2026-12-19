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
                    size: 66,
                    lineWidth: 3,
                    glow: false
                ) {
                    AppIconView(appName: item.name, image: iconImage, size: 52, isCircle: true)
                }

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(item.status.label)
                            .font(.system(size: 20, weight: .semibold))
                            .tracking(-0.4)
                            .foregroundStyle(statusTextColor)
                            .lineLimit(1)

                        Text(item.status.stageReadout)
                            .font(.system(size: 13, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.secondaryText)
                    }

                    HStack(spacing: 5) {
                        Text(item.name)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                            .lineLimit(1)

                        Text(item.versionString)
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.tertiaryText)
                            .lineLimit(1)
                    }

                    if let since = RelativeTimeFormatter.sinceText(from: item.statusSinceDate, now: now) {
                        Text(since)
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.tertiaryText)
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
