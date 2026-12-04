import SwiftUI

/// Нижний ряд действий раскрытого плеера в стиле Apple Music:
/// скорость · перемешать · повтор · очередь · AirPlay.
struct PlayerActionBarView: View {
    let speed: Float
    let isShuffled: Bool
    let repeatMode: PlaybackQueueLogic.RepeatMode
    let prioritizesVideoDevices: Bool

    let onSpeed: (Float) -> Void
    let onShuffle: () -> Void
    let onCycleRepeat: () -> Void
    let onQueue: () -> Void

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 0) {
                speedMenu
                    .frame(maxWidth: .infinity)

                toggleIcon(
                    systemImage: "shuffle",
                    isOn: isShuffled,
                    label: "Перемешать",
                    action: onShuffle
                )
                .frame(maxWidth: .infinity)

                toggleIcon(
                    systemImage: repeatMode.systemImage,
                    isOn: repeatMode != .off,
                    label: "Повтор",
                    action: onCycleRepeat
                )
                .frame(maxWidth: .infinity)

                Button(action: onQueue) {
                    Image(systemName: "list.bullet")
                        .font(.title3)
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: Size.minTouch, height: Size.minTouch)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Очередь")
                .frame(maxWidth: .infinity)

                AirPlayRoutePicker(
                    prioritizesVideoDevices: prioritizesVideoDevices,
                    tintColor: .white
                )
                .frame(width: 24, height: 24)
                .frame(width: Size.minTouch, height: Size.minTouch)
                .accessibilityLabel("AirPlay")
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, Spacing.xSmall)
            .padding(.vertical, Spacing.xxSmall)
            .glassEffect(.regular.interactive(), in: Capsule())
        }
        .frame(maxWidth: 400)
        .sensoryFeedback(.selection, trigger: isShuffled)
        .sensoryFeedback(.selection, trigger: repeatMode)
    }

    // MARK: - Parts

    private func toggleIcon(
        systemImage: String,
        isOn: Bool,
        label: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .foregroundStyle(isOn ? Color.white : Color.white.opacity(0.55))
                .frame(width: 38, height: 38)
                .background(isOn ? Color.white.opacity(0.22) : Color.clear, in: Circle())
                .contentShape(Circle())
                .animation(.snappy(duration: 0.2), value: isOn)
        }
        .buttonStyle(PressableStyle())
        .frame(width: Size.minTouch, height: Size.minTouch)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "включено" : "выключено")
    }

    private var speedMenu: some View {
        Menu {
            Picker("Скорость", selection: Binding(get: { speed }, set: onSpeed)) {
                ForEach(MediaPlayerEngine.availableSpeeds, id: \.self) { value in
                    Text(Self.speedTitle(value)).tag(value)
                }
            }
        } label: {
            Text(Self.speedTitle(speed))
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(speed == 1.0 ? Color.white.opacity(0.75) : Color.white)
                .frame(width: Size.minTouch, height: Size.minTouch)
                .contentShape(Circle())
        }
        .accessibilityLabel("Скорость воспроизведения")
        .accessibilityValue(Self.speedTitle(speed))
    }

    static func speedTitle(_ value: Float) -> String {
        value == value.rounded()
            ? "\(Int(value))×"
            : String(format: "%.2g×", Double(value))
    }
}
