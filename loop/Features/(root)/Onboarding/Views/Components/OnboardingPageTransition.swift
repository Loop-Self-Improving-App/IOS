import ComposableArchitecture
import SwiftUI

/// Slides pages in the direction of travel. A page that is leaving reads the store to learn
/// where the flow is going, so going back never reuses the page's old forward direction.
struct OnboardingPageTransition: Transition {
    let store: StoreOf<OnboardingFeature>
    let page: Int
    let reduceMotion: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .offset(x: horizontalOffset(for: phase))
            .opacity(phase.isIdentity ? 1 : 0)
    }

    func horizontalOffset(for phase: TransitionPhase) -> CGFloat {
        guard !phase.isIdentity, !reduceMotion else { return 0 }
        let movesRight = phase == .willAppear ? !store.isNavigatingBack : store.currentStep < page
        return movesRight ? Spacing.lg : -Spacing.lg
    }
}
