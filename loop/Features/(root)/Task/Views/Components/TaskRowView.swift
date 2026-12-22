import SwiftUI

struct TaskRowView: View {
    let task: ServerTask
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        OptionButton(isSelected: isSelected, action: action) {
            TaskArtwork(task: task)
                .frame(width: 40, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(task.name).font(.title3.weight(.medium))
                Text(task.summary).font(.subheadline)
                    .foregroundStyle(isSelected ? Color.selectionSelectedDetail : .selectionDetail)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(task.name), \(task.summary)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityHint("Show task details and change selection")
    }
}
