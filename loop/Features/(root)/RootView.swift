//
//  RootView.swift
//  loop
//
//  Created by Aleksander Ivanov on 09/12/2026.
//
import ComposableArchitecture
import SwiftUI

struct RootView: View {
    @Bindable var store: StoreOf<RootFeature>

    let auth: StoreOf<AuthFeature>
    let user: User?
    var onTestLock: () -> Void = {}

    @Environment(\.scenePhase) private var scenePhase
    @Namespace private var alarmEditor

    var body: some View {
        TabView(selection: $store.selectedTab.sending(\.tabSelected)) {
            Tab(value: RootFeature.Tab.alarms) {
                NavigationStack {
                    AlarmsView(
                        store: store.scope(state: \.alarms, action: \.alarms),
                        namespace: alarmEditor
                    ) {
                        store.send(.addAlarmTapped)
                    }
                }
                .tint(.controlTint)
            } label: {
                Label("Alarms", image: "IconAppAlarms")
            }

            Tab(value: RootFeature.Tab.profile) {
                NavigationStack {
                    ProfileView(
                        store: auth,
                        user: user,
                        tasks: store.scope(state: \.tasks, action: \.tasks)
                    )
                }
                .tint(.controlTint)
            } label: {
                Label("Profile", image: "IconAppAccount")
            }

            #if DEBUG
            // Starts the lock, then goes back to Alarms so it can be tapped again.
            Tab(value: RootFeature.Tab.testLock) {
                Color.clear.onAppear {
                    onTestLock()
                    store.send(.tabSelected(.alarms))
                }
            } label: {
                Label("Test lock", image: "IconAppLockedApps")
            }
            #endif
        }
        .task { store.send(.tasks(.task)) }
        .onChange(of: scenePhase) { _, phase in
            if phase != .inactive { store.send(.alarms(.sync)) }
        }
        .sheet(item: $store.scope(state: \.editAlarm, action: \.editAlarm)) { store in
            NewAlarmView(store: store)
                .tint(.controlTint)
                .navigationTransition(
                    .zoom(
                        sourceID: store.isNew ? "new" : store.alarm.id.uuidString,
                        in: alarmEditor
                    )
                )
        }
        .tint(.controlTint)
    }
}

#Preview {
    RootView(
        store: Store(initialState: RootFeature.State()) { RootFeature() },
        auth: Store(initialState: AuthFeature.State()) { AuthFeature() },
        user: nil
    )
}
