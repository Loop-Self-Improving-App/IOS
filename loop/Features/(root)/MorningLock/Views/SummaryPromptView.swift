import SwiftUI

/// Shown after "Apps unlocked": offers the summary of the morning.
struct SummaryPromptView: View {
    let startedAt: Date
    let unlockedAt: Date
    let taskName: String
    var buttonNamespace: Namespace.ID?
    let close: () -> Void

    var body: some View {
        PermissionScreen(
            title: "Morning done",
            description: "See how your morning went, or skip it for now.",
            primaryTitle: "See summary",
            secondaryTitle: "Skip for now",
            buttonNamespace: buttonNamespace,
            // The summary doesn't exist yet, so both only close the screen.
            primaryAction: close,
            secondaryAction: close
        ) {
            SummaryAnimation(rows: [
                ("IconAppAlarms", "Alarm", time(startedAt)),
                ("IconInfoTime", "Unlocked", time(unlockedAt)),
                ("IconAppTasks", "Task", taskName),
            ])
        }
    }

    private func time(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}

/// The rows pop in one after another, like the locking apps.
private struct SummaryAnimation: View {
    let rows: [(icon: String, title: String, value: String)]

    @State private var hasAppeared = false

    var body: some View {
        VStack(spacing: Spacing.md) {
            ForEach(rows.indices, id: \.self) { index in
                HStack(spacing: Spacing.md) {
                    Image(rows[index].icon)
                        .resizable()
                        .frame(width: 32, height: 32)
                    Text(rows[index].title)
                    Spacer(minLength: Spacing.sm)
                    Text(rows[index].value).foregroundStyle(.textSecondary)
                }
                .font(.system(size: 24, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.horizontal, 20)
                .frame(height: 78)
                .background(.surfaceInput, in: .rect(cornerRadius: 20))
                .scaleEffect(hasAppeared ? 1 : 0.68)
                .rotationEffect(.degrees(hasAppeared ? 0 : -8))
                .opacity(hasAppeared ? 1 : 0)
                .animation(
                    .spring(response: 0.35, dampingFraction: 0.65)
                        .delay(0.5 + 0.2 * Double(index)),
                    value: hasAppeared
                )
            }
        }
        .padding(.horizontal, 30)
        .padding(.top, 100)
        .frame(maxHeight: .infinity, alignment: .top)
        .onAppear { hasAppeared = true }
    }
}

#Preview {
    SummaryPromptView(
        startedAt: .now.addingTimeInterval(-9 * 60),
        unlockedAt: .now,
        taskName: "Stretch",
        close: {}
    )
}
