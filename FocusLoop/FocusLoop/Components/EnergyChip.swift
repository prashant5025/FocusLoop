import SwiftUI

/// Small, readable status chip showing a task's energy level. Not interactive → not glass.
struct EnergyChip: View {
    let energy: EnergyLevel
    var compact: Bool = false

    var body: some View {
        Label {
            Text(compact ? energy.shortLabel : energy.label)
        } icon: {
            Image(systemName: energy.symbol)
        }
        .font(.caption.weight(.medium))
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .foregroundStyle(energy.tint)
        .background(energy.tint.opacity(0.15), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(energy.label)
    }
}

#Preview("Energy chips") {
    VStack(alignment: .leading, spacing: 12) {
        ForEach(EnergyLevel.allCases) { EnergyChip(energy: $0) }
        EnergyChip(energy: .high, compact: true)
    }
    .padding()
}
