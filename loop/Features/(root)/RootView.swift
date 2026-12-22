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
            Tab("Alarms", image: "IconAppAlarms", value: RootFeature.Tab.alarms) {
                NavigationStack {
                    AlarmsView(store: store.scope(state: \.alarms, action: \.alarms))
                }
            }

            Tab("Profile", image: "IconAppAccount", value: RootFeature.Tab.profile) {
                NavigationStack {
                    ProfileView(
                        store: auth,
                        user: user,
                        tasks: store.scope(state: \.tasks, action: \.tasks),
                        onSelectAlarms: { store.send(.tabSelected(.alarms)) }
                    )
                }
            }
        }
        .tint(.brand)
    }
}

#Preview {
    RootView(
        store: Store(initialState: RootFeature.State()) { RootFeature() },
        auth: Store(initialState: AuthFeature.State()) { AuthFeature() },
        user: nil
    )
}
