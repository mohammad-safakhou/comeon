import SwiftData
import SwiftUI

struct PlansView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: [SortDescriptor(\PlanRecord.createdAt)]) private var plans: [PlanRecord]

    @ObservedObject var refreshController: AppRefreshController
    @State private var presentedPlan: PlanRecord?
    @State private var isPresentingNewPlan = false

    var body: some View {
        NavigationStack {
            List {
                if plans.isEmpty {
                    ContentUnavailableView(
                        "No plans yet",
                        systemImage: "repeat.circle",
                        description: Text("Create a recurring plan to define what counts today.")
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(plans) { plan in
                        Button {
                            presentedPlan = plan
                        } label: {
                            PlanRow(plan: plan)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                delete(plan)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .navigationTitle("Plans")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isPresentingNewPlan = true
                    } label: {
                        Label("Add Plan", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $isPresentingNewPlan) {
                PlanEditorView(plan: nil, refreshController: refreshController)
            }
            .sheet(item: $presentedPlan) { plan in
                PlanEditorView(plan: plan, refreshController: refreshController)
            }
        }
    }

    private func delete(_ plan: PlanRecord) {
        Task {
            try? AppDataCoordinator.deletePlan(plan, context: modelContext)
            await refreshController.refresh(using: modelContext)
        }
    }
}

private struct PlanRow: View {
    let plan: PlanRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(plan.title)
                    .font(.headline)
                Spacer()
                Text(plan.isActive ? "Active" : "Inactive")
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background((plan.isActive ? Color.green : Color.gray).opacity(0.16), in: Capsule())
                    .foregroundStyle(plan.isActive ? Color.green : Color.gray)
            }

            Text(summary)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }

    private var summary: String {
        let weekdays = Weekday.pickerOrder.filter { plan.weekdayMask.contains($0) }.map(\.shortTitle).joined(separator: ", ")
        let endText = plan.endDate?.formatted(date: .abbreviated, time: .omitted) ?? "No end"
        return "\(weekdays) • \(plan.dayPart.title) • Starts \(plan.startDate.formatted(date: .abbreviated, time: .omitted)) • \(endText)"
    }
}
