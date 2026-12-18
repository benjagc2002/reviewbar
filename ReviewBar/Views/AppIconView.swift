import AppKit
import SwiftUI

struct AppIconView: View {
    let appName: String
    let image: NSImage?
    let size: CGFloat

    init(appName: String, image: NSImage?, size: CGFloat = 34) {
        self.appName = appName
        self.image = image
        self.size = size
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)

        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    LinearGradient(
                        colors: fallbackGradient(for: appName),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Text(initial(for: appName))
                        .font(.system(size: size * 0.48, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5)
        )
    }

    private func initial(for name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "?" }
        return String(first).uppercased()
    }

    private func fallbackGradient(for name: String) -> [Color] {
        let palettes: [[Color]] = [
            [Color(red: 0.25, green: 0.52, blue: 0.96), Color(red: 0.16, green: 0.36, blue: 0.82)],
            [Color(red: 0.20, green: 0.68, blue: 0.56), Color(red: 0.12, green: 0.50, blue: 0.44)],
            [Color(red: 0.54, green: 0.42, blue: 0.92), Color(red: 0.38, green: 0.26, blue: 0.78)],
            [Color(red: 0.92, green: 0.46, blue: 0.26), Color(red: 0.78, green: 0.30, blue: 0.18)],
            [Color(red: 0.84, green: 0.34, blue: 0.54), Color(red: 0.66, green: 0.20, blue: 0.40)],
            [Color(red: 0.28, green: 0.62, blue: 0.82), Color(red: 0.18, green: 0.44, blue: 0.68)]
        ]

        // Deterministic FNV-1a style hash so the same app always gets the same color across launches.
        var hash: UInt64 = 14695981039346656037
        for byte in name.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1099511628211
        }
        return palettes[Int(hash % UInt64(palettes.count))]
    }
}
