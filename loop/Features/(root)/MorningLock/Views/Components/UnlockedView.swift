import SwiftUI

/// Shown for a moment after the task: a ring closes and the apps are free.
struct UnlockedView: View {
    @State private var hasAppeared = false

    var body: some View {
        VStack(spacing: Spacing.xxxl) {
            Circle()
                .trim(from: 0, to: hasAppeared ? 1 : 0)
                .stroke(style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .frame(width: 180, height: 180)
                .overlay {
                    Image(systemName: "checkmark")
                        .font(.system(size: 64, weight: .semibold))
                        .scaleEffect(hasAppeared ? 1 : 0.5)
                        .opacity(hasAppeared ? 1 : 0)
                }
                .accessibilityHidden(true)

            Text("Apps unlocked").font(.title.bold())
        }
        .foregroundStyle(.black)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { withAnimation(.smooth(duration: 0.7)) { hasAppeared = true } }
        .sensoryFeedback(.success, trigger: hasAppeared)
    }
}
