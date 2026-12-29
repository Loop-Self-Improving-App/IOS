import ComposableArchitecture
import SwiftUI

@main
struct LoopApp: App {
    @Dependency(\.context) private var context

    var body: some Scene {
        WindowGroup {
            if context == .test {
                Color.clear
            } else {
                AppView(
                    store: Store(initialState: AppFeature.State()) { AppFeature() }
                )
            }
        }
    }
}

struct AppView: View {
    let store: StoreOf<AppFeature>

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        Group {
            switch store.route {
            case .splash:
                SplashView { store.send(.splashFinished) }
            case .auth:
                LandingView(store: store.scope(state: \.auth, action: \.auth))
            case .loadingUser:
                loadingUser
            case .onboarding:
                OnboardingView(
                    store: store
                        .scope(state: \.onboarding, action: \.onboarding)
                )
            case .root:
                RootView(
                    store: store.scope(state: \.root, action: \.root),
                    auth: store.scope(state: \.auth, action: \.auth),
                    user: store.user,
                    onTestLock: testLock
                )
            }
        }
        .foregroundStyle(.textPrimary)
        .tint(.controlTint)
        .overlay {
            ZStack {
                if store.morningLock.endsAt != nil {
                    MorningLockView(
                        store: store
                            .scope(state: \.morningLock, action: \.morningLock)
                    )
                    .foregroundStyle(.textPrimary)
                    .transition(.opacity)
                }
            }
            .animation(.smooth(duration: 0.3), value: store.morningLock.endsAt != nil)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.send(.onboarding(.syncPending)) }
        }
    }

    /// Debug only: starts the lock by hand until the alarm does it (KAN-83).
    private func testLock() {
        let selection = store.onboarding.appBlocking.savedSelection
            ?? AppSelection(encodedSelection: Data())
        let duration = store.onboarding.morningWindowMin ?? .thirty
        store.send(.morningLock(.lock(selection, duration)))
    }

    private var loadingUser: some View {
        VStack(spacing: Spacing.md) {
            if let message = store.userError {
                Text(message)
                Button("Retry") { store.send(.retryUserFetch) }
                    .buttonStyle(.app)
                Button("Sign in again") { store.send(.auth(.sessionExpired)) }
                    .buttonStyle(.app(.secondary))
                if store.auth.isLoading {
                    ProgressView("Clearing saved token…")
                }
                if let error = store.auth.errorMessage {
                    Text(error).foregroundStyle(.danger)
                }
            } else {
                ProgressView("Loading your account…")
            }
        }
        .multilineTextAlignment(.center)
        .disabled(store.auth.isLoading)
        .padding(Spacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.backgroundPrimary)
    }
}
