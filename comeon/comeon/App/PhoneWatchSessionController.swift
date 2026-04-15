import Foundation
import SwiftData

#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

final class PhoneWatchSessionController: NSObject {
    static let shared = PhoneWatchSessionController()

    private var contextProvider: (() -> ModelContext?)?
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    func activate(contextProvider: @escaping () -> ModelContext?) {
        self.contextProvider = contextProvider

#if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }

        let session = WCSession.default
        session.delegate = self
        session.activate()
#endif
    }

    func pushSnapshot(using context: ModelContext) {
#if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }

        do {
            let payload = try AppDataCoordinator.watchPayload(context: context)
            let data = try encoder.encode(payload)
            try WCSession.default.updateApplicationContext(["payload": data])
        } catch {
            return
        }
#endif
    }

    private func handleActionData(_ data: Data) {
        guard let context = contextProvider?(), let action = try? decoder.decode(WatchTaskAction.self, from: data) else { return }

        Task { @MainActor in
            do {
                let status: OccurrenceStatus = action.kind == .done ? .done : .skipped
                try AppDataCoordinator.mark(planId: action.planId, date: action.date, status: status, context: context)
                pushSnapshot(using: context)
            } catch {
                return
            }
        }
    }
}

#if canImport(WatchConnectivity)
extension PhoneWatchSessionController: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        guard activationState == .activated, let context = contextProvider?() else { return }
        pushSnapshot(using: context)
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    func session(_ session: WCSession, didReceiveMessageData messageData: Data) {
        handleActionData(messageData)
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String : Any] = [:]) {
        guard let data = userInfo["action"] as? Data else { return }
        handleActionData(data)
    }
}
#endif
