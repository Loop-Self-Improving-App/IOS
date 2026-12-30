import SwiftUI

/// The shared scroll-backed clock dial. Values can wrap (time) or stop at either end (duration).
struct ClockWheel: View {
    @Binding var value: Int
    let values: [Int]
    let label: String
    var axis: Axis = .vertical
    var isMirrored = false
    var wraps = true
    var unit: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .largeTitle) private var textScale: CGFloat = 1
    @State private var selectedID: Int?
    @Namespace private var viewportSpace

    private static let cycleCount = 9
    private static let middleCycle = cycleCount / 2
    private var itemCount: Int { values.count * (wraps ? Self.cycleCount : 1) }
    private var selectionIndex: Int { values.firstIndex(of: value) ?? 0 }
    private var settlingAnimation: Animation? { reduceMotion ? nil : .snappy(duration: 0.2) }

    static func fontSize(width: CGFloat, height: CGFloat, textScale: CGFloat) -> CGFloat {
        ClockWheelLayout.fontSize(width: width, height: height, textScale: textScale)
    }

    var body: some View {
        GeometryReader { geometry in
            if dynamicTypeSize.isAccessibilitySize || geometry.size.height < 240 {
                Picker(label, selection: $value) {
                    ForEach(values, id: \.self) { number in
                        Text(unit.map { "\(number) \($0)" } ?? String(format: "%02d", number))
                            .tag(number)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                let layout = ClockWheelLayout(
                    size: geometry.size, axis: axis, isMirrored: isMirrored, textScale: textScale
                )
                ZStack {
                    Circle()
                        .fill(Color.surfacePrimary)
                        .frame(width: layout.radius * 2, height: layout.radius * 2)
                        .position(layout.center)
                        .accessibilityHidden(true)

                    ScrollViewReader { proxy in
                        ScrollView(axis == .vertical ? .vertical : .horizontal) {
                            if axis == .vertical {
                                LazyVStack(spacing: 0) { items(layout: layout) }
                                    .scrollTargetLayout()
                                    .padding(
                                        .vertical,
                                        (layout.scrollLength - layout.itemExtent) / 2
                                    )
                                    .background(ScrollsToTopDisabled())
                            } else {
                                LazyHStack(spacing: 0) { items(layout: layout) }
                                    .scrollTargetLayout()
                                    .padding(
                                        .horizontal,
                                        (layout.scrollLength - layout.itemExtent) / 2
                                    )
                            }
                        }
                        .scrollIndicators(.hidden)
                        .scrollTargetBehavior(.viewAligned(limitBehavior: .never, anchor: .center))
                        .scrollPosition(id: $selectedID, anchor: .center)
                        .onAppear {
                            let id = (wraps ? values.count * Self.middleCycle : 0) + selectionIndex
                            selectedID = id
                            proxy.scrollTo(id, anchor: .center)
                        }
                        .onChange(of: geometry.size) {
                            if let selectedID { proxy.scrollTo(selectedID, anchor: .center) }
                        }
                        .onScrollPhaseChange { _, phase in
                            guard phase == .idle else { return }
                            recenterIfNeeded()
                            guard let selectedID else { return }
                            withAnimation(settlingAnimation) { proxy.scrollTo(
                                selectedID,
                                anchor: .center
                            ) }
                        }
                        .onChange(of: value) {
                            guard let current = selectedID,
                                  wrapped(current) != selectionIndex else { return }
                            var delta = selectionIndex - wrapped(current)
                            if wraps {
                                if delta > values.count / 2 { delta -= values.count }
                                if delta < -values.count / 2 { delta += values.count }
                            }
                            withAnimation(settlingAnimation) { selectedID = current + delta }
                        }
                        .transaction { transaction in
                            // Initial positioning and page transitions must not animate the scroll
                            // offset.
                            if transaction
                                .animation != settlingAnimation { transaction.animation = nil }
                        }
                    }

                    if axis == .horizontal {
                        Capsule()
                            .fill(Color.textPrimary)
                            .frame(width: 3, height: 12)
                            .position(x: layout.center.x, y: layout.top + 20)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                    if let unit {
                        Text(unit)
                            .font(.callout)
                            .foregroundStyle(.textSecondary)
                            .position(
                                x: layout.selectedPoint.x,
                                y: layout.selectedPoint.y + layout.fontSize * 0.8
                            )
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .frame(width: layout.size.width, height: layout.size.height)
                .coordinateSpace(name: viewportSpace)
                .contentShape(Rectangle())
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(unit == nil ? String(format: "%02d", value) : "\(value) minutes")
        .accessibilityHint("Swipe up or down to adjust")
        .accessibilityAdjustableAction { direction in
            let delta: Int
            switch direction {
            case .increment: delta = 1
            case .decrement: delta = -1
            @unknown default: return
            }
            let index =
                wraps
                    ? wrapped(selectionIndex + delta) : min(
                        max(selectionIndex + delta, 0),
                        values.count - 1
                    )
            value = values[index]
        }
        .sensoryFeedback(.selection, trigger: value)
        .onChange(of: selectedID) { _, id in
            guard let id else { return }
            let selection = values[wrapped(id)]
            if value != selection { value = selection }
        }
    }

    private func items(layout: ClockWheelLayout) -> some View {
        ForEach(0 ..< itemCount, id: \.self) { index in
            ClockWheelItem(
                text: String(format: "%02d", values[wrapped(index)]),
                isSelected: index == selectedID,
                layout: layout,
                viewportSpace: viewportSpace
            )
        }
    }

    private func wrapped(_ index: Int) -> Int { (index % values.count + values.count) % values
        .count
    }

    private func recenterIfNeeded() {
        guard wraps, let id = selectedID,
              id < values.count || id >= values.count * (Self.cycleCount - 1)
        else { return }
        withTransaction(Transaction(animation: nil)) {
            selectedID = values.count * Self.middleCycle + wrapped(id)
        }
    }
}
