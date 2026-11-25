import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

enum SafariTheme {
    static let titlePurple = Color(hex: 0x4A3A8C)
    static let bodyPurple = Color(hex: 0x6B5E99)
    static let softPurple = Color(hex: 0x8F7FC4)
    static let lavender = Color(hex: 0xECE5FB)
    static let micPurple = Color(hex: 0x9B7BE0)
    static let micPurpleDark = Color(hex: 0x7E5CCF)
    static let upcomingGray = Color(hex: 0xAFA8C8)
    static let bannerBlue = Color(hex: 0x2E8FE0)
    static let yellowTop = Color(hex: 0xFFF8E1)
    static let yellowBottom = Color(hex: 0xFBE0A0)
    static let yellowBorder = Color(hex: 0xEEC56A)
    static let cardBorder = Color(hex: 0xE2D9F7)
    static let foxYellow = Color(hex: 0xF7BE1E)
    static let foxBelly = Color(hex: 0xFFE38A)
    static let foxPink = Color(hex: 0xF0477F)
    static let correctGreen = Color(hex: 0x3DB57A)
    static let incorrectOrange = Color(hex: 0xF08A3C)
}

// MARK: - Flow layout (wraps words dynamically, centred)
struct FlowLayout: Layout {
    var horizontalSpacing: CGFloat = 32
    var verticalSpacing: CGFloat = 26

    private struct Row {
        var items: [(index: Int, size: CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        let rows = makeRows(maxWidth: maxWidth, subviews: subviews)
        let contentWidth = rows.map { $0.width }.max() ?? 0
        let height = rows.map { $0.height }.reduce(0, +) + verticalSpacing * CGFloat(max(rows.count - 1, 0))
        let width: CGFloat
        if let proposed = proposal.width, proposed.isFinite { width = proposed } else { width = contentWidth }
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let rows = makeRows(maxWidth: bounds.width, subviews: subviews)
        var y = bounds.minY
        for row in rows {
            var x = bounds.minX + max(0, (bounds.width - row.width) / 2)
            for item in row.items {
                subviews[item.index].place(at: CGPoint(x: x, y: y + (row.height - item.size.height) / 2),
                                           anchor: .topLeading,
                                           proposal: ProposedViewSize(item.size))
                x += item.size.width + horizontalSpacing
            }
            y += row.height + verticalSpacing
        }
    }

    private func makeRows(maxWidth: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let candidateWidth = current.items.isEmpty ? size.width : current.width + horizontalSpacing + size.width
            if candidateWidth > maxWidth && !current.items.isEmpty {
                rows.append(current)
                current = Row(items: [(index, size)], width: size.width, height: size.height)
            } else {
                current.items.append((index, size))
                current.width = candidateWidth
                current.height = max(current.height, size.height)
            }
        }
        if !current.items.isEmpty { rows.append(current) }
        return rows
    }
}

// MARK: - Background
struct WaveShape: Shape {
    var startY: CGFloat
    var endY: CGFloat
    var dip: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: rect.height * startY))
        path.addCurve(to: CGPoint(x: rect.width, y: rect.height * endY),
                      control1: CGPoint(x: rect.width * 0.35, y: rect.height * (startY - dip)),
                      control2: CGPoint(x: rect.width * 0.65, y: rect.height * (endY + dip)))
        path.addLine(to: CGPoint(x: rect.width, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

struct SafariBackground: View {
    var body: some View {
        ZStack(alignment: .bottom) {
            LinearGradient(colors: [Color(hex: 0xF7F3FF), Color(hex: 0xEDE6FC)],
                           startPoint: .top, endPoint: .bottom)
            ZStack(alignment: .bottom) {
                WaveShape(startY: 0.45, endY: 0.25, dip: 0.2)
                    .fill(Color(hex: 0xDCD0F7, opacity: 0.8))
                WaveShape(startY: 0.6, endY: 0.5, dip: 0.15)
                    .fill(Color(hex: 0xCDBBF2))
                    .frame(height: 140)
            }
            .frame(height: 220)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Mascot
struct TriangleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

struct SafariMascotView: View {
    var body: some View {
        if let image = UIImage(named: "mascot") {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                drawnFox(wave: sin(t * 3) * 14, bob: sin(t * 2) * 3)
            }
        }
    }

    private func drawnFox(wave: Double, bob: Double) -> some View {
        let yellow = SafariTheme.foxYellow
        return ZStack {
            Capsule().fill(yellow).frame(width: 22, height: 90)
                .rotationEffect(.degrees(-50)).offset(x: 52, y: 92)
            Capsule().fill(yellow).frame(width: 18, height: 60).offset(x: -15, y: 100)
            Capsule().fill(yellow).frame(width: 18, height: 60).offset(x: 15, y: 100)
            Ellipse().fill(yellow).frame(width: 32, height: 14).offset(x: -20, y: 128)
            Ellipse().fill(yellow).frame(width: 32, height: 14).offset(x: 20, y: 128)
            Capsule().fill(yellow).frame(width: 62, height: 120).offset(y: 42)
            Ellipse().fill(SafariTheme.foxBelly).frame(width: 34, height: 70).offset(y: 48)
            Capsule().fill(yellow).frame(width: 16, height: 52)
                .rotationEffect(.degrees(-25)).offset(x: 34, y: 42)
            Capsule().fill(yellow).frame(width: 16, height: 60)
                .rotationEffect(.degrees(-25 + wave), anchor: .bottom)
                .offset(x: -38, y: -18)
            TriangleShape().fill(yellow).frame(width: 38, height: 52)
                .rotationEffect(.degrees(-22)).offset(x: -34, y: -98)
            TriangleShape().fill(SafariTheme.foxPink).frame(width: 20, height: 32)
                .rotationEffect(.degrees(-22)).offset(x: -33, y: -94)
            TriangleShape().fill(yellow).frame(width: 38, height: 52)
                .rotationEffect(.degrees(22)).offset(x: 34, y: -98)
            TriangleShape().fill(SafariTheme.foxPink).frame(width: 20, height: 32)
                .rotationEffect(.degrees(22)).offset(x: 33, y: -94)
            Ellipse().fill(yellow).frame(width: 110, height: 78).offset(y: -62)
            Circle().fill(.white).frame(width: 18, height: 18).offset(x: -18, y: -72)
            Circle().fill(.white).frame(width: 18, height: 18).offset(x: 18, y: -72)
            Circle().fill(.black).frame(width: 9, height: 9).offset(x: -16, y: -71)
            Circle().fill(.black).frame(width: 9, height: 9).offset(x: 20, y: -71)
            Ellipse().fill(.black).frame(width: 14, height: 9).offset(y: -56)
            Circle().trim(from: 0.05, to: 0.45)
                .stroke(Color.black, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                .frame(width: 26, height: 26).offset(y: -52)
        }
        .frame(width: 160, height: 270)
        .offset(y: bob)
    }
}

// MARK: - Mic button
struct MicButton: View {
    let state: MicState
    let action: () -> Void

    private var fill: Color {
        switch state {
        case .listening: return SafariTheme.micPurpleDark
        case .disabled: return SafariTheme.upcomingGray
        default: return SafariTheme.micPurple
        }
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                if state == .listening {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        let pulse = (sin(context.date.timeIntervalSinceReferenceDate * 4) + 1) / 2
                        Circle()
                            .fill(fill.opacity(0.22))
                            .frame(width: 104 + 26 * pulse, height: 104 + 26 * pulse)
                    }
                }
                Circle().fill(fill.opacity(0.35)).frame(width: 104, height: 104)
                Circle().fill(fill).frame(width: 84, height: 84)
                    .shadow(color: fill.opacity(0.4), radius: 8, y: 4)
                Group {
                    switch state {
                    case .ready, .disabled:
                        Image(systemName: "mic.fill").font(.system(size: 36, weight: .semibold))
                    case .listening:
                        Image(systemName: "stop.fill").font(.system(size: 30, weight: .bold))
                    case .processing:
                        ProgressView().tint(.white).scaleEffect(1.5)
                    }
                }
                .foregroundColor(.white)
            }
            .frame(width: 132, height: 132)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(state == .processing || state == .disabled)
        .accessibilityLabel(state == .listening ? "Stop recording" : "Start recording")
    }
}
