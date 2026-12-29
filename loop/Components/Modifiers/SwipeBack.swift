import SwiftUI

extension View {
    func onSwipeBack(isEnabled: Bool = true, perform action: @escaping () -> Void) -> some View {
        contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { value in
                        guard isEnabled, value.startLocation.x < 40, value.translation.width > 80,
                              abs(value.translation.height) < 80 else { return }

                        action()
                    }
            )
    }
}
