import ComposableArchitecture
import SwiftUI

/// Picks the Wake-up Tasks the alarm can ask for; one is given each morning.
struct TasksView: View {
    let store: StoreOf<OnboardingFeature>
    /// Set while the list scrolls, so the host can tuck the arrow away.
    @Binding var isScrolling: Bool
    /// True once the rows have moved up under the heading; only then do they fade out at the top.
    @State private var isScrolledDown = false

    var body: some View {
        ScrollView {
            VStack(spacing: Spacing.sm) {
                ForEach(WakeUpTask.all) { task in
                    OptionButton(isSelected: store.selectedTaskIDs.contains(task.id)) {
                        store.send(.taskToggled(task.id))
                    } label: {
                        Image(task.icon)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 40, height: 40)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(task.title)
                                .font(.title3.weight(.medium))
                            Text(task.detail)
                                .font(.subheadline)
                                .opacity(0.7)
                        }
                        // One line each; shrink rather than wrap on zoomed screens or large text.
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    }
                }
            }
        }
        // Scrolls under the floating arrow; the bar's safe-area inset lets the last row clear it.
        .contentMargins(.top, Spacing.xs, for: .scrollContent)
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        // The glass rows grow when pressed; don't cut them off at the scroll view's sides.
        .scrollClipDisabled()
        .onScrollPhaseChange { _, phase in isScrolling = phase.isScrolling }
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > 0
        } action: { _, scrolledDown in
            isScrolledDown = scrolledDown
        }
        .mask {
            // Fade rows out under the heading once they scroll up, instead of cutting them off.
            VStack(spacing: 0) {
                LinearGradient(colors: [isScrolledDown ? .clear : .black, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: Spacing.lg)
                Color.black
            }
            // Wider than the list so the mask only fades the top, never the pressed rows' sides.
            .padding(.horizontal, -Spacing.lg)
            .ignoresSafeArea(edges: .bottom)
        }
        .sensoryFeedback(.selection, trigger: store.selectedTaskIDs)
    }
}
