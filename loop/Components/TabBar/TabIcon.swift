import UIKit

/// The native tab bar only takes images, so a tab icon is animated by swapping frames.
struct TabIconPose: Equatable {
    var angle: CGFloat = 0
    var scale: CGFloat = 1

    /// An alarm clock ringing.
    static let ring = [-18, 16, -13, 10, -6, 3, 0].map { TabIconPose(angle: $0 * .pi / 180) }
    /// A quick bounce.
    static let bounce = [0.78, 1.16, 0.92, 1.05, 1].map { TabIconPose(scale: $0) }

    func image(_ name: String) -> UIImage {
        let canvas = CGSize(width: 28, height: 28)
        return UIGraphicsImageRenderer(size: canvas).image { context in
            context.cgContext.translateBy(x: canvas.width / 2, y: canvas.height / 2)
            context.cgContext.rotate(by: angle)
            context.cgContext.scaleBy(x: scale, y: scale)
            UIImage(named: name)?.draw(in: CGRect(x: -12, y: -12, width: 24, height: 24))
        }
        .withRenderingMode(.alwaysTemplate)
    }

    /// Frames easing from this pose to the next, so the motion isn't steppy.
    func frames(to next: TabIconPose, count: Int = 4) -> [TabIconPose] {
        (1...count).map { step in
            let progress = CGFloat(step) / CGFloat(count)
            return TabIconPose(
                angle: angle + (next.angle - angle) * progress,
                scale: scale + (next.scale - scale) * progress
            )
        }
    }
}
