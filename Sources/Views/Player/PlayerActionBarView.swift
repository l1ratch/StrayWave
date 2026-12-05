import SwiftUI

/// Вторичные действия Now Playing. Только очередь и AirPlay остаются на
/// экране; остальные режимы находятся в меню «Ещё» в верхней панели.
struct PlayerActionBarView: View {
    let prioritizesVideoDevices: Bool

    let onQueue: () -> Void

    var body: some View {
        HStack {
            icon(
                systemImage: "list.bullet",
                label: "Очередь",
                action: onQueue
            )
            Spacer()
            AirPlayRoutePicker(prioritizesVideoDevices: prioritizesVideoDevices, tintColor: .white)
                .frame(width: 24, height: 24)
                .frame(height: Size.minTouch)
                .accessibilityLabel("AirPlay")
        }
        .foregroundStyle(.white.opacity(0.85))
    }

    // MARK: - Parts

    private func icon(
        systemImage: String,
        label: String,
        tint: Color = .white.opacity(0.85),
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(tint)
                .frame(width: Size.minTouch)
                .frame(height: Size.minTouch)
                .contentShape(Rectangle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }

    static func speedTitle(_ value: Float) -> String {
        value == value.rounded()
            ? "\(Int(value))×"
            : String(format: "%.2g×", Double(value))
    }
}
