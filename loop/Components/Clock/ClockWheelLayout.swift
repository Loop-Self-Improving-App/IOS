import SwiftUI

/// Layout along either a side-facing clock arc or the top of a bottom-cropped clock.
nonisolated struct ClockWheelLayout {
    let size: CGSize
    let axis: Axis
    let isMirrored: Bool
    let radius: CGFloat
    let center: CGPoint
    let numberRadius: CGFloat
    let itemExtent: CGFloat
    let fontSize: CGFloat

    @MainActor init(size: CGSize, axis: Axis, isMirrored: Bool, textScale: CGFloat) {
        let width = max(size.width, 1)
        let height = max(size.height, 1)
        self.size = CGSize(width: width, height: height)
        self.axis = axis
        self.isMirrored = isMirrored
        if axis == .vertical {
            radius = max((width * width + height * height / 4) / (2 * width), width * 1.05)
            center = CGPoint(x: isMirrored ? radius : width - radius, y: height / 2)
            numberRadius = radius - width * 0.28
            itemExtent = height * 0.155
            fontSize = Self.fontSize(width: width, height: height, textScale: textScale)
        } else {
            radius = width * 0.72
            center = CGPoint(x: width / 2, y: height * 0.55 + radius)
            numberRadius = radius - width * 0.19
            itemExtent = width * 0.28
            // Match the alarm's half-width wheel, rather than enlarging the type for a full-width
            // dial.
            fontSize = Self.fontSize(
                width: max((width - Spacing.lg) / 2, 1),
                height: height,
                textScale: textScale
            )
        }
    }

    static func fontSize(width: CGFloat, height: CGFloat, textScale: CGFloat) -> CGFloat {
        min(min(width * 0.4, 84) * textScale, width * 0.46, height * 0.155 * 0.95)
    }

    var angleStep: CGFloat { asin(min(itemExtent / numberRadius, 0.9)) }
    var scrollLength: CGFloat { axis == .vertical ? size.height : size.width }
    var itemWidth: CGFloat { axis == .vertical ? size.width : itemExtent }
    var itemHeight: CGFloat { axis == .vertical ? itemExtent : size.height }
    var top: CGFloat { center.y - radius }
    var selectedPoint: CGPoint {
        if axis == .vertical {
            CGPoint(x: center.x + (isMirrored ? -numberRadius : numberRadius), y: center.y)
        } else {
            CGPoint(x: center.x, y: center.y - numberRadius)
        }
    }
}
