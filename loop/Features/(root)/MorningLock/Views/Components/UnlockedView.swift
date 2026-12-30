import SwiftUI

/// Shown for a moment after the task.
struct UnlockedView: View {
    @State private var hasAppeared = false

    var body: some View {
        Text("Apps unlocked")
            .font(.largeTitle.bold())
            .foregroundStyle(.black)
            .scaleEffect(hasAppeared ? 1 : 0.8)
            .opacity(hasAppeared ? 1 : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .onAppear {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) { hasAppeared = true }
            }
            .sensoryFeedback(.success, trigger: hasAppeared)
    }
}
