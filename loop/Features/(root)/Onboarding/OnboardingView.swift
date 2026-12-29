import ComposableArchitecture
import SwiftUI

struct OnboardingView: View {
    let store: StoreOf<OnboardingFeature>

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The task list scrolls under the floating arrow, which tucks away until scrolling stops.
    @State private var isScrolling = false

    /// The alarm and app steps show their own permission screen, without navigation bars,
    /// while access is off (alarm) or not yet granted (apps).
    private var showsBars: Bool {
        switch store.step {
        case .alarm: store.alarm.authorizationStatus != .denied
        case .apps: store.appBlocking.authorizationStatus == .authorized
        default: true
        }
    }

    /// The app picker fills the screen down to its own search field, so its arrow sits in the top
    /// bar.
    private var showsArrowInTopBar: Bool { store.step == .apps }

    private var morph: Animation? { reduceMotion ? nil : .smooth(duration: 0.4) }

    private var canGoBack: Bool {
        showsBars && !store.isCompleted && !store.alarm.isSaving && store.currentStep > 0
    }

    private var canContinue: Bool {
        switch store.step {
        case .questions:
            store.answers[store.question.id] != nil
        case .alarm: store.alarm.authorizationStatus != .requesting
        case .apps: store.appBlocking.errorMessage == nil
        case .tasks: !store.selectedTaskIDs.isEmpty
        case .morningWindow, .summary: true
        }
    }

    private var isBusy: Bool {
        store.alarm.isSaving || store.alarm.authorizationStatus == .requesting
    }

    private var continueTitle: String {
        switch store.step {
        case .alarm: "Set Alarm"
        case .summary: "Finish"
        default: "Continue"
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.sm) {
                if showsBars {
                    HStack(spacing: Spacing.lg) {
                        Button {
                            store.send(.backTapped, animation: morph)
                        } label: {
                            Label("Back", image: "IconNavBack")
                        }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.app(.secondary, size: .icon))
                        .disabled(!canGoBack)

                        OnboardingProgressBar(
                            value: Double(store.currentStep) /
                                Double(OnboardingFeature.State.stepCount)
                        )

                        if showsArrowInTopBar {
                            continueButton(size: .icon)
                        }
                    }
                    .padding(.vertical, Spacing.sm)
                }

                ZStack(alignment: .top) {
                    page
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .id(store.currentStep)
                        .transition(
                            OnboardingPageTransition(
                                store: store, page: store.currentStep, reduceMotion: reduceMotion
                            )
                        )
                }
                .disabled(store.isCompleted)
                .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: store.currentStep)
            }
            // Permission screens bring their own margins.
            .safeAreaPadding(.horizontal, showsBars ? Spacing.lg : 0)
            .background(.backgroundPrimary)
            .tint(.controlTint)
            .onSwipeBack(isEnabled: canGoBack) { store.send(.backTapped) }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        }
    }

    /// Every step's heading, drawn in one place so it has the same size and position throughout.
    private var heading: (title: String, subtitle: String)? {
        switch store.step {
        case .questions: (store.question.heading, store.question.subHeading)

        case .alarm: showsBars ? ("Set your alarm", "") :
            nil // The permission screen has its own.
        case .apps: showsBars ? ("Choose distracting apps", "") :
            nil // The permission screen has its own.
        case .morningWindow: ("How long should apps stay locked?", "")

        case .tasks: ("Wake-up Tasks", "You'll get one each morning.")

        case .summary: ("Your morning", "")
        }
    }

    /// Steps that show the clock dials; their headings are centered and sized alike.
    private var isDialStep: Bool {
        switch store.step {
        case .questions: if case .time = store.question.body { true } else { false }
        case .alarm, .morningWindow: true
        case .apps, .tasks, .summary: false
        }
    }

    private var page: some View {
        VStack(spacing: store.step == .tasks ? Spacing.xs : Spacing.lg) {
            if let heading {
                OnboardingHeading(
                    title: heading.title,
                    subtitle: heading.subtitle,
                    isForDial: isDialStep
                )
            }
            pageContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .zIndex(-1) // Dial circles and scrolled rows pass behind the heading.
        }
        // In Figma the list headings sit higher than the question and dial ones.
        .padding(.top, showsBars && store.step != .tasks && store.step != .apps ? Spacing.lg : 0)
    }

    @ViewBuilder
    private var pageContent: some View {
        switch store.step {
        case .questions:
            QuestionsView(store: store)

        case .alarm:
            AlarmView(store: store.scope(state: \.alarm, action: \.alarm))

        case .apps:
            AppBlockingView(store: store.scope(state: \.appBlocking, action: \.appBlocking))

        case .morningWindow:
            ClockWheel(
                value: Binding(
                    get: { (store.morningWindowMin ?? .thirty).rawValue },
                    set: { minutes in
                        guard let duration = MorningLockDuration(rawValue: minutes) else { return }
                        store.send(.morningWindowSelected(duration))
                    }
                ),
                values: MorningLockDuration.allCases.map(\.rawValue),
                label: "App lock duration",
                axis: .horizontal,
                wraps: false,
                unit: "min"
            )
            .accessibilityIdentifier("morning-window-picker")
            .padding(.horizontal, -Spacing.lg)

        case .tasks:
            TasksView(store: store, isScrolling: $isScrolling)

        case .summary:
            OnboardingSummary(store: store)
        }
    }

    @ViewBuilder
    private var bottomBar: some View {
        let showsArrow = showsBars && !showsArrowInTopBar
        let isSummary = store.step == .summary
        if showsArrow || store.persistenceErrorMessage != nil {
            VStack(spacing: Spacing.sm) {
                if let message = store.persistenceErrorMessage {
                    Text(message)
                        .font(.callout)
                        .foregroundStyle(.danger)
                        .multilineTextAlignment(.center)
                }
                if showsArrow {
                    HStack(alignment: .center) {
                        if store.step == .alarm {
                            AlarmPreferencesView(store: store.scope(
                                state: \.alarm,
                                action: \.alarm
                            ))
                            .disabled(isBusy)
                        }
                        if !isSummary {
                            Spacer(minLength: 0)
                        }
                        let isTucked = isScrolling && store.step == .tasks
                        morphingContinueButton(isExpanded: isSummary)
                            .scaleEffect(isTucked ? 0.3 : 1)
                            .blur(radius: isTucked ? 8 : 0)
                            .opacity(isTucked ? 0 : 1)
                            .allowsHitTesting(!isTucked)
                            .animation(
                                reduceMotion ? .default : .smooth(duration: 0.3),
                                value: isTucked
                            )
                    }
                }
            }
            .padding(Spacing.lg)
        }
    }

    /// The round arrow that stretches into the full-width Finish on the summary step (and back).
    private func morphingContinueButton(isExpanded: Bool) -> some View {
        Button {
            store.send(isExpanded ? .finishTapped : .nextTapped, animation: morph)
        } label: {
            ZStack {
                if isExpanded {
                    Text("Finish")
                } else if isBusy {
                    ProgressView()
                } else {
                    Image("IconNavNext")
                }
            }
            .transition(.opacity)
        }
        .buttonStyle(OnboardingContinueButtonStyle(isExpanded: isExpanded))
        .accessibilityLabel(continueTitle)
        .disabled(!canContinue || isBusy || store.isCompleted)
    }

    private func continueButton(size: AppButtonStyle.Size) -> some View {
        Button {
            // Animated so the round arrow visibly stretches into Finish (and back).
            store.send(.nextTapped, animation: morph)
        } label: {
            if isBusy {
                ProgressView()
            } else {
                Label(continueTitle, image: "IconNavNext").labelStyle(.iconOnly)
            }
        }
        .buttonStyle(.app(size: size))
        .accessibilityLabel(continueTitle)
        .disabled(!canContinue || isBusy || store.isCompleted)
    }
}

#Preview {
    OnboardingView(store: Store(initialState: OnboardingFeature.State()) { OnboardingFeature() })
}

#Preview("Dark • Alarm") {
    OnboardingView(
        store: Store(
            initialState: OnboardingFeature.State(
                step: .alarm,
                alarm: AlarmFeature.State(authorizationStatus: .authorized)
            )
        ) { OnboardingFeature() }
    )
    .preferredColorScheme(.dark)
}

#Preview("Dark • Morning lock") {
    OnboardingView(
        store: Store(initialState: OnboardingFeature.State(step: .morningWindow)) {
            OnboardingFeature()
        }
    )
    .preferredColorScheme(.dark)
}
