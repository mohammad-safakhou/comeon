import XCTest
@testable import comeon

final class ScheduleEngineTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testIsDueRespectsWeekdaysDateRangeAndActiveFlag() {
        let plan = PlanSnapshot(
            id: UUID(),
            title: "LeetCode",
            note: "",
            weekdayMask: weekdayMask([.monday, .thursday]),
            dayPart: .evening,
            startDate: date(2026, 4, 14),
            endDate: date(2026, 4, 30),
            isActive: true
        )

        XCTAssertFalse(ScheduleEngine.isDue(plan, on: date(2026, 4, 13), calendar: calendar))
        XCTAssertFalse(ScheduleEngine.isDue(plan, on: date(2026, 4, 14), calendar: calendar))
        XCTAssertTrue(ScheduleEngine.isDue(plan, on: date(2026, 4, 16), calendar: calendar))
        XCTAssertFalse(ScheduleEngine.isDue(plan, on: date(2026, 5, 1), calendar: calendar))

        var inactivePlan = plan
        inactivePlan.isActive = false
        XCTAssertFalse(ScheduleEngine.isDue(inactivePlan, on: date(2026, 4, 16), calendar: calendar))
    }

    func testDueDatesEnumeratesOnlyMatchingDaysInsideRange() {
        let plan = PlanSnapshot(
            id: UUID(),
            title: "Workout",
            note: "",
            weekdayMask: weekdayMask([.monday, .wednesday, .friday]),
            dayPart: .morning,
            startDate: date(2026, 4, 13),
            endDate: date(2026, 4, 20),
            isActive: true
        )

        let dueDates = ScheduleEngine.dueDates(for: plan, through: date(2026, 4, 30), calendar: calendar)

        XCTAssertEqual(dueDates, [
            date(2026, 4, 13),
            date(2026, 4, 15),
            date(2026, 4, 17),
            date(2026, 4, 20),
        ])
    }

    private func weekdayMask(_ weekdays: [Weekday]) -> Int {
        weekdays.reduce(0) { $0 | (1 << $1.rawValue) }
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }
}
