import SwiftUI
import UserNotifications

struct NotificationPreferencesRow: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @State private var authorizationStatus: UNAuthorizationStatus?
    @State private var isRequestingAuthorization = false
    @State private var isShowingError = false
    @State private var errorMessage = ""

    private var statusTitle: LocalizedStringKey? {
        if isRequestingAuthorization { return "Updating…" }
        guard let authorizationStatus else { return nil }
        return switch authorizationStatus {
        case .notDetermined: "Not set"
        case .denied: "Off"
        case .authorized: "On"
        case .provisional: "Quiet"
        case .ephemeral: "Temporary"
        @unknown default: nil
        }
    }

    var body: some View {
        Button {
            Task { await openNotificationPreferences() }
        } label: {
            ProfileSettingLabel(
                title: "Notifications",
                subtitle: "Manage alerts on this device",
                icon: Image("IconAppNotifications"),
                value: statusTitle,
                showsDisclosure: true
            )
        }
        .disabled(isRequestingAuthorization)
        .task(id: scenePhase) {
            if scenePhase == .active {
                await refreshStatus()
            }
        }
        .alert("Notifications", isPresented: $isShowingError) {
        } message: {
            Text(errorMessage)
        }
    }

    private func refreshStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        guard !Task.isCancelled else { return }
        authorizationStatus = settings.authorizationStatus
    }

    private func openNotificationPreferences() async {
        guard !isRequestingAuthorization else { return }
        isRequestingAuthorization = true
        defer { isRequestingAuthorization = false }

        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()

        if settings.authorizationStatus == .notDetermined {
            do {
                _ = try await center.requestAuthorization(options: [.alert, .sound, .badge])
                await refreshStatus()
            } catch {
                errorMessage = "Couldn’t request notification access. Please try again."
                isShowingError = true
            }
        } else if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
            openURL(url) { accepted in
                if !accepted {
                    errorMessage = "Couldn’t open Settings. You can manage notifications in your phone’s Settings app."
                    isShowingError = true
                }
            }
        }
    }
}
