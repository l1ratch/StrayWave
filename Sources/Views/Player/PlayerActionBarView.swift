import SwiftUI

/// Нижний ряд действий раскрытого плеера: очередь · скорость · избранное ·
/// информация · AirPlay.
///
/// Стеклянная капсула (Liquid Glass через `.ultraThinMaterial`) объединяет
/// иконки в одну поверхность — по гайдлайну swiftui-liquid-glass стекло
/// резервируем для управляющих элементов, а не для фона контента.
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
            iconButton("list.bullet", label: "Очередь", action: onQueue)

            speedMenu

            iconButton(
                isFavorite ? "heart.fill" : "heart",
                label: "Избранное",
                tint: isFavorite ? .pink : .white.opacity(0.9),
                action: onFavorite
            )

            iconButton("info.circle", label: "Информация", action: onInfo)

            AirPlayRoutePicker(prioritizesVideoDevices: prioritizesVideoDevices)
                .frame(width: 26, height: 26)
                .frame(width: Size.minTouch, height: Size.minTouch)
                .accessibilityLabel("AirPlay")
        }
        .foregroundStyle(.white.opacity(0.92))
        .padding(.horizontal, Spacing.xSmall)
        .padding(.vertical, Spacing.xxSmall)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.12), lineWidth: 1))
        .frame(maxWidth: 400)
        .sensoryFeedback(.selection, trigger: isFavorite)
    }

    // MARK: - Parts

    private func iconButton(
        _ systemImage: String,
        label: String,
        tint: Color = .white.opacity(0.92),
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3)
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
                .font(.body.monospacedDigit().weight(.semibold))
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
