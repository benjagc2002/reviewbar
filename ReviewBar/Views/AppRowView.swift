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

    var body: some View {
        Button {
            guard !isDemoMode, let url = item.appStoreConnectURL else { return }
            openURL(url)
        } label: {
            HStack(spacing: 11) {
                AppIconView(appName: item.name, image: iconImage, size: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.primaryText)
                        .lineLimit(1)

                    HStack(spacing: 4) {
                        Text(item.versionString)
                            .monospacedDigit()

                        if let since = RelativeTimeFormatter.sinceText(from: item.statusSinceDate, now: now) {
                            Text("·")
                            Text(since)
                        }
                    }
                    .font(.system(size: 11))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
                }

                Spacer(minLength: 8)

                StatusPillView(status: item.status, palette: palette)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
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
