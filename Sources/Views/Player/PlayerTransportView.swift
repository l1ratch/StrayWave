import SwiftUI

/// Ряд транспорта раскрытого плеера в стиле Apple Music: назад · играть/пауза · вперёд.
struct PlayerTransportView: View {
    let isPlaying: Bool
    let canGoPrevious: Bool
    let canGoNext: Bool

    let onPrevious: () -> Void
    let onTogglePlay: () -> Void
    let onNext: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)

            Button(action: onPrevious) {
                Image(systemName: "backward.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .frame(width: 60, height: 60)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableStyle())
            .disabled(!canGoPrevious)
            .opacity(canGoPrevious ? 1 : 0.35)
            .accessibilityLabel("Предыдущий трек")

            Spacer(minLength: 0)

            Button(action: onTogglePlay) {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 42, weight: .semibold))
                    .frame(width: 72, height: 72)
                    .contentShape(Circle())
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(isPlaying ? "Пауза" : "Воспроизвести")

            Spacer(minLength: 0)

            Button(action: onNext) {
                Image(systemName: "forward.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .frame(width: 60, height: 60)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableStyle())
            .disabled(!canGoNext)
            .opacity(canGoNext ? 1 : 0.35)
            .accessibilityLabel("Следующий трек")

            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
    }
}

/// Мягкое «вдавливание» кнопки — тактильная обратная связь без хаптика.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .opacity(configuration.isPressed ? 0.65 : 1)
            .animation(.snappy(duration: 0.16), value: configuration.isPressed)
    }
}
