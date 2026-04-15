import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var refreshController = AppRefreshController()

    var body: some View {
        TabView {
            TodayView(refreshController: refreshController)
                .tabItem {
                    Label("Today", systemImage: "checklist")
                }

            PlansView(refreshController: refreshController)
                .tabItem {
                    Label("Plans", systemImage: "repeat.circle")
                }

            HistoryView()
                .tabItem {
                    Label("History", systemImage: "clock.arrow.circlepath")
                }
        }
        .task {
            PhoneWatchSessionController.shared.activate { modelContext }
            await refreshController.refresh(using: modelContext)
        }
        .onChange(of: scenePhase) {
            guard scenePhase == .active else { return }

            Task {
                await refreshController.refresh(using: modelContext)
            }
        }
        .alert("Sync Error", isPresented: Binding(
            get: { refreshController.lastErrorMessage != nil },
            set: { newValue in
                if !newValue {
                    refreshController.lastErrorMessage = nil
                }
            }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(refreshController.lastErrorMessage ?? "")
        }
    }
}
