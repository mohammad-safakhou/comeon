import Foundation

struct PlanDraft {
    var title: String = ""
    var note: String = ""
    var weekdayMask: Int = 0
    var dayPart: DayPart = .morning
    var startDate: Date = .now
    var endDateEnabled: Bool = false
    var endDate: Date = .now
    var isActive: Bool = true

    init(plan: PlanRecord? = nil) {
        guard let plan else {
            let today = Calendar.current.startOfDay(for: .now)
            self.startDate = today
            self.endDate = today
            return
        }

        title = plan.title
        note = plan.noteText
        weekdayMask = plan.weekdayMask
        dayPart = plan.dayPart
        startDate = plan.startDate
        endDateEnabled = plan.endDate != nil
        endDate = plan.endDate ?? plan.startDate
        isActive = plan.isActive
    }

    var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var resolvedEndDate: Date? {
        endDateEnabled ? endDate : nil
    }

    var isValid: Bool {
        !trimmedTitle.isEmpty && weekdayMask != 0 && (!endDateEnabled || endDate >= startDate)
    }
}
