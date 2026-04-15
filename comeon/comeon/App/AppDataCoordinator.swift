import Foundation
import SwiftData

enum AppDataCoordinator {
    static func fetchPlans(context: ModelContext) throws -> [PlanRecord] {
        try context.fetch(FetchDescriptor<PlanRecord>(sortBy: [SortDescriptor(\PlanRecord.createdAt)]))
    }

    static func fetchOccurrences(context: ModelContext) throws -> [DailyOccurrenceRecord] {
        try context.fetch(FetchDescriptor<DailyOccurrenceRecord>(sortBy: [SortDescriptor(\DailyOccurrenceRecord.date, order: .reverse)]))
    }

    static func refreshState(context: ModelContext, now: Date = .now, calendar: Calendar = .current) throws {
        let plans = try fetchPlans(context: context)
        let occurrences = try fetchOccurrences(context: context)
        let normalizedToday = ScheduleEngine.normalizedDay(now, calendar: calendar)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: normalizedToday) ?? normalizedToday

        var existingByPlanAndDay = Set(occurrences.map { occurrenceKey(planId: $0.planId, date: $0.date, calendar: calendar) })
        var inserted = false

        for plan in plans {
            for date in ScheduleEngine.dueDates(for: plan.snapshot(), through: yesterday, calendar: calendar) {
                let key = occurrenceKey(planId: plan.id, date: date, calendar: calendar)
                guard !existingByPlanAndDay.contains(key) else { continue }

                let missed = DailyOccurrenceRecord(
                    planId: plan.id,
                    planTitle: plan.title,
                    dayPart: plan.dayPart,
                    date: date,
                    status: .missed
                )
                context.insert(missed)
                existingByPlanAndDay.insert(key)
                inserted = true
            }
        }

        if inserted {
            try context.save()
        }
    }

    static func todayItems(context: ModelContext, now: Date = .now, calendar: Calendar = .current) throws -> [TodayTaskItem] {
        let plans = try fetchPlans(context: context)
        let occurrences = try fetchOccurrences(context: context)
        let today = ScheduleEngine.normalizedDay(now, calendar: calendar)

        let todayOccurrences = Dictionary(uniqueKeysWithValues: occurrences
            .filter { ScheduleEngine.normalizedDay($0.date, calendar: calendar) == today }
            .map { (occurrenceKey(planId: $0.planId, date: $0.date, calendar: calendar), $0) })

        return plans
            .filter { ScheduleEngine.isDue($0.snapshot(), on: today, calendar: calendar) }
            .map { plan in
                let key = occurrenceKey(planId: plan.id, date: today, calendar: calendar)
                let occurrence = todayOccurrences[key]

                return TodayTaskItem(
                    id: "\(plan.id.uuidString)-\(Int(today.timeIntervalSince1970))",
                    planId: plan.id,
                    title: plan.title,
                    note: plan.noteText,
                    dayPart: plan.dayPart,
                    date: today,
                    status: occurrence?.status ?? .pending,
                    completedAt: occurrence?.completedAt,
                    skippedAt: occurrence?.skippedAt
                )
            }
            .sorted { lhs, rhs in
                if lhs.dayPart.sortOrder != rhs.dayPart.sortOrder {
                    return lhs.dayPart.sortOrder < rhs.dayPart.sortOrder
                }
                if lhs.status == rhs.status {
                    return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
                }
                return sortRank(for: lhs.status) < sortRank(for: rhs.status)
            }
    }

    static func historyEntries(context: ModelContext) throws -> [DailyOccurrenceRecord] {
        try fetchOccurrences(context: context)
    }

    static func savePlan(_ draft: PlanDraft, existingPlan: PlanRecord?, context: ModelContext, now: Date = .now, calendar: Calendar = .current) throws {
        if let existingPlan {
            try materializePast(for: existingPlan, context: context, now: now, calendar: calendar)
            existingPlan.title = draft.title
            existingPlan.noteText = draft.note
            existingPlan.weekdayMask = draft.weekdayMask
            existingPlan.dayPart = draft.dayPart
            existingPlan.startDate = draft.startDate
            existingPlan.endDate = draft.resolvedEndDate
            existingPlan.isActive = draft.isActive
            existingPlan.updatedAt = now
        } else {
            context.insert(
                PlanRecord(
                    title: draft.title,
                    noteText: draft.note,
                    weekdayMask: draft.weekdayMask,
                    dayPart: draft.dayPart,
                    startDate: draft.startDate,
                    endDate: draft.resolvedEndDate,
                    isActive: draft.isActive,
                    createdAt: now,
                    updatedAt: now
                )
            )
        }

        try context.save()
    }

    static func deletePlan(_ plan: PlanRecord, context: ModelContext, now: Date = .now, calendar: Calendar = .current) throws {
        try materializePast(for: plan, context: context, now: now, calendar: calendar)
        context.delete(plan)
        try context.save()
    }

    static func mark(planId: UUID, date: Date, status: OccurrenceStatus, context: ModelContext, now: Date = .now, calendar: Calendar = .current) throws {
        let day = ScheduleEngine.normalizedDay(date, calendar: calendar)
        let descriptor = FetchDescriptor<DailyOccurrenceRecord>(predicate: #Predicate {
            $0.planId == planId && $0.date == day
        })

        let planDescriptor = FetchDescriptor<PlanRecord>(predicate: #Predicate { $0.id == planId })
        let plan = try context.fetch(planDescriptor).first

        let occurrence: DailyOccurrenceRecord
        if let existing = try context.fetch(descriptor).first {
            occurrence = existing
        } else {
            guard let plan else { return }
            occurrence = DailyOccurrenceRecord(
                planId: plan.id,
                planTitle: plan.title,
                dayPart: plan.dayPart,
                date: day,
                status: status,
                createdAt: now,
                updatedAt: now
            )
            context.insert(occurrence)
        }

        occurrence.planTitle = plan?.title ?? occurrence.planTitle
        occurrence.dayPart = plan?.dayPart ?? occurrence.dayPart
        occurrence.status = status
        occurrence.updatedAt = now

        switch status {
        case .done:
            occurrence.completedAt = now
            occurrence.skippedAt = nil
        case .skipped:
            occurrence.completedAt = nil
            occurrence.skippedAt = now
        case .pending:
            occurrence.completedAt = nil
            occurrence.skippedAt = nil
        case .missed:
            occurrence.completedAt = nil
            occurrence.skippedAt = nil
        }

        try context.save()
    }

    static func watchPayload(context: ModelContext, now: Date = .now, calendar: Calendar = .current) throws -> WatchTodayPayload {
        WatchTodayPayload(generatedAt: now, items: try todayItems(context: context, now: now, calendar: calendar))
    }

    private static func materializePast(for plan: PlanRecord, context: ModelContext, now: Date, calendar: Calendar) throws {
        let today = ScheduleEngine.normalizedDay(now, calendar: calendar)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today) ?? today
        let planId = plan.id

        let occurrences = try context.fetch(FetchDescriptor<DailyOccurrenceRecord>(predicate: #Predicate {
            $0.planId == planId
        }))

        var existing = Set(occurrences.map { occurrenceKey(planId: $0.planId, date: $0.date, calendar: calendar) })
        var inserted = false

        for date in ScheduleEngine.dueDates(for: plan.snapshot(), through: yesterday, calendar: calendar) {
            let key = occurrenceKey(planId: plan.id, date: date, calendar: calendar)
            guard !existing.contains(key) else { continue }

            context.insert(
                DailyOccurrenceRecord(
                    planId: plan.id,
                    planTitle: plan.title,
                    dayPart: plan.dayPart,
                    date: date,
                    status: .missed,
                    createdAt: now,
                    updatedAt: now
                )
            )
            existing.insert(key)
            inserted = true
        }

        if inserted {
            try context.save()
        }
    }

    private static func occurrenceKey(planId: UUID, date: Date, calendar: Calendar) -> String {
        let normalized = ScheduleEngine.normalizedDay(date, calendar: calendar)
        return "\(planId.uuidString)-\(Int(normalized.timeIntervalSince1970))"
    }

    private static func sortRank(for status: OccurrenceStatus) -> Int {
        switch status {
        case .pending: 0
        case .done: 1
        case .skipped: 2
        case .missed: 3
        }
    }
}
