import AppKit
import SwiftUI

struct PopoverView: View {
    @Bindable var store: ReviewStore

    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.openWindow) private var openWindow

    private var palette: ThemePalette {
        let resolved = ResolvedAppearance.resolve(
            mode: store.appearanceMode,
            systemColorScheme: systemColorScheme,
            reduceTransparency: reduceTransparency
        )
        return ThemePalette(
            resolved: resolved,
            increaseContrast: colorSchemeContrast == .increased
        )
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            let currentPalette = palette

            VStack(spacing: 0) {
                headerView(palette: currentPalette)

                Rectangle()
                    .fill(currentPalette.divider)
                    .frame(height: 1)

                contentView(palette: currentPalette, now: context.date)

                Rectangle()
                    .fill(currentPalette.divider)
                    .frame(height: 1)

                footerView(palette: currentPalette, now: context.date)
            }
            .frame(width: 364)
            .background(PanelBackgroundView(palette: currentPalette))
            .environment(\.colorScheme, currentPalette.preferredColorScheme)
        }
    }

    @ViewBuilder
    private func headerView(palette: ThemePalette) -> some View {
        HStack(spacing: 8) {
            Text("ReviewBar")
                .font(.system(size: 13.5, weight: .bold))
                .tracking(-0.2)
                .foregroundStyle(palette.primaryText)

            if store.isDemoMode {
                Text("DEMO")
                    .font(.system(size: 9.5, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(palette.secondaryText)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(
                        Capsule(style: .continuous)
                            .fill(palette.bannerBackground)
                    )
            }

            Spacer()

            if !store.items.isEmpty {
                let summary = NubSummary.make(from: store.items.map(\.status))
                HStack(spacing: 8) {
                    DotBar(
                        fraction: summary.fraction,
                        color: palette.ringColor(for: .live),
                        unlit: palette.ringTrack
                    )
                    Text(summary.valueText)
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundStyle(palette.secondaryText)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(summary.live) of \(summary.total) apps live")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    @ViewBuilder
    private func contentView(palette: ThemePalette, now: Date) -> some View {
        if !store.isConfigured && !store.isDemoMode {
            unconfiguredView(palette: palette)
        } else if store.isLoading && store.items.isEmpty {
            VStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                Text("Checking App Store Connect…")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.secondaryText)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 36)
        } else if store.items.isEmpty {
            emptyStateView(palette: palette)
        } else {
            let hero = AppReviewSorter.mostRecentlyChanged(in: store.items)
            let remaining = store.items.filter { $0.id != hero?.id }

            VStack(spacing: 0) {
                if let error = store.errorMessage {
                    errorBanner(message: error, palette: palette)
                }

                if let hero {
                    HeroAppCardView(
                        item: hero,
                        iconImage: store.iconImages[hero.bundleID],
                        palette: palette,
                        now: now,
                        isDemoMode: store.isDemoMode
                    )
                    .padding(.horizontal, 12)
                    .padding(.top, 12)
                    .padding(.bottom, remaining.isEmpty ? 12 : 6)
                }

                if !remaining.isEmpty {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(remaining) { item in
                                AppRowView(
                                    item: item,
                                    iconImage: store.iconImages[item.bundleID],
                                    palette: palette,
                                    now: now,
                                    isDemoMode: store.isDemoMode
                                )
                            }
                        }
                        .padding(.horizontal, 6)
                        .padding(.top, 2)
                        .padding(.bottom, 8)
                    }
                    .frame(maxHeight: 320)
                    .fixedSize(horizontal: false, vertical: remaining.count <= 5)
                }
            }
        }
    }

    @ViewBuilder
    private func unconfiguredView(palette: ThemePalette) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "key.horizontal")
                .font(.system(size: 24, weight: .light))
                .foregroundStyle(palette.secondaryText)
                .padding(.bottom, 2)

            Text("Connect App Store Connect")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.primaryText)

            Text("Add your Issuer ID, Key ID, and .p8 private key. Credentials stay in macOS Keychain.")
                .font(.system(size: 11.5))
                .foregroundStyle(palette.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button("Open Settings…") {
                openSettingsWindow()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .padding(.top, 4)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func emptyStateView(palette: ThemePalette) -> some View {
        VStack(spacing: 8) {
            if let error = store.errorMessage {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(palette.secondaryText)

                Text(error)
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondaryText)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Button("Retry") {
                    Task { await store.refresh() }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .padding(.top, 2)
            } else {
                Text("No apps found")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(palette.primaryText)

                Text("No App Store versions were returned for this account.")
                    .font(.system(size: 11.5))
                    .foregroundStyle(palette.secondaryText)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func errorBanner(message: String, palette: ThemePalette) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(palette.statusTextColor(for: .rejected))

            Text(message)
                .font(.system(size: 11))
                .foregroundStyle(palette.secondaryText)
                .lineLimit(2)

            Spacer(minLength: 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(palette.bannerBackground)
    }

    @ViewBuilder
    private func footerView(palette: ThemePalette, now: Date) -> some View {
        HStack(spacing: 6) {
            if store.isLoading {
                ProgressView()
                    .controlSize(.mini)
                Text("Refreshing…")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.tertiaryText)
            } else {
                Text(RelativeTimeFormatter.updatedText(from: store.lastUpdated, now: now))
                    .font(.system(size: 11))
                    .foregroundStyle(palette.tertiaryText)
            }

            Spacer()

            FooterIconButton(
                systemName: store.showEdgeTab ? "eye" : "eye.slash",
                tooltip: store.showEdgeTab ? "Hide edge tab" : "Show edge tab",
                palette: palette
            ) {
                store.showEdgeTab.toggle()
            }

            FooterIconButton(
                systemName: "arrow.clockwise",
                tooltip: "Refresh now",
                palette: palette,
                isDisabled: store.isLoading || (!store.isConfigured && !store.isDemoMode)
            ) {
                Task { await store.refresh() }
            }

            FooterIconButton(
                systemName: "gearshape",
                tooltip: "Settings",
                palette: palette
            ) {
                openSettingsWindow()
            }

            FooterIconButton(
                systemName: "power",
                tooltip: "Quit ReviewBar",
                palette: palette
            ) {
                NSApplication.shared.terminate(nil)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func openSettingsWindow() {
        openWindow(id: "settings")
        // User-initiated: bring the settings window forward.
        NSApp.activate()
    }
}

private struct FooterIconButton: View {
    let systemName: String
    let tooltip: String
    let palette: ThemePalette
    var isDisabled: Bool = false
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(
                    isDisabled
                        ? palette.tertiaryText.opacity(0.45)
                        : (isHovered ? palette.primaryText : palette.secondaryText)
                )
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isHovered && !isDisabled ? palette.rowHoverBackground : .clear)
                )
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { hovering in
            isHovered = hovering
        }
        .help(tooltip)
        .accessibilityLabel(tooltip)
    }
}
