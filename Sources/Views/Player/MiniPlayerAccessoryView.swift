import SwiftUI

/// Мини-плеер в `.tabViewBottomAccessory`.
///
/// • Трек: обложка, название/исполнитель, play/pause, избранное. Свайп по
///   текстовой части листает очередь, тап — раскрывает плеер.
/// • Радио: карточка станции в том же слоте.
/// • Пусто: карточка «Не воспроизводится» — аксессуар не прыгает по высоте.
struct MiniPlayerAccessoryView: View {
    @Environment(MediaPlayerEngine.self) private var engine

    let onExpand: () -> Void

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
                    .frame(width: Size.minTouch, height: Size.minTouch)
                    .contentShape(Rectangle())
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(engine.isPlaying ? "Пауза" : "Воспроизвести")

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
        .padding(.horizontal, Spacing.small)
        .padding(.vertical, Spacing.xxSmall)
    }

    // MARK: - Радио

    private func radioCard(_ radio: MediaPlayerEngine.RadioNowPlaying) -> some View {
        HStack(spacing: Spacing.small) {
            ZStack {
                Circle()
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
                    .frame(width: Size.minTouch, height: Size.minTouch)
                    .contentShape(Rectangle())
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(engine.isPlaying ? "Пауза" : "Воспроизвести")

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
        .padding(.horizontal, Spacing.small)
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

            VStack(alignment: .leading, spacing: 1) {
                Text("Не воспроизводится")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text("StrayWave")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "play.fill")
                .font(.title3)
                .foregroundStyle(.quinary)
            Image(systemName: "heart")
                .font(.title3)
                .foregroundStyle(.quinary)
        }
        .padding(.horizontal, Spacing.small)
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
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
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
