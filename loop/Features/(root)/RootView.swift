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

    var body: some View {
        TabView(selection: $store.selectedTab.sending(\.tabSelected)) {
            Tab("Alarms", systemImage: "alarm", value: RootFeature.Tab.alarms) {
                NavigationStack {
                    AlarmsView(store: store.scope(state: \.alarms, action: \.alarms))
                }
            }

            Tab("Profile", systemImage: "person.crop.circle", value: RootFeature.Tab.profile) {
                NavigationStack {
                    HomeView(store: auth, user: user)
                        .navigationTitle("Profile")
                }
            }

            Tab("New Alarm", systemImage: "plus", value: RootFeature.Tab.add, role: Self.newAlarmRole) {
                Color.clear
            }
        }
        .tint(.orange)
        .sheet(isPresented: $store.isAddingAlarm.sending(\.addPresented)) {
            NewAlarmView(store: store.scope(state: \.newAlarm, action: \.newAlarm))
        }
    }

    /// iOS 27 gives the detached button to `.prominent` and keeps `.search` inline;
    /// iOS 26 detaches `.search`. Only one tab can have the detached button.
    private static var newAlarmRole: TabRole {
        #if compiler(>=6.4)
        if #available(iOS 27, *) {
            return .prominent
        }
        #endif
        return .search
    }
}

#Preview {
    RootView(
        store: Store(initialState: RootFeature.State()) { RootFeature() },
        auth: Store(initialState: AuthFeature.State()) { AuthFeature() },
        user: nil
    )
}
