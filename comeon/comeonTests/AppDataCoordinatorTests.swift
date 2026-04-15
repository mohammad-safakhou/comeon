import SwiftData
import XCTest
@testable import comeon

@MainActor
final class AppDataCoordinatorTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testTodayItemsShowOnlyDuePlansAndPreserveCurrentStatuses() throws {
        let context = try makeContext()
        let monday = date(2026, 4, 13)

        let duePlan = PlanRecord(
            title: "LeetCode",
            weekdayMask: weekdayMask([.monday]),
            dayPart: .evening,
            startDate: monday
        )
        let notDuePlan = PlanRecord(
            title: "Laundry",
            weekdayMask: weekdayMask([.tuesday]),
            dayPart: .morning,
            startDate: monday
        )

        context.insert(duePlan)
        context.insert(notDuePlan)
        context.insert(DailyOccurrenceRecord(planId: duePlan.id, planTitle: duePlan.title, dayPart: .evening, date: monday, status: .done, completedAt: monday.addingTimeInterval(3600)))
        try context.save()

        let items = try AppDataCoordinator.todayItems(context: context, now: monday, calendar: calendar)

        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items.first?.title, "LeetCode")
        XCTAssertEqual(items.first?.status, .done)
    }

    func testMarkDoneCreatesOccurrenceWithCompletionTime() throws {
        let context = try makeContext()
        let monday = date(2026, 4, 13)
        let completionTime = monday.addingTimeInterval(9 * 3600)

        let plan = PlanRecord(
            title: "Read",
            weekdayMask: weekdayMask([.monday]),
            dayPart: .morning,
            startDate: monday
        )
        context.insert(plan)
        try context.save()

        try AppDataCoordinator.mark(planId: plan.id, date: monday, status: .done, context: context, now: completionTime, calendar: calendar)
        let occurrences = try AppDataCoordinator.fetchOccurrences(context: context)

        XCTAssertEqual(occurrences.count, 1)
        XCTAssertEqual(occurrences[0].status, .done)
        XCTAssertEqual(occurrences[0].completedAt, completionTime)
        XCTAssertNil(occurrences[0].skippedAt)
    }

    func testRefreshStateMaterializesMissedPastDueDaysOnly() throws {
        let context = try makeContext()
        let start = date(2026, 4, 13)

        let plan = PlanRecord(
            title: "Stretch",
            weekdayMask: weekdayMask([.monday, .wednesday]),
            dayPart: .afternoon,
            startDate: start
        )
        context.insert(plan)
        try context.save()

        try AppDataCoordinator.refreshState(context: context, now: date(2026, 4, 17), calendar: calendar)
        let occurrences = try AppDataCoordinator.fetchOccurrences(context: context)

        XCTAssertEqual(occurrences.count, 2)
        XCTAssertEqual(Set(occurrences.map(\.status)), [.missed])
        XCTAssertEqual(Set(occurrences.map { ScheduleEngine.normalizedDay($0.date, calendar: calendar) }), [date(2026, 4, 13), date(2026, 4, 15)])
    }

    func testEditingPlanPreservesPastHistoryButChangesFutureDueDays() throws {
        let context = try makeContext()
        let start = date(2026, 4, 13)
        let plan = PlanRecord(
            title: "Practice",
            weekdayMask: weekdayMask([.monday]),
            dayPart: .evening,
            startDate: start
        )
        context.insert(plan)
        try context.save()

        try AppDataCoordinator.mark(planId: plan.id, date: start, status: .done, context: context, now: start.addingTimeInterval(3600), calendar: calendar)

        var updatedDraft = PlanDraft()
        updatedDraft.title = "Practice"
        updatedDraft.weekdayMask = weekdayMask([.friday])
        updatedDraft.dayPart = .evening
        updatedDraft.startDate = start
        updatedDraft.endDateEnabled = false
        updatedDraft.endDate = start
        updatedDraft.isActive = true

        try AppDataCoordinator.savePlan(updatedDraft, existingPlan: plan, context: context, now: date(2026, 4, 17), calendar: calendar)

        let history = try AppDataCoordinator.historyEntries(context: context)
        let todayItems = try AppDataCoordinator.todayItems(context: context, now: date(2026, 4, 17), calendar: calendar)

        XCTAssertEqual(history.count, 1)
        XCTAssertEqual(history.first?.status, .done)
        XCTAssertEqual(ScheduleEngine.normalizedDay(history.first!.date, calendar: calendar), start)
        XCTAssertEqual(todayItems.map(\.title), ["Practice"])
        XCTAssertEqual(todayItems.first?.status, .pending)
    }

    func testDeletingPlanKeepsMaterializedHistory() throws {
        let context = try makeContext()
        let monday = date(2026, 4, 13)
        let plan = PlanRecord(
            title: "Journal",
            weekdayMask: weekdayMask([.monday]),
            dayPart: .night,
            startDate: monday
        )
        context.insert(plan)
        try context.save()

        try AppDataCoordinator.mark(planId: plan.id, date: monday, status: .skipped, context: context, now: monday.addingTimeInterval(7200), calendar: calendar)
        try AppDataCoordinator.deletePlan(plan, context: context, now: date(2026, 4, 14), calendar: calendar)

        XCTAssertEqual(try AppDataCoordinator.fetchPlans(context: context).count, 0)
        let history = try AppDataCoordinator.historyEntries(context: context)
        XCTAssertEqual(history.count, 1)
        XCTAssertEqual(history.first?.status, .skipped)
        XCTAssertEqual(history.first?.planTitle, "Journal")
    }

    func testWatchPayloadReflectsTodaySnapshot() throws {
        let context = try makeContext()
        let monday = date(2026, 4, 13)
        let plan = PlanRecord(
            title: "Meditate",
            weekdayMask: weekdayMask([.monday]),
            dayPart: .morning,
            startDate: monday
        )
        context.insert(plan)
        try context.save()

        let payload = try AppDataCoordinator.watchPayload(context: context, now: monday, calendar: calendar)

        XCTAssertEqual(payload.items.count, 1)
        XCTAssertEqual(payload.items.first?.title, "Meditate")
        XCTAssertEqual(payload.items.first?.status, .pending)
    }

    private func makeContext() throws -> ModelContext {
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: PlanRecord.self, DailyOccurrenceRecord.self, configurations: configuration)
        return ModelContext(container)
    }

    private func weekdayMask(_ weekdays: [Weekday]) -> Int {
        weekdays.reduce(0) { $0 | (1 << $1.rawValue) }
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }
}
