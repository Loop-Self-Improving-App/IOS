import ComposableArchitecture
import FamilyControls
import Foundation
@testable import loop
import Testing

/// Navigation and local persistence. Every store starts offline, so nothing is uploaded.
@MainActor
struct OnboardingFeatureTests {
    private let defaults: UserDefaults
    private let clock = TestClock()

    init() throws {
        defaults = try #require(UserDefaults(suiteName: "loop.onboarding.tests.\(UUID())"))
    }

    private func makeStore(
        _ state: OnboardingFeature.State,
        withDependencies update: (inout DependencyValues) -> Void = { _ in }
    ) -> TestStoreOf<OnboardingFeature> {
        TestStore(initialState: state) {
            OnboardingFeature()
        } withDependencies: {
            $0.defaultAppStorage = defaults
            $0.continuousClock = clock
            update(&$0)
        }
    }

    // MARK: - Backend tasks

    @Test func tasksLoadInDisplayOrderWithoutChangingSavedSelections() async {
        let walk = task(id: 2, sortOrder: 2)
        let getUp = task(id: 1, sortOrder: 1)
        let inactive = task(id: 3, sortOrder: 0, isActive: false)
        let response = [walk, inactive, getUp]
        let store = makeStore(OnboardingFeature.State(
            selectedTaskIDs: ["walk"],
            isConnected: false
        )) {
            $0[TasksAPI.self].list = { response }
        }

        await store.send(.tasksRequested) {
            $0.isLoadingTasks = true
        }
        await store.receive(.tasksLoaded(response)) {
            $0.isLoadingTasks = false
            $0.hasLoadedTasks = true
            $0.tasks = [getUp, walk]
        }

        #expect(store.state.selectedTaskIDs == ["walk"])

        // Returning to the screen reuses the loaded catalog.
        await store.send(.tasksRequested)
    }

    @Test func failedTaskLoadingCanBeRetried() async {
        let attempts = LockIsolated(0)
        let message = "Could not load tasks. Please try again."
        let store = makeStore(OnboardingFeature.State(isConnected: false)) {
            $0[TasksAPI.self].list = {
                let attempt = attempts.withValue { count in
                    count += 1
                    return count
                }
                if attempt == 1 { throw APIClient.Failure.httpStatus(500) }
                return []
            }
        }

        await store.send(.tasksRequested) {
            $0.isLoadingTasks = true
        }
        await store.receive(.tasksFailed(message)) {
            $0.isLoadingTasks = false
            $0.tasksErrorMessage = message
        }
        await store.send(.tasksRequested) {
            $0.isLoadingTasks = true
            $0.tasksErrorMessage = nil
        }
        await store.receive(.tasksLoaded([])) {
            $0.isLoadingTasks = false
            $0.hasLoadedTasks = true
        }

        #expect(attempts.value == 2)
    }

    @Test func taskLoadingDoesNotStartAnotherRequestWhileLoading() async {
        let store = makeStore(OnboardingFeature.State(isLoadingTasks: true, isConnected: false))

        await store.send(.tasksRequested)
    }

    private func task(id: Int, sortOrder: Int, isActive: Bool = true) -> ServerTask {
        ServerTask(
            id: id,
            slug: id == 1 ? "get-up" : "walk",
            name: id == 1 ? "Get Up" : "Walk",
            summary: "Walk 20 steps",
            description: "Walk 20 steps with your phone. Reach the step goal to unlock your apps.",
            assetKey: "TaskGetUp.png",
            verificationType: "step_count",
            defaultTarget: 20,
            targetUnit: "steps",
            isActive: isActive,
            sortOrder: sortOrder,
            createdAt: Date(timeIntervalSince1970: 0)
        )
    }

    // MARK: - Navigation and persistence

    @Test func backAtTheFirstQuestionDoesNothing() async {
        let store = makeStore(OnboardingFeature.State())
        await store.send(.backTapped)
    }

    @Test func alarmStepAdvancesOnlyAfterTheFeatureSaves() async {
        let store = makeStore(
            OnboardingFeature.State(
                step: .alarm,
                alarm: AlarmFeature.State(authorizationStatus: .authorized, isSaving: true),
                isConnected: false
            )
        )

        let alarm = store.state.alarm.alarm
        await store.send(.alarm(.saveSucceeded)) {
            $0.alarm.isSaving = false
            $0.alarm.$saved.withLock { $0.save(alarm) }
        }
        await store.receive(.alarm(.delegate(.saved))) {
            $0.step = .apps
            $0.pendingSync = .update
        }
        #expect(store.state.draft.alarm == alarm)

        await store.send(.backTapped) {
            $0.isNavigatingBack = true
            $0.step = .alarm
        }
        // Saving again must replace this alarm, so going back keeps its ID.
        #expect(store.state.alarm.alarm == alarm)
    }

    @Test func navigationWaitsForAnInFlightSave() async {
        let store = makeStore(
            OnboardingFeature.State(step: .alarm, alarm: AlarmFeature.State(isSaving: true))
        )

        await store.send(.backTapped)
        await store.send(.nextTapped)
    }

    @Test func appSelectionSurvivesStepNavigation() async {
        let selection = AppSelection(encodedSelection: Data("saved-selection".utf8))
        let store = makeStore(
            OnboardingFeature.State(
                step: .apps,
                appBlocking: AppBlockingFeature.State(
                    authorizationStatus: .authorized, savedSelection: selection
                ),
                isConnected: false
            )
        )

        await store.send(.nextTapped) {
            $0.step = .morningWindow
            $0.pendingSync = .update
        }
        await store.send(.backTapped) {
            $0.isNavigatingBack = true
            $0.step = .apps
        }
        #expect(store.state.appBlocking.savedSelection == selection)
    }

    @Test func featureSkipDelegatesControlTheFlow() async {
        let store = makeStore(OnboardingFeature.State(step: .apps, isConnected: false))

        await store.send(.appBlocking(.permissionSkipped))
        await store.receive(.appBlocking(.delegate(.skipped))) {
            $0.step = .morningWindow
            $0.pendingSync = .update
        }
        await store.send(.nextTapped) {
            $0.step = .tasks
            $0.morningWindowMin = .thirty
        }
        await store.send(.nextTapped) // No task picked yet.
        await store.send(.taskToggled("walk")) { $0.selectedTaskIDs = ["walk"] }
        await store.send(.nextTapped) {
            $0.step = .summary
        }
        await store.send(.finishTapped) {
            $0.pendingSync = .complete
            $0.isCompleted = true
        }
        await store.receive(.delegate(.completed))
        #expect(defaults.data(forKey: OnboardingFeature.draftKey) != nil)
        #expect(OnboardingFeature.State.restored(from: defaults).isCompleted)
    }

    @Test func answersAndNavigationAreSavedImmediately() async throws {
        let store = makeStore(OnboardingFeature.State(isConnected: false))

        await store.send(.singleAnswerSelected("build-routine")) {
            $0.answers["morning-goal"] = .single("build-routine")
        }
        #expect(store.state.pendingSync == nil, "Answering alone does not upload")
        let answerData = try #require(defaults.data(forKey: OnboardingFeature.draftKey))
        #expect(try JSONDecoder().decode(OnboardingDraft.self, from: answerData) == store.state
            .draft)

        await store.send(.nextTapped) {
            $0.questionIndex = 1
            $0.pendingSync = .update
        }
        await store.send(.timeAnswerSelected(hour: 6, minute: 30)) {
            $0.answers["workday-wake-time"] = .time(hour: 6, minute: 30)
        }
        let restored = OnboardingFeature.State.restored(from: defaults)
        #expect(restored.questionIndex == 1)
        #expect(restored.answers["morning-goal"] == .single("build-routine"))
    }

    @Test func pickingASingleAnswerStaysOnTheQuestion() async {
        let store = makeStore(OnboardingFeature.State(isConnected: false))

        await store.send(.singleAnswerSelected("get-up-on-time")) {
            $0.answers["morning-goal"] = .single("get-up-on-time")
        }
        await store.send(.singleAnswerSelected("build-routine")) {
            $0.answers["morning-goal"] = .single("build-routine")
        }
        #expect(store.state.questionIndex == 0)
    }

    @Test func theAlarmStartsAtTheWorkdayWakeUpTime() async {
        var state = OnboardingFeature.State(
            questionIndex: Question.all.count - 1,
            isConnected: false
        )
        state.answers[Question.wakeTimeID] = .time(hour: 6, minute: 30)
        let store = makeStore(state)

        await store.send(.nextTapped) {
            $0.step = .alarm
            $0.alarm.alarm.hour = 6
            $0.alarm.alarm.minute = 30
            $0.alarm.hasInitializedTime = true
            $0.pendingSync = .update
        }
    }

    @Test func summaryRowsJumpBackToTheirStep() async {
        let store = makeStore(OnboardingFeature.State(step: .summary, isConnected: false))

        await store.send(.editTapped(.apps)) {
            $0.step = .apps
            $0.isNavigatingBack = true
        }
        await store.send(.editTapped(.apps))
    }

    @Test func tasksToggleAndSurviveARelaunch() async {
        let store = makeStore(OnboardingFeature.State(step: .tasks, isConnected: false))

        await store.send(.taskToggled("walk")) { $0.selectedTaskIDs = ["walk"] }
        await store.send(.taskToggled("mental")) { $0.selectedTaskIDs = ["walk", "mental"] }
        await store.send(.taskToggled("walk")) { $0.selectedTaskIDs = ["mental"] }
        #expect(OnboardingFeature.State.restored(from: defaults).selectedTaskIDs == ["mental"])
    }

    @Test func reopeningRestoresFeatureDraftsWithoutRestoringTransientState() throws {
        let selection = FamilyActivitySelection(includeEntireCategory: true)
        var original = OnboardingFeature.State(step: .apps)
        original.questionIndex = 3
        original.answers["morning-goal"] = .single("build-routine")
        original.answers["workday-wake-time"] = .time(hour: 6, minute: 30)
        original.selectedTaskIDs = ["walk", "mental"]
        original.alarm.alarm.label = "Morning"
        original.alarm.isSaving = true
        original.appBlocking.savedSelection = try AppSelection(
            encodedSelection: JSONEncoder().encode(selection)
        )
        original.appBlocking.authorizationStatus = .requesting
        try defaults.set(JSONEncoder().encode(original.draft), forKey: OnboardingFeature.draftKey)
        try defaults.set(JSONEncoder().encode(selection), forKey: OnboardingFeature.appsKey)

        let restored = OnboardingFeature.State.restored(from: defaults)
        #expect(restored.draft == original.draft)
        #expect(restored.appBlocking.selection == selection)
        #expect(restored.alarm.isSaving == false)
        #expect(restored.appBlocking.authorizationStatus != .requesting)
    }

    @Test func childFeatureChangesUpdateTheSavedDraft() async {
        let store = makeStore(OnboardingFeature.State(step: .alarm, isConnected: false))

        let alarm = store.state.alarm.alarm
        await store.send(.alarm(.saveSucceeded)) {
            $0.alarm.$saved.withLock { $0.save(alarm) }
        }
        await store.receive(.alarm(.delegate(.saved))) {
            $0.step = .apps
            $0.pendingSync = .update
        }
        store.exhaustivity = .off
        await store.send(.appBlocking(.selectionChanged(FamilyActivitySelection())))

        let restored = OnboardingFeature.State.restored(from: defaults)
        #expect(restored.step == .apps)
        #expect(restored.alarm.alarm == alarm)
        #expect(restored.appBlocking.savedSelection != nil)
        #expect(
            restored.appBlocking.savedSelection == store.state.appBlocking.savedSelection
        )
    }

    @Test func chosenAppsStayAfterOnboardingAndBelongToOneUser() throws {
        let selection = FamilyActivitySelection(includeEntireCategory: true)
        try defaults.set(
            JSONEncoder().encode(selection),
            forKey: "user.42.\(OnboardingFeature.appsKey)"
        )

        let finished = OnboardingFeature.State.restored(
            from: defaults, userID: 42, isCompleted: true
        )
        #expect(finished.appBlocking.selection == selection)

        let otherUser = OnboardingFeature.State.restored(
            from: defaults, userID: 7, isCompleted: true
        )
        #expect(otherUser.appBlocking.savedSelection == nil)
    }

    @Test func invalidDraftStartsFreshWithoutCrashing() {
        defaults.set(Data("invalid-json".utf8), forKey: OnboardingFeature.draftKey)
        let restored = OnboardingFeature.State.restored(from: defaults)

        #expect(restored.step == .questions)
        #expect(restored.questionIndex == 0)
        #expect(restored.answers.isEmpty)
        #expect(restored.persistenceErrorMessage != nil)
    }

    @Test(arguments: [-20, 999])
    func restoredQuestionIndexIsClamped(index: Int) throws {
        try defaults.set(
            JSONEncoder().encode(OnboardingDraft(questionIndex: index)),
            forKey: OnboardingFeature.draftKey
        )

        let restored = OnboardingFeature.State.restored(from: defaults)
        #expect(Question.all.indices.contains(restored.questionIndex))
    }
}
