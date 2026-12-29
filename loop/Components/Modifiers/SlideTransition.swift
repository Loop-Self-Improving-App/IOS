import SwiftUI

/// Slides the next page in from the right while the old one leaves to the left, like onboarding.
struct SlideTransition: Transition {
    let reduceMotion: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .offset(x: reduceMotion ? 0 : CGFloat(-phase.value) * Spacing.lg)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}
