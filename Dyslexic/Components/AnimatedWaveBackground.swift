import SwiftUI

/// Slow, layered purple waves that drift across the bottom of the screen.
/// Pauses automatically when the person has Reduce Motion turned on.
struct AnimatedWaveBackground: View {
    struct Layer {
        let top: Color
        let bottom: Color
        /// Where the wave's centre line sits, as a fraction of the view height.
        let baseline: CGFloat
        let amplitude: CGFloat
        let wavelength: CGFloat
        /// Radians per second. Negative values move the wave the other way.
        let speed: Double
        let phase: Double
    }

    var layers: [Layer] = [
        Layer(top: Color(hex: 0xE6DFFB), bottom: Color(hex: 0xD9CEF7),
              baseline: 0.34, amplitude: 16, wavelength: 900, speed: 0.35, phase: 0),
        Layer(top: Color(hex: 0xD3C7F5), bottom: Color(hex: 0xC3B3F0),
              baseline: 0.56, amplitude: 20, wavelength: 1150, speed: -0.28, phase: 1.7),
        Layer(top: Color(hex: 0xBFADEE), bottom: Color(hex: 0xA993E6),
              baseline: 0.78, amplitude: 14, wavelength: 760, speed: 0.22, phase: 3.1),
    ]

    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    /// iOS Reduce Motion, or "Reduce animations" in Parent Settings.
    private var reduceMotion: Bool { systemReduceMotion || AppSettings.shared.reduceAnimations }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            Canvas { canvas, size in
                for layer in layers {
                    let path = wavePath(for: layer, in: size, time: time)
                    canvas.fill(
                        path,
                        with: .linearGradient(
                            Gradient(colors: [layer.top, layer.bottom]),
                            startPoint: CGPoint(x: 0, y: size.height * (layer.baseline - 0.15)),
                            endPoint: CGPoint(x: 0, y: size.height)
                        )
                    )
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func wavePath(for layer: Layer, in size: CGSize, time: TimeInterval) -> Path {
        let baseY = size.height * layer.baseline
        let shift = time * layer.speed + layer.phase
        var path = Path()
        path.move(to: CGPoint(x: 0, y: size.height))
        for x in stride(from: 0, through: size.width + 8, by: 8) {
            let main = sin(Double(x / layer.wavelength) * 2 * .pi + shift)
            let ripple = sin(Double(x / (layer.wavelength * 0.55)) * 2 * .pi - shift * 0.8)
            let y = baseY + layer.amplitude * CGFloat(main + ripple * 0.35)
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.closeSubpath()
        return path
    }
}

#Preview {
    AnimatedWaveBackground()
        .frame(height: 260)
}
