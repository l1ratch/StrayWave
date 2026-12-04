import SwiftUI

/// Ряд транспорта раскрытого плеера: перемешать · назад · играть · вперёд · повтор.
///
/// Вынесен отдельным типом (swiftui-pro: один тип — один файл, без
/// `some View`-хелперов в `body`). Состояние приходит значениями, действия —
/// замыканиями, поэтому вью не зависит от движка и легко превьюится.
struct PlayerTransportView: View {
    let isPlaying: Bool
    let isShuffled: Bool
    let repeatMode: PlaybackQueueLogic.RepeatMode

    let onShuffle: () -> Void
    let onPrevious: () -> Void
    let onTogglePlay: () -> Void
    let onNext: () -> Void
    let onCycleRepeat: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            toggleButton(
                systemImage: "shuffle",
                isOn: isShuffled,
                label: "Перемешать",
                action: onShuffle
            )

            Spacer(minLength: 0)

            transportButton(
                systemImage: "backward.fill",
                size: 30,
                label: "Предыдущий трек",
                action: onPrevious
            )

            Spacer(minLength: 0)

            playButton

            Spacer(minLength: 0)

            transportButton(
                systemImage: "forward.fill",
                size: 30,
                label: "Следующий трек",
                action: onNext
            )

            Spacer(minLength: 0)

            toggleButton(
                systemImage: repeatMode.systemImage,
                isOn: repeatMode != .off,
                label: "Повтор",
                action: onCycleRepeat
            )
        }
        .foregroundStyle(.white)
        .sensoryFeedback(.selection, trigger: isShuffled)
        .sensoryFeedback(.selection, trigger: repeatMode)
    }

    // MARK: - Parts

    /// Главная кнопка — стеклянный круг, как в системном плеере.
    private var playButton: some View {
        Button(action: onTogglePlay) {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 68, height: 68)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.14), lineWidth: 1))
                .contentShape(Circle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(isPlaying ? "Пауза" : "Воспроизвести")
    }

    private func transportButton(
        systemImage: String,
        size: CGFloat,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: size))
                .frame(width: Size.minTouch, height: Size.minTouch)
                .contentShape(Rectangle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }

    private func toggleButton(
        systemImage: String,
        isOn: Bool,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.callout.weight(.semibold))
                .foregroundStyle(isOn ? Color.black : Color.white.opacity(0.65))
                .frame(width: 40, height: 40)
                .background(isOn ? Color.white.opacity(0.92) : Color.clear, in: Circle())
                .contentShape(Circle())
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
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
