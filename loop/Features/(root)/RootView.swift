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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pose = TabIconPose()

    var body: some View {
        TabView(selection: $store.selectedTab.sending(\.tabSelected)) {
            Tab(value: RootFeature.Tab.alarms) {
                NavigationStack {
                    AlarmsView(store: store.scope(state: \.alarms, action: \.alarms)) {
                        store.send(.addAlarmTapped)
                    }
                }
                .tint(.controlTint)
            } label: {
                tabLabel("Alarms", icon: "IconAppAlarms", tab: .alarms)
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
                tabLabel("Profile", icon: "IconAppAccount", tab: .profile)
            }
        }
        // Restarts, and cancels the running one, each time another tab is picked.
        .task(id: store.selectedTab) { await animateIcon(of: store.selectedTab) }
        .sheet(item: $store.scope(state: \.editAlarm, action: \.editAlarm)) { store in
            NewAlarmView(store: store)
                .tint(.controlTint)
        }
        .tint(.controlTint)
    }

    private func tabLabel(_ title: LocalizedStringKey, icon: String, tab: RootFeature.Tab) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(uiImage: (store.selectedTab == tab ? pose : TabIconPose()).image(icon))
        }
    }

    private func animateIcon(of tab: RootFeature.Tab) async {
        pose = TabIconPose()
        guard !reduceMotion else { return }
        for target in tab == .alarms ? TabIconPose.ring : TabIconPose.bounce {
            for frame in pose.frames(to: target) {
                guard (try? await Task.sleep(for: .milliseconds(16))) != nil else { return }
                pose = frame
            }
        }
    }
}

#Preview {
    RootView(
        store: Store(initialState: RootFeature.State()) { RootFeature() },
        auth: Store(initialState: AuthFeature.State()) { AuthFeature() },
        user: nil
    )
}
