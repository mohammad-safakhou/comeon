import Foundation
import SwiftData

@Model
final class PlanRecord {
    var id: UUID
    var title: String
    var noteText: String
    var weekdayMask: Int
    var dayPartRaw: String
    var startDate: Date
    var endDate: Date?
    var isActive: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        noteText: String = "",
        weekdayMask: Int,
        dayPart: DayPart,
        startDate: Date,
        endDate: Date? = nil,
        isActive: Bool = true,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.title = title
        self.noteText = noteText
        self.weekdayMask = weekdayMask
        self.dayPartRaw = dayPart.rawValue
        self.startDate = startDate
        self.endDate = endDate
        self.isActive = isActive
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var dayPart: DayPart {
        get { DayPart(rawValue: dayPartRaw) ?? .morning }
        set { dayPartRaw = newValue.rawValue }
    }

    func snapshot() -> PlanSnapshot {
        PlanSnapshot(
            id: id,
            title: title,
            note: noteText,
            weekdayMask: weekdayMask,
            dayPart: dayPart,
            startDate: startDate,
            endDate: endDate,
            isActive: isActive
        )
    }
}

@Model
final class DailyOccurrenceRecord {
    var id: UUID
    var planId: UUID
    var planTitle: String
    var dayPartRaw: String
    var date: Date
    var statusRaw: String
    var completedAt: Date?
    var skippedAt: Date?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        planId: UUID,
        planTitle: String,
        dayPart: DayPart,
        date: Date,
        status: OccurrenceStatus,
        completedAt: Date? = nil,
        skippedAt: Date? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.planId = planId
        self.planTitle = planTitle
        self.dayPartRaw = dayPart.rawValue
        self.date = date
        self.statusRaw = status.rawValue
        self.completedAt = completedAt
        self.skippedAt = skippedAt
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var dayPart: DayPart {
        get { DayPart(rawValue: dayPartRaw) ?? .morning }
        set { dayPartRaw = newValue.rawValue }
    }

    var status: OccurrenceStatus {
        get { OccurrenceStatus(rawValue: statusRaw) ?? .pending }
        set { statusRaw = newValue.rawValue }
    }
}
