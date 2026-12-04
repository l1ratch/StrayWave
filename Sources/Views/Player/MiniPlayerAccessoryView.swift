import SwiftUI

/// Мини-плеер в `.tabViewBottomAccessory` с адаптацией под `expanded` и `inline`
/// (когда нижняя панель сворачивается при прокрутке).
struct MiniPlayerAccessoryView: View {
    @Environment(MediaPlayerEngine.self) private var engine
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    let onExpand: () -> Void

    private var isInline: Bool { placement == .inline }

    var body: some View {
        if let item = engine.currentItem {
            trackCard(item)
        } else if let radio = engine.radioNowPlaying {
            radioCard(radio)
        } else {
            idleCard
        }
    }

    // MARK: - Трек

    private func trackCard(_ item: MediaItem) -> some View {
        HStack(spacing: Spacing.small) {
            ArtworkImage(item: item, size: Size.miniArtwork, cornerRadius: Radius.artworkRow)
                .accessibilityHidden(true)

            titleArea(
                title: item.title,
                subtitle: item.displayArtist,
                onSwipeNext: { engine.next() },
                onSwipePrevious: { engine.previous() }
            )

            Button {
                engine.togglePlayPause()
            } label: {
                Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .frame(width: isInline ? 36 : Size.minTouch, height: Size.minTouch)
                    .contentShape(Rectangle())
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(engine.isPlaying ? "Пауза" : "Воспроизвести")

            if !isInline {
                Button {
                    item.isFavorite.toggle()
                } label: {
                    Image(systemName: item.isFavorite ? "heart.fill" : "heart")
                        .font(.title3)
                        .foregroundStyle(item.isFavorite ? AnyShapeStyle(.pink) : AnyShapeStyle(.secondary))
                        .frame(width: Size.minTouch, height: Size.minTouch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(item.isFavorite ? "Убрать из избранного" : "В избранное")
                .sensoryFeedback(.selection, trigger: item.isFavorite)
            }
        }
        .padding(.horizontal, isInline ? Spacing.xSmall : Spacing.small)
        .padding(.vertical, Spacing.xxSmall)
    }

    // MARK: - Радио

    private func radioCard(_ radio: MediaPlayerEngine.RadioNowPlaying) -> some View {
        HStack(spacing: Spacing.small) {
            ZStack {
                RoundedRectangle(cornerRadius: Radius.artworkRow, style: .continuous)
                    .fill(LinearGradient(colors: [.purple, .blue],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: Size.miniArtwork, height: Size.miniArtwork)
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.footnote)
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)

            titleArea(title: radio.title, subtitle: "Радио · \(radio.subtitle)")

            Button {
                engine.isPlaying ? engine.pause() : engine.play()
            } label: {
                Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3)
                    .frame(width: isInline ? 36 : Size.minTouch, height: Size.minTouch)
                    .contentShape(Rectangle())
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(engine.isPlaying ? "Пауза" : "Воспроизвести")

            if !isInline {
                Button {
                    RadioService.shared.stop()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .frame(width: Size.minTouch, height: Size.minTouch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Остановить радио")
            }
        }
        .padding(.horizontal, isInline ? Spacing.xSmall : Spacing.small)
        .padding(.vertical, Spacing.xxSmall)
    }

    // MARK: - Пусто

    private var idleCard: some View {
        HStack(spacing: Spacing.small) {
            RoundedRectangle(cornerRadius: Radius.artworkRow, style: .continuous)
                .fill(.quaternary)
                .frame(width: Size.miniArtwork, height: Size.miniArtwork)
                .overlay(
                    Image(systemName: "music.note")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                )
                .accessibilityHidden(true)

            Text("Не воспроизводится")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, isInline ? Spacing.xSmall : Spacing.small)
        .padding(.vertical, Spacing.xxSmall)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ничего не воспроизводится")
    }

    // MARK: - Общая текстовая область

    private func titleArea(
        title: String,
        subtitle: String,
        onSwipeNext: (() -> Void)? = nil,
        onSwipePrevious: (() -> Void)? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            if !isInline {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture(perform: onExpand)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Открывает раскрытый плеер")
        .modifier(OptionalSwipeModifier(next: onSwipeNext, previous: onSwipePrevious))
    }
}

/// Свайп по текстовой части мини-плеера: только если действия заданы.
private struct OptionalSwipeModifier: ViewModifier {
    let next: (() -> Void)?
    let previous: (() -> Void)?

    @ViewBuilder
    func body(content: Content) -> some View {
        if next == nil && previous == nil {
            content
        } else {
            content.gesture(
                DragGesture(minimumDistance: 20)
                    .onEnded { value in
                        guard abs(value.translation.width) > abs(value.translation.height),
                              abs(value.translation.width) > 40 else { return }
                        if value.translation.width < 0 {
                            next?()
                        } else {
                            previous?()
                        }
                    }
            )
        }
    }
}
