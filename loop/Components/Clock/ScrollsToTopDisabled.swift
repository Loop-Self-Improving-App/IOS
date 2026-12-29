import SwiftUI
import UIKit

/// Keeps a clock wheel from jumping to its first value when the status bar is tapped.
struct ScrollsToTopDisabled: UIViewRepresentable {
    func makeUIView(context _: Context) -> UIView { UIView() }

    func updateUIView(_ view: UIView, context _: Context) {
        DispatchQueue.main.async {
            var parent = view.superview
            while let current = parent, !(current is UIScrollView) { parent = current.superview }
            (parent as? UIScrollView)?.scrollsToTop = false
        }
    }
}
