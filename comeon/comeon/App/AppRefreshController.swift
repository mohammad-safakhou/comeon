import Combine
import Foundation
import SwiftData

@MainActor
final class AppRefreshController: ObservableObject {
    @Published var lastErrorMessage: String?

    func refresh(using context: ModelContext) async {
        do {
            try AppDataCoordinator.refreshState(context: context)
            try await NotificationScheduler.shared.refresh(using: context)
            PhoneWatchSessionController.shared.pushSnapshot(using: context)
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }
}
