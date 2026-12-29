import SwiftUI

/// Bars that fill up as the time passes.
struct TaskBars: View {
    let progress: Int
    let target: Int

    private let count = 12

    var body: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(0 ..< count, id: \.self) { index in
                // How much of this bar is full, from 0 to 1.
                let fill = CGFloat(progress * count) / CGFloat(max(1, target)) - CGFloat(index)
                Rectangle()
                    .fill(.taskSurface)
                    .overlay {
                        Rectangle()
                            .fill(.black)
                            .scaleEffect(y: min(1, max(0, fill)), anchor: .bottom)
                    }
            }
        }
        .animation(.linear(duration: 1), value: progress)
        .accessibilityHidden(true)
    }
}
