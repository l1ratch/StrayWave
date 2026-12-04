import SwiftUI

/// Полоса перемотки раскрытого плеера: капсула-трек, заполнение,
/// тайм-коды по краям.
///
/// Перетаскивание живёт в `CapsuleSlider` (кастомная геометрия без
/// системного Slider). Здесь только визуальная упаковка и хаптик на
/// фиксацию позиции.
struct PlayerScrubberView: View {
    let duration: TimeInterval
    let position: TimeInterval
    /// let-замыкание: драг обновляет «черновую» позицию, отпускание — seek.
    let onScrub: (Double) -> Void
    let onCommit: (Double) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: Spacing.xxSmall + 2) {
            CapsuleSlider(
                value: Binding(
                    get: { position },
                    set: onScrub
                ),
                range: 0 ... max(duration, 1),
                onEditingChanged: { editing in
                    if !editing { onCommit(position) }
                }
            )
            .frame(height: 24)
            .accessibilityLabel("Позиция воспроизведения")
            .accessibilityValue("\(TimeFormatting.string(position)) из \(TimeFormatting.string(duration))")

            HStack {
                Text(TimeFormatting.string(position))
                    .accessibilityHidden(true)
                Spacer()
                Text(TimeFormatting.remaining(duration, position))
                    .accessibilityHidden(true)
            }
            .font(.caption.weight(.medium).monospacedDigit())
            .foregroundStyle(.white.opacity(0.55))
        }
        .sensoryFeedback(.selection, trigger: Int(position / 10))
        .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: position)
    }
}
