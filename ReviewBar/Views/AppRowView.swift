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
                AppIconView(appName: item.name, image: iconImage, size: 34, isCircle: true)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(item.name)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(palette.primaryText)
                            .lineLimit(1)

                        Text(item.versionString)
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.tertiaryText)
                            .lineLimit(1)
                    }

                    HStack(spacing: 5) {
                        Circle()
                            .fill(ringColor)
                            .frame(width: 6, height: 6)

                        Text(item.status.label)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(palette.secondaryText)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 6)

                if let since = RelativeTimeFormatter.sinceText(from: item.statusSinceDate, now: now) {
                    Text(since)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(palette.tertiaryText)
                        .lineLimit(1)
                }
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
}
