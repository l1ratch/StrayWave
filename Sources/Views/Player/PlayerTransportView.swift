import SwiftUI

/// Главный транспорт Now Playing: только предыдущий · играть · следующий.
/// Режимы очереди живут в меню «Ещё»: они не должны конкурировать с
/// основным действием на экране, как и в Apple Music.
struct PlayerTransportView: View {
    let isPlaying: Bool
    let canGoPrevious: Bool
    let canGoNext: Bool

    let onPrevious: () -> Void
    let onTogglePlay: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack(spacing: Spacing.xxLarge) {

            plain(
                systemImage: "backward.fill",
                size: 28,
                label: "Предыдущий трек",
                isEnabled: canGoPrevious,
                action: onPrevious
            )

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

            plain(
                systemImage: "forward.fill",
                size: 28,
                label: "Следующий трек",
                isEnabled: canGoNext,
                action: onNext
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
