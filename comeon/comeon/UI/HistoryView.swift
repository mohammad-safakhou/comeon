import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(sort: [SortDescriptor(\DailyOccurrenceRecord.date, order: .reverse), SortDescriptor(\DailyOccurrenceRecord.updatedAt, order: .reverse)])
    private var occurrences: [DailyOccurrenceRecord]

    private var groupedOccurrences: [(date: Date, items: [DailyOccurrenceRecord])] {
        let grouped = Dictionary(grouping: occurrences) { ScheduleEngine.normalizedDay($0.date, calendar: .current) }

        return grouped
            .map { ($0.key, $0.value.sorted { lhs, rhs in
                if lhs.dayPart.sortOrder != rhs.dayPart.sortOrder {
                    return lhs.dayPart.sortOrder < rhs.dayPart.sortOrder
                }
                return lhs.planTitle.localizedCaseInsensitiveCompare(rhs.planTitle) == .orderedAscending
            }) }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        NavigationStack {
            List {
                if groupedOccurrences.isEmpty {
                    ContentUnavailableView(
                        "No history yet",
                        systemImage: "clock.arrow.circlepath",
                        description: Text("Completed, skipped, and missed tasks will appear here.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(groupedOccurrences, id: \.date) { group in
                        Section(group.date.formatted(date: .complete, time: .omitted)) {
                            ForEach(group.items) { item in
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Text(item.planTitle)
                                            .font(.headline)
                                        Spacer()
                                        StatusBadge(status: item.status)
                                    }

                                    Text(item.dayPart.title)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)

                                    if let detail = detailText(for: item) {
                                        Text(detail)
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    }
                }
            }
            .navigationTitle("History")
        }
    }

    private func detailText(for item: DailyOccurrenceRecord) -> String? {
        switch item.status {
        case .done:
            return item.completedAt.map { "Completed at \($0.formatted(date: .omitted, time: .shortened))" }
        case .skipped:
            return item.skippedAt.map { "Skipped at \($0.formatted(date: .omitted, time: .shortened))" }
        case .missed:
            return "Not completed before day end"
        case .pending:
            return nil
        }
    }
}
