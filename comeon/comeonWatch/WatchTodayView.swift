import SwiftUI

struct WatchTodayView: View {
    @EnvironmentObject private var sessionStore: WatchSessionStore

    private var sections: [(part: DayPart, items: [TodayTaskItem])] {
        DayPart.allCases.compactMap { part in
            let items = sessionStore.items.filter { $0.dayPart == part }
            return items.isEmpty ? nil : (part, items)
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if sections.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "checklist")
                            .font(.title2)
                        Text("Nothing due")
                            .font(.headline)
                        Text(sessionStore.isReachable ? "Open the phone app if today has not synced yet." : "Open the phone app to refresh your watch.")
                            .font(.footnote)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                } else {
                    List {
                        ForEach(sections, id: \.part) { section in
                            Section(section.part.title) {
                                ForEach(section.items) { item in
                                    WatchTaskRow(item: item)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Today")
        }
    }
}

private struct WatchTaskRow: View {
    @EnvironmentObject private var sessionStore: WatchSessionStore

    let item: TodayTaskItem

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.title)
                .font(.headline)

            Text(item.status.title)
                .font(.caption2)
                .foregroundStyle(color)

            if item.status == .pending {
                HStack {
                    Button {
                        sessionStore.sendAction(for: item, status: .done)
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .tint(.green)

                    Button {
                        sessionStore.sendAction(for: item, status: .skipped)
                    } label: {
                        Image(systemName: "forward.fill")
                    }
                    .tint(.orange)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private var color: Color {
        switch item.status {
        case .pending: .orange
        case .done: .green
        case .skipped: .blue
        case .missed: .red
        }
    }
}
