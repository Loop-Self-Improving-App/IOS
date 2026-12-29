import ComposableArchitecture
import SwiftUI

struct PuzzleView: View {
    let store: StoreOf<MorningTaskFeature>

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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

        ZStack {
            if let puzzle = store.puzzle {
                question(puzzle)
                    .id(puzzle)
                    .transition(SlideTransition(reduceMotion: reduceMotion))
            }
        }
        .animation(.smooth(duration: 0.3), value: store.puzzle)
    }

    private func question(_ puzzle: Puzzle) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxl) {
            Text("\(puzzle.left) × \(puzzle.right) = ?")
                .font(.system(size: 52, weight: .semibold))

            LazyVGrid(
                columns: [GridItem(spacing: Spacing.sm), GridItem()],
                spacing: Spacing.sm
            ) {
                ForEach(puzzle.answers, id: \.self) { answer in
                    Button { store.send(.answerTapped(answer)) } label: {
                        Text("\(answer)").frame(height: 32)
                    }
                    .buttonStyle(.app(tint: .black, foreground: .white))
                }
            }
        }
    }
}
