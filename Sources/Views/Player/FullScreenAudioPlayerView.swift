import SwiftUI
import UIKit
import CoreGraphics

/// Раскрытый аудиоплеер.
///
/// Намеренно МИНИМАЛЬНЫЙ состав, как в системном плеере:
///   обложка · заголовок · перемотка · транспорт · ряд действий.
/// Никаких ползунков громкости (система это запрещает и он не связан с
/// системным звуком), никаких стеклянных капсул и бейджей «прямой эфир» —
/// только элементы, которые действительно управляют воспроизведением.
///
/// Свайп вниз по верхней части экрана сворачивает плеер.
struct FullScreenAudioPlayerView: View {
    @Environment(MediaPlayerEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showQueue = false
    @State private var showInfo = false
    @State private var scrubberValue: Double?
    @State private var palette: [ArtworkPalette.RGB] = []
    @State private var artwork: UIImage?
    @GestureState(resetTransaction: Transaction(animation: .spring(response: 0.28, dampingFraction: 0.85)))
    private var dismissOffset: CGFloat = 0
    private var currentItem: MediaItem? { engine.currentItem }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if let item = currentItem {
                    trackContent(item: item, size: geo.size)
                } else if let radio = engine.radioNowPlaying {
                    radioContent(radio: radio, size: geo.size)
                } else {
                    ContentUnavailableView {
                        Label("Ничего не играет", systemImage: "music.note")
                    } actions: {
                        Button("Свернуть плеер") { dismiss() }
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .offset(y: reduceMotion ? 0 : dismissOffset)
        }
        .background {
            GeometryReader { geo in
                backdrop(width: geo.size.width, height: geo.size.height)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
        .task { await loadArtwork() }
        .onChange(of: engine.currentItem?.id) { _, _ in
            Task { await loadArtwork() }
        }
        .sheet(isPresented: $showQueue) { QueueSheetView() }
        .sheet(isPresented: $showInfo) {
            if let item = engine.currentItem { MediaInfoSheet(item: item) }
        }
    }

    // MARK: - Трек

    private func trackContent(item: MediaItem, size: CGSize) -> some View {
        let side = artworkSide(in: size)

        return VStack(spacing: 0) {
            dismissSurface {
                nowPlayingHeader(item: item)
                    .padding(.top, Spacing.small)
                artworkBlock(item: item, side: side)
            }

            Spacer(minLength: Spacing.mediumLarge)

            titleBlock(item: item)
                .padding(.bottom, Spacing.medium)

            scrubber(item: item)
                .padding(.bottom, Spacing.medium)

            PlayerTransportView(
                isPlaying: engine.isPlaying,
                canGoPrevious: hasPrevious,
                canGoNext: hasNext,
                onPrevious: { engine.previous() },
                onTogglePlay: { engine.togglePlayPause() },
                onNext: { engine.next() }
            )
            .padding(.bottom, Spacing.mediumLarge)

            PlayerActionBarView(
                prioritizesVideoDevices: item.kind == .video,
                onQueue: { showQueue = true }
            )

            Spacer(minLength: Spacing.small)
        }
        .padding(.horizontal, Spacing.large)
        .frame(width: size.width, height: size.height)
    }

    // MARK: - Радио

    private func radioContent(radio: MediaPlayerEngine.RadioNowPlaying, size: CGSize) -> some View {
        let side = artworkSide(in: size)

        return VStack(spacing: 0) {
            dismissSurface {
                radioHeader()
                    .padding(.top, Spacing.small)
                radioArtwork(side: side)
            }

            Spacer(minLength: Spacing.large)

            radioTitleBlock(title: radio.title, subtitle: "Радио · \(radio.subtitle)")

            Spacer(minLength: Spacing.large)

            HStack(spacing: Spacing.xLarge) {
                Button {
                    engine.isPlaying ? engine.pause() : engine.play()
                } label: {
                    Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 44, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 80, height: 72)
                        .contentShape(Rectangle())
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(engine.isPlaying ? "Пауза" : "Воспроизвести")

                Button {
                    RadioService.shared.stop()
                    dismiss()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .frame(width: Size.minTouch, height: Size.minTouch)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Остановить радио")
            }

            Spacer(minLength: Spacing.xLarge)

            HStack(spacing: 0) {
                AirPlayRoutePicker(prioritizesVideoDevices: false, tintColor: .white)
                    .frame(width: 24, height: 24)
                    .frame(maxWidth: .infinity)
                    .frame(height: Size.minTouch)
                    .accessibilityLabel("AirPlay")
            }
            .foregroundStyle(.white.opacity(0.85))

            Spacer(minLength: Spacing.small)
        }
        .padding(.horizontal, Spacing.large)
        .frame(width: size.width, height: size.height)
    }

    private func radioArtwork(side: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: Radius.artworkLarge, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [Color(red: 0.35, green: 0.16, blue: 0.65),
                             Color(red: 0.12, green: 0.25, blue: 0.58)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .frame(width: side, height: side)
            .overlay {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: side * 0.3, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
            }
            .shadow(color: .black.opacity(0.35), radius: 24, y: 14)
            .accessibilityHidden(true)
    }

    // MARK: - Сворачивание

    private func dismissSurface<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0, content: content)
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 16, coordinateSpace: .global)
                    .updating($dismissOffset) { value, offset, _ in
                        let movement = value.translation
                        offset = isDownward(movement) ? movement.height * 0.65 : 0
                    }
                    .onEnded { value in
                        let movement = value.translation
                        guard isDownward(movement) else { return }
                        let projected = value.predictedEndTranslation
                        if movement.height >= 90 ||
                            (movement.height >= 32 && isDownward(projected) && projected.height >= 150) {
                            dismiss()
                        }
                    }
            )
    }

    private func isDownward(_ movement: CGSize) -> Bool {
        movement.height > abs(movement.width) * 1.3
    }

    // MARK: - Геометрия

    /// Обложка ограничена и шириной, и высотой кадра, чтобы не вылезать
    /// за экран ни по одной оси.
    private func artworkSide(in size: CGSize) -> CGFloat {
        max(160, min(size.width - 48, size.height * 0.39, Size.playerArtworkMax))
    }

    // MARK: - Обложка

    private func artworkBlock(item: MediaItem, side: CGFloat) -> some View {
        Group {
            if let artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
            } else {
                ArtworkImage(item: item, size: nil, cornerRadius: Radius.artworkLarge)
            }
        }
        .frame(width: side, height: side)
        .clipShape(RoundedRectangle(cornerRadius: Radius.artworkLarge, style: .continuous))
        .shadow(color: .black.opacity(0.4), radius: 26, y: 14)
        .scaleEffect(engine.isPlaying ? 1 : 0.92)
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.2), value: engine.isPlaying)
        .contentShape(Rectangle())
        .accessibilityLabel("Обложка: \(item.title)")
    }

    // MARK: - Заголовок

    private func titleBlock(item: MediaItem) -> some View {
        HStack(spacing: Spacing.medium) {
            VStack(alignment: .leading, spacing: Spacing.xxSmall) {
                Text(item.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(item.displayArtist)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Button { item.isFavorite.toggle() } label: {
                Image(systemName: item.isFavorite ? "heart.fill" : "heart")
                    .font(.title2)
                    .foregroundStyle(item.isFavorite ? Color.pink : Color.white.opacity(0.9))
                    .frame(width: Size.minTouch, height: Size.minTouch)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel(item.isFavorite ? "Убрать из избранного" : "В избранное")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.title), \(item.displayArtist)")
    }

    private func radioTitleBlock(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxSmall) {
            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(2)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(subtitle)")
    }

    private func nowPlayingHeader(item: MediaItem) -> some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.title3.weight(.semibold))
                    .frame(width: Size.minTouch, height: Size.minTouch)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Свернуть плеер")

            Spacer()

            Text("СЕЙЧАС ИГРАЕТ")
                .font(.caption2.weight(.semibold))
                .tracking(0.7)
                .foregroundStyle(.white.opacity(0.72))

            Spacer()

            Menu {
                Button { item.isFavorite.toggle() } label: {
                    Label(item.isFavorite ? "Убрать из избранного" : "В избранное", systemImage: item.isFavorite ? "heart.slash" : "heart")
                }
                Menu("Скорость") {
                    ForEach(MediaPlayerEngine.availableSpeeds, id: \.self) { value in
                        Button(PlayerActionBarView.speedTitle(value)) { engine.setSpeed(value) }
                    }
                }
                Button { engine.toggleShuffle() } label: {
                    Label(engine.queueLogic.isShuffled ? "Выключить перемешивание" : "Перемешать", systemImage: "shuffle")
                }
                Button { engine.cycleRepeatMode() } label: {
                    Label("Повтор", systemImage: engine.queueLogic.repeatMode.systemImage)
                }
                Divider()
                Button { showInfo = true } label: {
                    Label("Информация", systemImage: "info.circle")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.title3.weight(.semibold))
                    .frame(width: Size.minTouch, height: Size.minTouch)
            }
            .accessibilityLabel("Дополнительно")
        }
        .foregroundStyle(.white)
    }

    private func radioHeader() -> some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "chevron.down")
                    .font(.title3.weight(.semibold))
                    .frame(width: Size.minTouch, height: Size.minTouch)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Свернуть плеер")

            Spacer()
            Text("РАДИО")
                .font(.caption2.weight(.semibold))
                .tracking(0.7)
                .foregroundStyle(.white.opacity(0.72))
            Spacer()

            Color.clear.frame(width: Size.minTouch, height: Size.minTouch)
        }
    }

    // MARK: - Перемотка

    private func scrubber(item: MediaItem) -> some View {
        let duration = max(item.duration, 1)
        let position = min(max(scrubberValue ?? engine.displayedPosition, 0), duration)

        return PlayerScrubberView(
            duration: item.duration,
            position: position,
            onScrub: { scrubberValue = $0 },
            onCommit: { value in
                engine.seek(to: value)
                scrubberValue = nil
            }
        )
    }

    private var hasNext: Bool {
        engine.queueLogic.next() != nil || engine.queueLogic.repeatMode != .off
    }

    private var hasPrevious: Bool {
        engine.queueLogic.previous() != nil || engine.displayedPosition > 3
    }

    // MARK: - Фон

    /// Фон получает точный размер кадра и обрезается: размытая картинка —
    /// greedy-вью и иначе навязывает ZStack свой натуральный размер.
    private func backdrop(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Color.black
            if let artwork {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
                    .frame(width: width, height: height)
                    .clipped()
                    .blur(radius: 90, opaque: true)
                    .saturation(1.4)
                    .opacity(0.55)
            }
            if palette.count == 3 {
                MeshGradient(
                    width: 2, height: 2,
                    points: [
                        SIMD2<Float>(0, 0), SIMD2<Float>(1, 0),
                        SIMD2<Float>(0, 1), SIMD2<Float>(1, 1)
                    ],
                    colors: [
                        color(palette[0]), color(palette[1]),
                        color(palette[2]), color(palette[0]).opacity(0.9)
                    ]
                )
                .frame(width: width, height: height)
                .clipped()
                .opacity(0.42)
            }
            LinearGradient(
                colors: [.black.opacity(0.28), .black.opacity(0.62)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .frame(width: width, height: height)
        .clipped()
    }

    private func color(_ rgb: ArtworkPalette.RGB) -> Color {
        Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    // MARK: - Обложка из кэша

    private func loadArtwork() async {
        artwork = nil
        palette = []
        guard let fileName = currentItem?.artworkFileName,
              let cgImage = await ArtworkCacheService.shared.loadImage(fileName: fileName) else { return }
        let colors = await Task.detached(priority: .utility) {
            ArtworkPalette.extract(from: cgImage)
        }.value
        artwork = UIImage(cgImage: cgImage)
        palette = colors
    }
}
