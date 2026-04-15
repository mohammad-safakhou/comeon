import SwiftData
import SwiftUI

@main
struct comeonApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [PlanRecord.self, DailyOccurrenceRecord.self])
    }
}
