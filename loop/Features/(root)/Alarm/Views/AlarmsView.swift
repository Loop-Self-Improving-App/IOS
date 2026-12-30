//
//  AlarmsView.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//

import ComposableArchitecture
import SwiftUI

struct AlarmsView: View {
    let store: StoreOf<AlarmsFeature>
    /// The editor grows out of the plus button or the tapped alarm.
    let namespace: Namespace.ID
    let onAdd: () -> Void

    var body: some View {
        content
            .screenTitle("Alarms")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onAdd) {
                        Label("New Alarm", image: "IconNavAdd")
                    }
                    .tint(.textPrimary)
                }
                .matchedTransitionSource(id: "new", in: namespace)
            }
            .task { store.send(.sync) }
            .refreshable { await store.send(.sync).finish() }
    }

    @ViewBuilder
    private var content: some View {
        if store.alarms.isEmpty, !store.saved.isRestored, let message = store.errorMessage {
            ContentUnavailableView {
                Label("Couldn't load alarms", systemImage: "wifi.exclamationmark")
            } description: {
                Text(message)
            } actions: {
                Button("Try Again") { store.send(.sync) }
                    .buttonStyle(.app)
            }
        } else if store.alarms.isEmpty, !store.saved.isRestored {
            ProgressView("Loading alarms…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if store.alarms.isEmpty {
            ContentUnavailableView {
                Label {
                    Text("No alarms yet")
                } icon: {
                    Image("IconAppAlarms")
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(.textPrimary)
                        .frame(width: 48, height: 48)
                        .frame(width: 96, height: 96)
                        .glassEffect(.regular, in: .circle)
                }
            } description: {
                Text("Alarms you set will show up here.")
            }
        } else {
            List {
                if let message = store.errorMessage {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.danger)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }
                ForEach(store.alarms) { alarm in
                    AlarmRow(
                        alarm: alarm,
                        onTap: { store.send(.alarmTapped(alarm)) },
                        isOn: Binding(
                            get: { alarm.isEnabled },
                            set: { store.send(.enabledToggled(id: alarm.id, isOn: $0)) }
                        )
                    )
                    .matchedTransitionSource(id: alarm.id.uuidString, in: namespace) {
                        $0.clipShape(.rect(cornerRadius: 28))
                    }
                    .listRowInsets(
                        EdgeInsets(top: 0, leading: Spacing.lg, bottom: 0, trailing: Spacing.lg)
                    )
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            store.send(.deleteSwiped(id: alarm.id))
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(.buttonDestructiveFill)
                    }
                }
            }
            .listStyle(.plain)
            .listRowSpacing(Spacing.md)
            .contentMargins(.top, Spacing.sm, for: .scrollContent)
            .scrollContentBackground(.hidden)
            .background(.backgroundPrimary)
        }
    }
}

#Preview {
    @Previewable @Namespace var namespace
    @Shared(.savedAlarms) var saved = SavedAlarms(
        alarms: [
            Alarm(
                hour: 6, minute: 30, repeatDays: [
                    .monday,
                    .tuesday,
                    .wednesday,
                    .thursday,
                    .friday,
                ],
                label: "Work"
            ),
            Alarm(hour: 9, repeatDays: [.saturday, .sunday], sound: .birds, snoozeEnabled: false),
        ],
        isRestored: true
    )

    NavigationStack {
        AlarmsView(
            store: Store(initialState: AlarmsFeature.State()) { AlarmsFeature() },
            namespace: namespace,
            onAdd: {}
        )
    }
}
