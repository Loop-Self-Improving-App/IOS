import SwiftUI

/// Both orientations share the alarm wheel's exact type, scale and opacity treatment.
struct ClockWheelItem: View {
    let text: String
    let isSelected: Bool
    let layout: ClockWheelLayout
    let viewportSpace: Namespace.ID

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(text)
            .font(.system(size: layout.fontSize, weight: isSelected ? .semibold : .regular))
            .monospacedDigit()
            .foregroundStyle(isSelected ? Color.textPrimary : .textSecondary)
            .fixedSize()
            .frame(width: layout.itemWidth, height: layout.itemHeight)
            .visualEffect { [viewportSpace, reduceMotion, layout] content, row in
                let frame = row.frame(in: .named(viewportSpace))
                let progress =
                    layout.axis == .vertical
                        ? (frame.midY - layout.size.height / 2) / layout.itemExtent
                        : (frame.midX - layout.size.width / 2) / layout.itemExtent
                let angle = progress * layout.angleStep
                let distance = abs(progress)
                let direction: CGFloat = layout.isMirrored ? -1 : 1
                let point =
                    layout.axis == .vertical
                        ? CGPoint(
                            x: layout.center.x + direction * layout.numberRadius * cos(angle),
                            y: layout.center.y + layout.numberRadius * sin(angle)
                        )
                        : CGPoint(
                            x: layout.center.x + layout.numberRadius * sin(angle),
                            y: layout.center.y - layout.numberRadius * cos(angle)
                        )
                let rotation =
                    reduceMotion ? 0 :
                    (layout.axis == .vertical ? -direction * angle * 0.18 : angle)

                return
                    content
                        .scaleEffect(max(0.48, 1 - distance * 0.22))
                        .opacity(Double(max(0, 1 - distance * 0.28)))
                        .rotationEffect(.radians(Double(rotation)))
                        .offset(x: point.x - frame.midX, y: point.y - frame.midY)
            }
    }
}
