import SwiftUI

/// The time left, as a ring that empties. Sized for the 402pt wide phone mock-up.
struct LockCountdown: View {
    let startedAt: Date
    let endsAt: Date

    @State private var hasAppeared = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, endsAt.timeIntervalSince(context.date))
            let total = max(1, endsAt.timeIntervalSince(startedAt))
            let part = hasAppeared ? min(1, left / total) : 0
            let minutes = Int((left / 60).rounded(.up))

            VStack(spacing: Spacing.xl) {
                ZStack {
                    Circle()
                        .stroke(.surfaceInput, lineWidth: 16)
                    Circle()
                        .trim(from: 0, to: part)
                        .stroke(.controlTint, lineWidth: 16)
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 1), value: left)
                    Image("IconAppLockedApps")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 72, height: 72)
                }
                .frame(width: 190, height: 190)

                Text("\(minutes) min left")
                    .font(.system(size: 40, weight: .bold))
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                    .animation(.smooth(duration: 0.3), value: minutes)

                Text("Apps unlock at \(endsAt.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 16))
                    .foregroundStyle(.textTertiary)
            }
        }
        .padding(.top, 260)
        .frame(maxHeight: .infinity, alignment: .top)
        .onAppear { withAnimation(.smooth(duration: 0.8)) { hasAppeared = true } }
    }
}
