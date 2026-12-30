import ComposableArchitecture
import SwiftUI

struct PuzzleView: View {
    let store: StoreOf<MorningTaskFeature>

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0 ..< store.task.defaultTarget, id: \.self) { index in
                Rectangle()
                    .fill(.taskSurface)
                    .overlay {
                        Rectangle()
                            .fill(.black)
                            .scaleEffect(x: index < store.progress ? 1 : 0, anchor: .leading)
                    }
                    .frame(height: 6)
            }
        }
        .animation(.smooth(duration: 0.4), value: store.progress)
        .sensoryFeedback(.success, trigger: store.progress)
        .accessibilityElement()
        .accessibilityLabel("\(store.progress) of \(store.task.defaultTarget) solved")

        if let puzzle = store.puzzle {
            // The numbers roll to the next puzzle; the buttons stay where they are.
            VStack(alignment: .leading, spacing: Spacing.xxl) {
                Text("\(puzzle.left) × \(puzzle.right) = ?")
                    .font(.system(size: 52, weight: .semibold))
                    .monospacedDigit()

                LazyVGrid(
                    columns: [GridItem(spacing: Spacing.sm), GridItem()],
                    spacing: Spacing.sm
                ) {
                    ForEach(puzzle.answers.indices, id: \.self) { index in
                        Button { store.send(.answerTapped(puzzle.answers[index])) } label: {
                            Text("\(puzzle.answers[index])")
                                .monospacedDigit()
                                .frame(height: 32)
                        }
                        .buttonStyle(.app(tint: .black, foreground: .white))
                    }
                }
            }
            .contentTransition(.numericText())
            .animation(.smooth(duration: 0.4), value: puzzle)
        }
    }
}
