import SwiftUI

struct StatusBadge: View {
    let status: OccurrenceStatus

    var body: some View {
        Text(status.title)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.16), in: Capsule())
            .foregroundStyle(color)
    }

    private var color: Color {
        switch status {
        case .pending: .orange
        case .done: .green
        case .skipped: .blue
        case .missed: .red
        }
    }
}
