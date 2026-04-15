import Foundation

enum ScheduleEngine {
    static func normalizedDay(_ date: Date, calendar: Calendar) -> Date {
        calendar.startOfDay(for: date)
    }

    static func weekday(for date: Date, calendar: Calendar) -> Weekday? {
        Weekday(rawValue: calendar.component(.weekday, from: date))
    }

    static func isDue(_ plan: PlanSnapshot, on date: Date, calendar: Calendar = .current) -> Bool {
        guard plan.isActive else { return false }

        let day = normalizedDay(date, calendar: calendar)
        let startDay = normalizedDay(plan.startDate, calendar: calendar)

        guard day >= startDay else { return false }
        if let endDate = plan.endDate {
            let endDay = normalizedDay(endDate, calendar: calendar)
            guard day <= endDay else { return false }
        }

        guard let weekday = weekday(for: day, calendar: calendar) else { return false }
        return plan.weekdayMask.contains(weekday)
    }

    static func dueDates(for plan: PlanSnapshot, through endDate: Date, calendar: Calendar = .current) -> [Date] {
        guard plan.isActive else { return [] }

        let start = normalizedDay(plan.startDate, calendar: calendar)
        let end = normalizedDay(endDate, calendar: calendar)
        guard start <= end else { return [] }

        let finalEnd: Date
        if let explicitEnd = plan.endDate {
            finalEnd = min(end, normalizedDay(explicitEnd, calendar: calendar))
        } else {
            finalEnd = end
        }

        guard start <= finalEnd else { return [] }

        var current = start
        var result: [Date] = []

        while current <= finalEnd {
            if isDue(plan, on: current, calendar: calendar) {
                result.append(current)
            }

            guard let next = calendar.date(byAdding: .day, value: 1, to: current) else { break }
            current = next
        }

        return result
    }
}
