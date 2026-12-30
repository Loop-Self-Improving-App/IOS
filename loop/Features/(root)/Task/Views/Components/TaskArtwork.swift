import SwiftUI

struct TaskArtwork: View {
    let task: ServerTask

    private var fallbackSymbol: String {
        switch task.verificationType {
        case "step_count": "figure.walk"
        case "squat_count": "figure.strengthtraining.functional"
        case "puzzle_count": "brain.head.profile"
        case "timer": "figure.flexibility"
        default: "sun.max.fill"
        }
    }

    private var assetName: String {
        (task.assetKey as NSString).deletingPathExtension
    }

    var body: some View {
        Group {
            if UIImage(named: assetName) != nil {
                Image(assetName).resizable().renderingMode(.template).scaledToFit()
            } else {
                AsyncImage(url: AppEnvironment.current.assetBaseURL
                    .appending(path: task.assetKey))
                {
                    phase in
                    if let image = phase.image {
                        image.resizable().renderingMode(.template).scaledToFit()
                    } else {
                        Image(systemName: fallbackSymbol)
                            .resizable().scaledToFit().padding(4)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }
}
