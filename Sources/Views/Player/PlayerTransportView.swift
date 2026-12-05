import SwiftUI

/// Ряд транспорта раскрытого плеера: перемешать · назад · играть · вперёд · повтор.
///
/// ПЛОСКИЙ вид без стеклянных кругов и капсул: единственная «крупная»
/// кнопка — play, остальные равны по весу. Всё, что не является действием
/// транспорта, живёт в нижнем ряду (PlayerActionBarView).
struct PlayerTransportView: View {
    let isPlaying: Bool
    let canGoPrevious: Bool
    let canGoNext: Bool
    let isShuffled: Bool
    let repeatMode: PlaybackQueueLogic.RepeatMode

    let onShuffle: () -> Void
    let onPrevious: () -> Void
    let onTogglePlay: () -> Void
    let onNext: () -> Void
    let onCycleRepeat: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            toggle(
                systemImage: "shuffle",
                isOn: isShuffled,
                label: "Перемешать",
                action: onShuffle
            )

            Spacer(minLength: 0)

            plain(
                systemImage: "backward.fill",
                size: 28,
                label: "Предыдущий трек",
                isEnabled: canGoPrevious,
                action: onPrevious
            )

            Spacer(minLength: 0)

            Button(action: onTogglePlay) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 44, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 80, height: 72)
                    .contentShape(Rectangle())
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(isPlaying ? "Пауза" : "Воспроизвести")

            Spacer(minLength: 0)

            plain(
                systemImage: "forward.fill",
                size: 28,
                label: "Следующий трек",
                isEnabled: canGoNext,
                action: onNext
            )

            Spacer(minLength: 0)

            toggle(
                systemImage: repeatMode.systemImage,
                isOn: repeatMode != .off,
                label: "Повтор",
                action: onCycleRepeat
            )
        }
        .foregroundStyle(.white)
    }

    // MARK: - Parts

    private func plain(
        systemImage: String,
        size: CGFloat,
        label: String,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size))
                .frame(width: 56, height: 56)
                .contentShape(Rectangle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(PressableStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.35)
        .accessibilityLabel(label)
    }

    /// Перемешка и повтор: активное состояние — только цвет, без подложек.
    private func toggle(
        systemImage: String,
        isOn: Bool,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isOn ? Color.white : Color.white.opacity(0.55))
                .frame(width: Size.minTouch, height: Size.minTouch)
                .contentShape(Rectangle())
                .animation(.snappy(duration: 0.2), value: isOn)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "включено" : "выключено")
    }
}

/// Мягкое «вдавливание» кнопки — тактильная обратная связь без хаптика.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
