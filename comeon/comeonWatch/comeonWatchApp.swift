import SwiftUI

@main
struct comeonWatchApp: App {
    @StateObject private var sessionStore = WatchSessionStore()

    var body: some Scene {
        WindowGroup {
            WatchTodayView()
                .environmentObject(sessionStore)
        }
    }
}
