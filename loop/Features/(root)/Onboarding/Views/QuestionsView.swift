import ComposableArchitecture
import SwiftUI

struct QuestionsView: View {
    let store: StoreOf<OnboardingFeature>

    private var question: Question { store.question }

    private var selectedOption: String? {
        if case let .single(selected) = store.answers[question.id] { return selected }
        return nil
    }

    private var selectedTime: Date {
        guard case var .time(hour, minute) = question.body else { return .now }
        if case let .time(answerHour, answerMinute) = store.answers[question.id] {
            (hour, minute) = (answerHour, answerMinute)
        }
        return Calendar.current
            .date(bySettingHour: hour, minute: minute, second: 0, of: .now) ?? .now
    }

    var body: some View {
        switch question.body {
        case .time:
            ClockTimePicker(
                selection: Binding {
                    selectedTime
                } set: {
                    select($0)
                }
            )
            .padding(.horizontal, -Spacing.lg)
            .accessibilityLabel(question.heading)
            .onAppear {
                // Record the default time so the question can be answered without touching the
                // clock.
                if store.answers[question.id] == nil { select(selectedTime) }
            }

        case let .single(options):
            optionList(options)
        }
    }

    private func select(_ date: Date) {
        store.send(
            .timeAnswerSelected(
                hour: Calendar.current.component(.hour, from: date),
                minute: Calendar.current.component(.minute, from: date)
            )
        )
    }

    private func optionList(_ options: [QuestionOption]) -> some View {
        ScrollView {
            VStack(spacing: Spacing.sm) {
                ForEach(options) { option in
                    OptionButton(isSelected: selectedOption == option.id, showsCheckmark: false) {
                        store.send(.singleAnswerSelected(option.id))
                    } label: {
                        Text(option.title)
                    }
                }
            }
            .padding(.vertical, Spacing.xs)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollClipDisabled() // Let the capsules' glass shadow show past the list's edge.
        .sensoryFeedback(.selection, trigger: selectedOption)
    }
}
