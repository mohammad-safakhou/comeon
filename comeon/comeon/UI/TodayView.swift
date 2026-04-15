import SwiftData
import SwiftUI

struct TodayView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\PlanRecord.createdAt)]) private var plans: [PlanRecord]
    @Query(sort: [SortDescriptor(\DailyOccurrenceRecord.date, order: .reverse)]) private var occurrences: [DailyOccurrenceRecord]

    @ObservedObject var refreshController: AppRefreshController

    private var sections: [(part: DayPart, items: [TodayTaskItem])] {
        let today = ScheduleEngine.normalizedDay(.now, calendar: .current)
        let todayOccurrences = Dictionary(uniqueKeysWithValues: occurrences
            .filter { ScheduleEngine.normalizedDay($0.date, calendar: .current) == today }
            .map { ("\($0.planId.uuidString)-\(Int(today.timeIntervalSince1970))", $0) })

        let items = plans
            .filter { ScheduleEngine.isDue($0.snapshot(), on: today, calendar: .current) }
            .map { plan in
                let occurrence = todayOccurrences["\(plan.id.uuidString)-\(Int(today.timeIntervalSince1970))"]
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
                if rank(lhs.status) != rank(rhs.status) {
                    return rank(lhs.status) < rank(rhs.status)
                }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }

        return DayPart.allCases.compactMap { part in
            let partItems = items.filter { $0.dayPart == part }
            return partItems.isEmpty ? nil : (part, partItems)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if sections.isEmpty {
                    ContentUnavailableView(
                        "Nothing due today",
                        systemImage: "sun.min",
                        description: Text("Your recurring plans are clear for today.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(sections, id: \.part) { section in
                        Section(section.part.title) {
                            ForEach(section.items) { item in
                                TodayTaskRow(item: item) { status in
                                    try AppDataCoordinator.mark(planId: item.planId, date: item.date, status: status, context: modelContext)
                                    await refreshController.refresh(using: modelContext)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Today")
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

private struct TodayTaskRow: View {
    let item: TodayTaskItem
    let performAction: (OccurrenceStatus) async throws -> Void

    @State private var isWorking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.headline)

                    if !item.note.isEmpty {
                        Text(item.note)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                StatusBadge(status: item.status)
            }

            if item.status == .pending {
                HStack {
                    Button("Done") {
                        run(.done)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isWorking)

                    Button("Skip") {
                        run(.skipped)
                    }
                    .buttonStyle(.bordered)
                    .disabled(isWorking)
                }
            } else {
                Text(detailText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var detailText: String {
        switch item.status {
        case .done:
            if let completedAt = item.completedAt {
                return "Completed at \(completedAt.formatted(date: .omitted, time: .shortened))"
            }
            return "Completed"
        case .skipped:
            if let skippedAt = item.skippedAt {
                return "Skipped at \(skippedAt.formatted(date: .omitted, time: .shortened))"
            }
            return "Skipped"
        case .missed:
            return "Missed"
        case .pending:
            return item.dayPart.title
        }
    }

    private func run(_ status: OccurrenceStatus) {
        Task {
            isWorking = true
            defer { isWorking = false }
            try? await performAction(status)
        }
    }
}
