import AppKit
import Observation
import SwiftUI

@Observable
@MainActor
final class IslandPresentationState {
    var event: IslandEvent?
    var iconImage: NSImage?
    var isExpanded: Bool = false
    var ringProgress: Double = 0
}

enum IslandMetrics {
    static let collapsedSize = CGSize(width: 190, height: 32)
    static let expandedSize = CGSize(width: 360, height: 120)
    static let panelSize = CGSize(width: 396, height: 152)
    static let topFillet: CGFloat = 20
    static let bottomRadius: CGFloat = 26
}

struct IslandView: View {
    @Bindable var state: IslandPresentationState
    let onOpenASC: () -> Void
    let onClose: () -> Void
    let onHoverChanged: (Bool) -> Void

    var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            if let event = state.event {
                IslandSurfaceView(
                    event: event,
                    iconImage: state.iconImage,
                    isExpanded: state.isExpanded,
                    ringProgress: state.ringProgress,
                    onOpenASC: onOpenASC,
                    onClose: onClose,
                    onHoverChanged: onHoverChanged
                )
            }
        }
        .frame(
            width: IslandMetrics.panelSize.width,
            height: IslandMetrics.panelSize.height,
            alignment: .top
        )
        .environment(\.colorScheme, .dark)
    }
}

/// Core hardware island surface, shared by the live `IslandPanel` and `SnapshotExporter`.
struct IslandSurfaceView: View {
    let event: IslandEvent
    let iconImage: NSImage?
    let isExpanded: Bool
    let ringProgress: Double
    let onOpenASC: () -> Void
    let onClose: () -> Void
    let onHoverChanged: (Bool) -> Void

    @State private var isOpenHovered = false
    @State private var isCloseHovered = false

    private var statusColor: Color {
        StatusColorPalette.ringColor(for: event.newStatus)
    }

    private var currentSize: CGSize {
        isExpanded ? IslandMetrics.expandedSize : IslandMetrics.collapsedSize
    }

    private var islandShape: NotchIslandShape {
        NotchIslandShape(
            topFillet: isExpanded ? IslandMetrics.topFillet : 12,
            bottomRadius: isExpanded ? IslandMetrics.bottomRadius : 16
        )
    }

    var body: some View {
        ZStack(alignment: .top) {
            islandShape
                .fill(Color.black)
                .shadow(color: Color.black.opacity(0.48), radius: 18, x: 0, y: 10)

            islandShape
                .stroke(Color.white.opacity(0.08), lineWidth: 0.75)

            expandedContent
                .frame(
                    width: IslandMetrics.expandedSize.width,
                    height: IslandMetrics.expandedSize.height,
                    alignment: .top
                )
                .opacity(isExpanded ? 1 : 0)
                .scaleEffect(isExpanded ? 1 : 0.84, anchor: .top)
                .allowsHitTesting(isExpanded)
                .frame(width: currentSize.width, height: currentSize.height, alignment: .top)
                .clipShape(islandShape)
        }
        .frame(width: currentSize.width, height: currentSize.height, alignment: .top)
        .contentShape(islandShape)
        .onHover { hovering in
            onHoverChanged(hovering)
        }
    }

    private var expandedContent: some View {
        VStack(spacing: 12) {
            HStack(spacing: 11) {
                AppIconView(appName: event.appName, image: iconImage, size: 42)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(event.appName)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        Text(event.versionString)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.55))
                            .monospacedDigit()
                            .lineLimit(1)
                    }

                    HStack(spacing: 5) {
                        Circle()
                            .fill(statusColor)
                            .frame(width: 6, height: 6)

                        Text(event.newStatus.islandHeadline)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(Color.white.opacity(0.76))
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 6)

                StatusRingView(
                    fraction: ringProgress,
                    color: statusColor,
                    trackColor: Color(red: 0x1F / 255.0, green: 0x1F / 255.0, blue: 0x1F / 255.0),
                    size: 40,
                    lineWidth: 3.8,
                    glow: true
                ) {
                    Image(systemName: event.newStatus.ringSymbolName)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(statusColor)
                }
            }

            HStack(spacing: 8) {
                Button(action: onOpenASC) {
                    HStack(spacing: 5) {
                        Text("Open in App Store Connect")
                            .font(.system(size: 12, weight: .semibold))
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(primaryButtonForeground)
                    .frame(maxWidth: .infinity)
                    .frame(height: 30)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(primaryButtonBackground)
                    )
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    isOpenHovered = hovering
                }

                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.white.opacity(isCloseHovered ? 0.95 : 0.70))
                        .frame(width: 30, height: 30)
                        .background(
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .fill(Color(white: isCloseHovered ? 0.22 : 0.13))
                        )
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    isCloseHovered = hovering
                }
                .help("Dismiss")
                .accessibilityLabel("Dismiss")
            }
        }
        .padding(.top, 16)
        .padding(.bottom, 16)
        .padding(.horizontal, IslandMetrics.topFillet + 14)
    }

    private var primaryButtonForeground: Color {
        switch event.newStatus {
        case .ready, .live, .inReview, .waiting:
            Color.black
        case .rejected, .draft:
            Color.white
        }
    }

    private var primaryButtonBackground: Color {
        let base: Color = switch event.newStatus {
        case .draft:
            Color(white: 0.18)
        default:
            statusColor
        }
        return isOpenHovered ? base.opacity(0.88) : base
    }
}
