import SwiftUI

/// "Road to the store": one hairline track per in-flight app, a dot at its stage.
struct RoadTrackView: View {
    let items: [AppReviewItem]
    let palette: ThemePalette
    let now: Date

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var rows: [TrackRow] { RoadToStore.rows(from: items) }

    var body: some View {
        let summary = ReviewSummary.make(from: items.map(\.status))
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Road to the store")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)
                Spacer()
                Text("\(summary.live)/\(summary.total) on sale")
                    .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(palette.tertiaryText)
                    .accessibilityLabel("\(summary.live) of \(summary.total) apps on sale")
            }

            HStack(spacing: 0) {
                ForEach(StoreStage.allCases, id: \.self) { stage in
                    Text(stage.title.uppercased())
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .tracking(0.5)
                        .foregroundStyle(palette.tertiaryText)
                        .frame(maxWidth: .infinity)
                        .lineLimit(1)
                }
            }

            if rows.isEmpty {
                Text("Nothing in flight. Every app is on sale.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondaryText)
                    .frame(maxWidth: .infinity, minHeight: 34, alignment: .center)
            } else {
                VStack(spacing: 2) {
                    ForEach(rows) { row in
                        TrackRowView(row: row, palette: palette, now: now, reduceMotion: reduceMotion)
                    }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 10)
    }
}

private struct TrackRowView: View {
    let row: TrackRow
    let palette: ThemePalette
    let now: Date
    let reduceMotion: Bool

    private let dotSize: CGFloat = 16
    private let rowHeight: CGFloat = 30

    private var color: Color { palette.ringColor(for: row.status) }

    private var animation: Animation? {
        reduceMotion ? nil : .spring(response: 0.55, dampingFraction: 0.72)
    }

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let x = width * row.position

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(palette.hairline)
                    .frame(height: 1)

                Capsule()
                    .fill(LinearGradient(colors: [color.opacity(0), color.opacity(0.85)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(x, 0), height: 2)

                dot
                    .position(x: x, y: rowHeight / 2)

                label
                    .frame(
                        width: row.labelOnLeft ? max(x - dotSize, 0) : max(width - x - dotSize, 0),
                        alignment: row.labelOnLeft ? .trailing : .leading
                    )
                    .offset(x: row.labelOnLeft ? 0 : x + dotSize - 2)
            }
            .animation(animation, value: row.position)
        }
        .frame(height: rowHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(row.name) \(row.versionString), \(row.status.label), \(row.stage.title)")
    }

    private var dot: some View {
        Circle()
            .fill(color.opacity(0.22))
            .overlay(Circle().strokeBorder(color, lineWidth: 2.5))
            .frame(width: dotSize, height: dotSize)
            .shadow(color: color.opacity(0.55), radius: 5)
    }

    private var label: some View {
        HStack(spacing: 5) {
            Text(row.name)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(palette.primaryText)
                .lineLimit(1)
            Text(row.versionString)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(palette.secondaryText)
                .lineLimit(1)
                .fixedSize()
            if let since = RelativeTimeFormatter.compactElapsed(from: row.since, now: now) {
                Text(since)
                    .font(.system(size: 10, weight: .regular, design: .monospaced))
                    .foregroundStyle(palette.tertiaryText)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .frame(height: rowHeight)
    }
}

/// Red-tinted block shown under the track while an app is rejected.
struct RejectedSectionView: View {
    let item: AppReviewItem
    let palette: ThemePalette
    let now: Date
    let isDemoMode: Bool

    @Environment(\.openURL) private var openURL

    private var red: Color { palette.statusTextColor(for: .rejected) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(red)
                Text("\(item.name) \(item.versionString) rejected")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(red)
                    .lineLimit(1)
                Spacer(minLength: 4)
                if let since = RelativeTimeFormatter.sinceText(from: item.statusSinceDate, now: now) {
                    Text(since)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(palette.tertiaryText)
                        .lineLimit(1)
                }
            }

            HStack(spacing: 6) {
                RejectedActionButton(title: "View reason", filled: true, red: red) { open() }
                RejectedActionButton(title: "Open App Store Connect", filled: false, red: red) { open() }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(StatusColorPalette.red.opacity(palette.resolved == .light ? 0.09 : 0.12))
    }

    private func open() {
        guard !isDemoMode else { return }
        openURL(RoadToStore.destination(for: item))
    }
}

private struct RejectedActionButton: View {
    let title: String
    let filled: Bool
    let red: Color
    let action: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(red)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(
                    ZStack {
                        RoundedRectangle(cornerRadius: 11, style: .continuous).fill(red.opacity(filled ? (hovered ? 0.26 : 0.18) : (hovered ? 0.10 : 0)))
                        RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(red.opacity(filled ? 0 : 0.4), lineWidth: 1)
                    }
                )
                .fixedSize()
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}
