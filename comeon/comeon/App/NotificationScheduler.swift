import Foundation
import SwiftData
import UserNotifications

@MainActor
final class NotificationScheduler {
    static let shared = NotificationScheduler()

    func refresh(using context: ModelContext, now: Date = .now, calendar: Calendar = .current) async throws {
        let center = UNUserNotificationCenter.current()
        let granted = try await requestAuthorizationIfNeeded(center: center)
        guard granted else { return }

        center.removeAllPendingNotificationRequests()

        let plans = try AppDataCoordinator.fetchPlans(context: context)
        let end = calendar.date(byAdding: .day, value: 60, to: now) ?? now

        for plan in plans where plan.isActive {
            for dueDate in ScheduleEngine.dueDates(for: plan.snapshot(), through: end, calendar: calendar) {
                guard dueDate >= ScheduleEngine.normalizedDay(now, calendar: calendar) else { continue }

                var components = calendar.dateComponents([.year, .month, .day], from: dueDate)
                components.hour = plan.dayPart.reminderHour
                components.minute = plan.dayPart.reminderMinute

                let content = UNMutableNotificationContent()
                content.title = plan.title
                content.body = "Scheduled for \(plan.dayPart.title.lowercased())."
                content.sound = .default

                let identifier = "plan-reminder-\(plan.id.uuidString)-\(Int(dueDate.timeIntervalSince1970))"
                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
                try await center.add(request)
            }
        }
    }

    private func requestAuthorizationIfNeeded(center: UNUserNotificationCenter) async throws -> Bool {
        let settings = await center.notificationSettings()

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            return try await center.requestAuthorization(options: [.alert, .badge, .sound])
        case .denied:
            return false
        @unknown default:
            return false
        }
    }
}
