import ComposableArchitecture
import SwiftUI

struct ConfirmationSheet: View {
    let icon: String
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    let actionTitle: LocalizedStringKey
    var isDisabled = false
    var errorMessage: String?
    let action: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        BottomSheet {
            Image(icon)
                .resizable()
                .frame(width: 48, height: 48)
                .padding(Spacing.xxl)
                .foregroundStyle(.textPrimary)
                .glassEffect(.regular, in: .circle)
                .accessibilityHidden(true)

            Text(title)
                .font(.title2.weight(.semibold))
                .foregroundStyle(.textPrimary)
                .accessibilityAddTraits(.isHeader)

            Text(message)
                .foregroundStyle(.textSecondary)
                .multilineTextAlignment(.center)

            if let errorMessage {
                Text(errorMessage).font(.callout).foregroundStyle(.danger)
                    .multilineTextAlignment(.center)
            }

            VStack(spacing: Spacing.sm) {
                Button(actionTitle, action: action)
                    .buttonStyle(.app(
                        tint: .buttonDestructiveFill,
                        foreground: .buttonDestructiveLabel
                    ))
                    .disabled(isDisabled)

                Button("Cancel") { dismiss() }
                    .buttonStyle(.app(.ghost))
            }
        }
    }
}

struct SignOutSheet: View {
    let store: StoreOf<AuthFeature>

    var body: some View {
        ConfirmationSheet(
            icon: "IconAppSignOut",
            title: "Sign out?",
            message: "Your alarms will stop on this phone. Your saved alarm settings will stay in your account.",
            actionTitle: "Sign out",
            isDisabled: store.isLoading,
            errorMessage: store.errorMessage,
            action: { store.send(.logout) }
        )
    }
}
