import Combine
import Foundation
import SwiftUI

#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

final class WatchSessionStore: NSObject, ObservableObject {
    @Published private(set) var items: [TodayTaskItem] = []
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var isReachable = false

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    override init() {
        super.init()
        activateSession()
    }

    func sendAction(for item: TodayTaskItem, status: OccurrenceStatus) {
        let kind: WatchTaskAction.Kind = status == .done ? .done : .skipped
        let action = WatchTaskAction(planId: item.planId, date: item.date, kind: kind)

        guard let data = try? encoder.encode(action) else { return }

#if canImport(WatchConnectivity)
        let session = WCSession.default
        if session.isReachable {
            session.sendMessageData(data, replyHandler: nil)
        } else {
            session.transferUserInfo(["action": data])
        }
#endif

        updateLocalStatus(for: item, status: status)
    }

    private func updateLocalStatus(for item: TodayTaskItem, status: OccurrenceStatus) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }

        items[index].status = status
        if status == .done {
            items[index].completedAt = .now
            items[index].skippedAt = nil
        } else if status == .skipped {
            items[index].completedAt = nil
            items[index].skippedAt = .now
        }
    }

    private func activateSession() {
#if canImport(WatchConnectivity)
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
#endif
    }

    private func applyPayloadData(_ data: Data) {
        guard let payload = try? decoder.decode(WatchTodayPayload.self, from: data) else { return }

        Task { @MainActor in
            items = payload.items.sorted { lhs, rhs in
                if lhs.dayPart.sortOrder != rhs.dayPart.sortOrder {
                    return lhs.dayPart.sortOrder < rhs.dayPart.sortOrder
                }
                if rank(lhs.status) != rank(rhs.status) {
                    return rank(lhs.status) < rank(rhs.status)
                }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            lastUpdated = payload.generatedAt
        }
    }

    private func rank(_ status: OccurrenceStatus) -> Int {
        switch status {
        case .pending: 0
        case .done: 1
        case .skipped: 2
        case .missed: 3
        }
    }
}

#if canImport(WatchConnectivity)
extension WatchSessionStore: WCSessionDelegate {
    func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor in
            isReachable = session.isReachable
        }

        if let data = session.receivedApplicationContext["payload"] as? Data {
            applyPayloadData(data)
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            isReachable = session.isReachable
        }
    }

    func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String : Any]) {
        guard let data = applicationContext["payload"] as? Data else { return }
        applyPayloadData(data)
    }
}
#endif
