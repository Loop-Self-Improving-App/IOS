//
//  NewAlarmView.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//
import ComposableArchitecture
import SwiftUI

/// The alarm editor sheet: the same clock and preferences as onboarding's alarm step, with a Save
/// button.
struct NewAlarmView: View {
    let store: StoreOf<AlarmFeature>

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: Spacing.lg) {
                AlarmView(store: store)

                if store.authorizationStatus != .denied {
                    HStack(alignment: .center) {
                        AlarmPreferencesView(store: store)
                        Spacer(minLength: 0)
                        Button {
                            store.send(.saveTapped)
                        } label: {
                            if store.isSaving {
                                ProgressView()
                            } else {
                                Text("Save")
                                    .frame(minHeight: 24) // 56 tall, like the round buttons.
                            }
                        }
                        .buttonStyle(.app)
                        .fixedSize()
                        .disabled(store.isSaving)
                    }
                }
            }
            .padding(store.authorizationStatus == .denied ? 0 : Spacing.lg)
            .navigationTitle(store.isNew ? "New Alarm" : "Edit Alarm")
            // The permission screen has its own way out: Skip for Now.
            .toolbarVisibility(
                store.authorizationStatus == .denied ? .hidden : .visible,
                for: .navigationBar
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .disabled(store.isSaving)
                }
            }
        }
        // The dials and buttons are coloured to sit on this, not on the lighter dark-mode sheet.
        .presentationBackground(Color.backgroundPrimary)
    }
}
