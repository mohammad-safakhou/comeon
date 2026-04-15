import Foundation

enum DayPart: String, Codable, CaseIterable, Identifiable {
    case morning
    case afternoon
    case evening
    case night

    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: "Morning"
        case .afternoon: "Afternoon"
        case .evening: "Evening"
        case .night: "Night"
        }
    }

    var reminderHour: Int {
        switch self {
        case .morning: 9
        case .afternoon: 14
        case .evening: 19
        case .night: 22
        }
    }

    var reminderMinute: Int { 0 }

    var sortOrder: Int {
        switch self {
        case .morning: 0
        case .afternoon: 1
        case .evening: 2
        case .night: 3
        }
    }

    var symbolName: String {
        switch self {
        case .morning: "sunrise.fill"
        case .afternoon: "sun.max.fill"
        case .evening: "sunset.fill"
        case .night: "moon.stars.fill"
        }
    }
}

enum OccurrenceStatus: String, Codable, CaseIterable, Identifiable {
    case pending
    case done
    case skipped
    case missed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pending: "Pending"
        case .done: "Done"
        case .skipped: "Skipped"
        case .missed: "Missed"
        }
    }
}

enum Weekday: Int, Codable, CaseIterable, Identifiable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    static let pickerOrder: [Weekday] = [.monday, .tuesday, .wednesday, .thursday, .friday, .saturday, .sunday]

    var id: Int { rawValue }

    var shortTitle: String {
        switch self {
        case .sunday: "Sun"
        case .monday: "Mon"
        case .tuesday: "Tue"
        case .wednesday: "Wed"
        case .thursday: "Thu"
        case .friday: "Fri"
        case .saturday: "Sat"
        }
    }

    var title: String {
        switch self {
        case .sunday: "Sunday"
        case .monday: "Monday"
        case .tuesday: "Tuesday"
        case .wednesday: "Wednesday"
        case .thursday: "Thursday"
        case .friday: "Friday"
        case .saturday: "Saturday"
        }
    }
}

struct PlanSnapshot: Identifiable, Codable, Hashable {
    var id: UUID
    var title: String
    var note: String
    var weekdayMask: Int
    var dayPart: DayPart
    var startDate: Date
    var endDate: Date?
    var isActive: Bool
}

struct TodayTaskItem: Identifiable, Codable, Hashable {
    var id: String
    var planId: UUID
    var title: String
    var note: String
    var dayPart: DayPart
    var date: Date
    var status: OccurrenceStatus
    var completedAt: Date?
    var skippedAt: Date?
}

struct WatchTodayPayload: Codable {
    var generatedAt: Date
    var items: [TodayTaskItem]
}

struct WatchTaskAction: Codable {
    enum Kind: String, Codable {
        case done
        case skipped
    }

    var planId: UUID
    var date: Date
    var kind: Kind
}

extension Int {
    func contains(_ weekday: Weekday) -> Bool {
        self & (1 << weekday.rawValue) != 0
    }

    func toggled(_ weekday: Weekday) -> Int {
        self ^ (1 << weekday.rawValue)
    }
}
