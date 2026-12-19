import SwiftUI

/// What ReviewBar shows inside the open edge shape, laid out per shape kind. Always on a dark surface.
struct ReviewBarEdgeContent: View {
    let store: ReviewStore
    let kind: EdgeShapeKind
    let size: CGSize

    var body: some View {
        let summary = ReviewSummary.make(from: store.items.map(\.status))
        switch kind {
        case .notch:
            EdgeNotchContent(items: store.items, summary: summary, size: size)
        case .corner(let corner):
            EdgeCornerContent(summary: summary, corner: corner)
        case .drawer:
            EdgeDrawerContent(items: store.items, summary: summary, size: size)
        }
    }
}

private enum EdgeInk {
    static let primary = Color.white
    static let secondary = Color.white.opacity(0.66)
    static let tertiary = Color.white.opacity(0.46)
    static let hairline = Color.white.opacity(0.10)
}

private struct EdgeHeader: View {
    let summary: ReviewSummary

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(NSLocalizedString("reviewbar.edge.title", comment: "").uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(EdgeInk.secondary)
            Spacer(minLength: 6)
            Text(String(format: NSLocalizedString("reviewbar.edge.onSale", comment: ""), summary.live, summary.total))
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundStyle(EdgeInk.primary)
                .lineLimit(1)
        }
    }
}

/// Compact "road to the store": stage captions plus one hairline track per app.
private struct EdgeRoad: View {
    let items: [AppReviewItem]
    let maxRows: Int

    private static let rowHeight: CGFloat = 19

    var body: some View {
        let rows = RoadToStore.rows(from: items, limit: maxRows)
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(StoreStage.allCases, id: \.self) { stage in
                    Text(Self.caption(stage).uppercased())
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .tracking(0.4)
                        .foregroundStyle(EdgeInk.tertiary)
                        .frame(maxWidth: .infinity)
                        .lineLimit(1)
                }
            }
            .padding(.bottom, 2)

            if rows.isEmpty {
                Text(NSLocalizedString("reviewbar.edge.none", comment: ""))
                    .font(.system(size: 11))
                    .foregroundStyle(EdgeInk.secondary)
                    .frame(maxWidth: .infinity, minHeight: Self.rowHeight * 2)
            } else {
                ForEach(rows) { row in
                    EdgeRoadRow(row: row, height: Self.rowHeight)
                }
            }
        }
    }

    static func caption(_ stage: StoreStage) -> String {
        switch stage {
        case .submitted: NSLocalizedString("reviewbar.edge.stage.submitted", comment: "")
        case .inReview: NSLocalizedString("reviewbar.edge.stage.inReview", comment: "")
        case .ready: NSLocalizedString("reviewbar.edge.stage.ready", comment: "")
        case .onSale: NSLocalizedString("reviewbar.edge.stage.onSale", comment: "")
        }
    }
}

private struct EdgeRoadRow: View {
    let row: TrackRow
    let height: CGFloat

    var body: some View {
        let color = StatusColorPalette.ringColor(for: row.status)
        GeometryReader { proxy in
            let width = proxy.size.width
            let x = width * row.position
            ZStack(alignment: .leading) {
                Capsule().fill(EdgeInk.hairline).frame(height: 1)
                Capsule()
                    .fill(LinearGradient(colors: [color.opacity(0), color.opacity(0.85)], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(x, 0), height: 2)
                Circle()
                    .fill(Color.black)
                    .overlay(Circle().strokeBorder(color, lineWidth: 2))
                    .frame(width: 11, height: 11)
                    .position(x: x, y: height / 2)
                Text(row.name)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(EdgeInk.primary)
                    .lineLimit(1)
                    .frame(width: row.labelOnLeft ? max(x - 12, 0) : max(width - x - 12, 0),
                           alignment: row.labelOnLeft ? .trailing : .leading)
                    .offset(x: row.labelOnLeft ? 0 : x + 11)
            }
        }
        .frame(height: height)
    }
}

private struct EdgeNotchContent: View {
    let items: [AppReviewItem]
    let summary: ReviewSummary
    let size: CGSize

    var body: some View {
        let rows = max(1, min(3, Int((size.height - 30) / 19)))
        VStack(alignment: .leading, spacing: 5) {
            EdgeHeader(summary: summary)
            EdgeRoad(items: items, maxRows: rows)
        }
        .frame(width: size.width, height: size.height, alignment: .top)
    }
}

private struct EdgeCornerContent: View {
    let summary: ReviewSummary
    let corner: EdgeCorner

    private var onRight: Bool { corner == .topRight || corner == .bottomRight }
    private var onBottom: Bool { corner == .bottomLeft || corner == .bottomRight }

    var body: some View {
        VStack(alignment: onRight ? .trailing : .leading, spacing: 1) {
            Text(NSLocalizedString("reviewbar.edge.title", comment: "").uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(0.8)
                .foregroundStyle(EdgeInk.secondary)
            Text(summary.valueText)
                .font(.system(size: 32, weight: .semibold, design: .monospaced))
                .tracking(-1.5)
                .foregroundStyle(EdgeInk.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(summary.statusLine)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(summary.tint.color)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity,
               alignment: Alignment(horizontal: onRight ? .trailing : .leading, vertical: onBottom ? .bottom : .top))
    }
}

private struct EdgeDrawerContent: View {
    let items: [AppReviewItem]
    let summary: ReviewSummary
    let size: CGSize

    var body: some View {
        let listed = Array(items.sorted { $0.status < $1.status }.prefix(4))
        VStack(alignment: .leading, spacing: 7) {
            EdgeHeader(summary: summary)
            EdgeRoad(items: items, maxRows: 3)
            Rectangle().fill(EdgeInk.hairline).frame(height: 1)
            VStack(spacing: 4) {
                ForEach(listed) { item in
                    HStack(spacing: 6) {
                        Circle().fill(StatusColorPalette.ringColor(for: item.status)).frame(width: 6, height: 6)
                        Text(item.name)
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(EdgeInk.primary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        Text(item.status.label)
                            .font(.system(size: 9.5))
                            .foregroundStyle(EdgeInk.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
    }
}
