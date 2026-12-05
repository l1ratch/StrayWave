import SwiftUI

/// Нижний ряд действий раскрытого плеера: очередь · скорость · избранное ·
/// информация · AirPlay.
///
/// Плоские иконки без капсул и стеклянных контейнеров — никаких «наклеенных»
/// поверхностей. Ряд равномерно распределён по ширине.
struct PlayerActionBarView: View {
    let isFavorite: Bool
    let speed: Float
    let prioritizesVideoDevices: Bool

    let onQueue: () -> Void
    let onSpeed: (Float) -> Void
    let onFavorite: () -> Void
    let onInfo: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            icon(
                systemImage: "list.bullet",
                label: "Очередь",
                action: onQueue
            )

            speedMenu

            icon(
                systemImage: isFavorite ? "heart.fill" : "heart",
                label: isFavorite ? "Убрать из избранного" : "В избранное",
                tint: isFavorite ? .pink : .white.opacity(0.85),
                action: onFavorite
            )

            icon(
                systemImage: "info.circle",
                label: "Информация",
                action: onInfo
            )

            AirPlayRoutePicker(prioritizesVideoDevices: prioritizesVideoDevices, tintColor: .white)
                .frame(width: 24, height: 24)
                .frame(maxWidth: .infinity)
                .frame(height: Size.minTouch)
                .accessibilityLabel("AirPlay")
        }
        .foregroundStyle(.white.opacity(0.85))
        .sensoryFeedback(.selection, trigger: isFavorite)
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
                .frame(maxWidth: .infinity)
                .frame(height: Size.minTouch)
                .contentShape(Rectangle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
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
                .foregroundStyle(.white.opacity(speed == 1 ? 0.85 : 1))
                .frame(maxWidth: .infinity)
                .frame(height: Size.minTouch)
                .contentShape(Rectangle())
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
