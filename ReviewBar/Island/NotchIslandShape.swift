import SwiftUI

/// Hardware notch silhouette with concave top fillets fused flush to the top screen edge
/// and smooth continuous bottom corners.
struct NotchIslandShape: Shape {
    var topFillet: CGFloat = 20
    var bottomRadius: CGFloat = 26

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(topFillet, bottomRadius) }
        set {
            topFillet = newValue.first
            bottomRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        guard w > 0, h > 0 else { return Path() }

        let ear = min(topFillet, h * 0.42, w * 0.25)
        let r = min(bottomRadius, max(0, h - ear), max(0, (w - 2 * ear) / 2))

        var path = Path()
        // Flush top edge from left concave ear to right concave ear.
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))

        // Right concave top fillet curving inward and downward.
        path.addCurve(
            to: CGPoint(x: rect.maxX - ear, y: rect.minY + ear),
            control1: CGPoint(x: rect.maxX - ear * 0.80, y: rect.minY),
            control2: CGPoint(x: rect.maxX - ear, y: rect.minY + ear * 0.30)
        )

        // Right vertical edge down to bottom-right corner.
        path.addLine(to: CGPoint(x: rect.maxX - ear, y: rect.maxY - r))

        // Bottom-right continuous convex corner.
        path.addCurve(
            to: CGPoint(x: rect.maxX - ear - r, y: rect.maxY),
            control1: CGPoint(x: rect.maxX - ear, y: rect.maxY - r * 0.44),
            control2: CGPoint(x: rect.maxX - ear - r * 0.44, y: rect.maxY)
        )

        // Bottom edge.
        path.addLine(to: CGPoint(x: rect.minX + ear + r, y: rect.maxY))

        // Bottom-left continuous convex corner.
        path.addCurve(
            to: CGPoint(x: rect.minX + ear, y: rect.maxY - r),
            control1: CGPoint(x: rect.minX + ear + r * 0.44, y: rect.maxY),
            control2: CGPoint(x: rect.minX + ear, y: rect.maxY - r * 0.44)
        )

        // Left vertical edge up to left concave fillet.
        path.addLine(to: CGPoint(x: rect.minX + ear, y: rect.minY + ear))

        // Left concave top fillet curving outward and flush to top-left.
        path.addCurve(
            to: CGPoint(x: rect.minX, y: rect.minY),
            control1: CGPoint(x: rect.minX + ear, y: rect.minY + ear * 0.30),
            control2: CGPoint(x: rect.minX + ear * 0.80, y: rect.minY)
        )

        path.closeSubpath()
        return path
    }
}
