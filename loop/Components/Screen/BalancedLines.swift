import SwiftUI

/// Wraps text so all its lines are about equally long, without adding lines.
nonisolated struct BalancedLines: Layout {
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache _: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        guard let width = proposal.width, width.isFinite, width > 0
        else { return text.sizeThatFits(proposal) }

        let height = text.sizeThatFits(ProposedViewSize(width: width, height: nil)).height
        var tooNarrow = width / 2
        var fits = width
        while fits - tooNarrow > 1 {
            let middle = (fits + tooNarrow) / 2
            if text.sizeThatFits(ProposedViewSize(width: middle, height: nil)).height > height {
                tooNarrow = middle
            } else {
                fits = middle
            }
        }
        return CGSize(width: fits, height: height)
    }

    func placeSubviews(
        in bounds: CGRect, proposal _: ProposedViewSize, subviews: Subviews, cache _: inout ()
    ) {
        subviews.first?.place(
            at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: nil)
        )
    }
}
