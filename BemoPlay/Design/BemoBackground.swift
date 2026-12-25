import SwiftUI

/// Deep obsidian canvas with the two atmospheric radial sheens from the Android app:
/// a violet glow in the top trailing corner and a faint cyan glow on the leading side.
struct BemoBackground<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ZStack {
            BemoGradient.canvas.ignoresSafeArea()
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [BemoPalette.neonViolet.opacity(0.16), .clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: w * 0.9
                            )
                        )
                        .frame(width: w * 1.8, height: w * 1.8)
                        .position(x: w * 0.88, y: h * 0.08)
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [BemoPalette.neonCyan.opacity(0.08), .clear],
                                center: .center,
                                startRadius: 0,
                                endRadius: w * 0.75
                            )
                        )
                        .frame(width: w * 1.5, height: w * 1.5)
                        .position(x: w * 0.08, y: h * 0.34)
                }
            }
            .ignoresSafeArea()
            content
        }
    }
}
