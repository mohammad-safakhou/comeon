import SwiftData
import SwiftUI

struct PlanEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let plan: PlanRecord?
    @ObservedObject var refreshController: AppRefreshController
    @State private var draft: PlanDraft

    init(plan: PlanRecord?, refreshController: AppRefreshController) {
        self.plan = plan
        self.refreshController = refreshController
        _draft = State(initialValue: PlanDraft(plan: plan))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Details") {
                    TextField("Title", text: $draft.title)
                    TextField("Note", text: $draft.note, axis: .vertical)
                        .lineLimit(3...6)
                }

                Section("Weekdays") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        ForEach(Weekday.pickerOrder) { weekday in
                            Button {
                                draft.weekdayMask = draft.weekdayMask.toggled(weekday)
                            } label: {
                                Text(weekday.shortTitle)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(draft.weekdayMask.contains(weekday) ? .accentColor : .gray.opacity(0.35))
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Schedule") {
                    Picker("Part of Day", selection: $draft.dayPart) {
                        ForEach(DayPart.allCases) { part in
                            Text(part.title).tag(part)
                        }
                    }

                    DatePicker("Start Date", selection: $draft.startDate, displayedComponents: .date)
                    Toggle("End Date", isOn: $draft.endDateEnabled.animation())
                    if draft.endDateEnabled {
                        DatePicker("End Date", selection: $draft.endDate, in: draft.startDate..., displayedComponents: .date)
                    }
                    Toggle("Active", isOn: $draft.isActive)
                }
            }
            .navigationTitle(plan == nil ? "New Plan" : "Edit Plan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        save()
                    }
                    .disabled(!draft.isValid)
                }
            }
        }
    }

    private func save() {
        var normalizedDraft = draft
        normalizedDraft.title = draft.trimmedTitle
        normalizedDraft.endDate = Calendar.current.startOfDay(for: draft.endDate)
        normalizedDraft.startDate = Calendar.current.startOfDay(for: draft.startDate)

        Task {
            try? AppDataCoordinator.savePlan(normalizedDraft, existingPlan: plan, context: modelContext)
            await refreshController.refresh(using: modelContext)
            dismiss()
        }
    }
}
