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
/// Жесты: свайп ← → по обложке и заголовку — соседний трек; свайп вниз —
/// закрытие (системный жест листа, контент не в ScrollView и не перехватывает
/// его); двойной тап по обложке — пауза/воспроизведение.
struct FullScreenAudioPlayerView: View {
    @Environment(MediaPlayerEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showQueue = false
    @State private var showInfo = false
    @State private var scrubberValue: Double?
    @State private var palette: [ArtworkPalette.RGB] = []
    @State private var artwork: UIImage?
    @State private var swipeOffset: CGFloat = 0
    @State private var swipeTick = 0

    private let pageDistance: CGFloat = 300

    private var currentItem: MediaItem? { engine.currentItem }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                backdrop(width: geo.size.width, height: geo.size.height)

                if let item = currentItem {
                    trackContent(item: item, size: geo.size)
                } else if let radio = engine.radioNowPlaying {
                    radioContent(radio: radio, size: geo.size)
                } else {
                    ContentUnavailableView("Ничего не играет", systemImage: "music.note")
                        .foregroundStyle(.white)
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .task { await loadArtwork() }
        .onChange(of: engine.currentItem?.id) { _, _ in
            Task { await loadArtwork() }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: swipeTick)
        .sheet(isPresented: $showQueue) { QueueSheetView() }
        .sheet(isPresented: $showInfo) {
            if let item = engine.currentItem { MediaInfoSheet(item: item) }
        }
    }

    // MARK: - Трек

    private func trackContent(item: MediaItem, size: CGSize) -> some View {
        let side = artworkSide(in: size)

        return VStack(spacing: 0) {
            Spacer(minLength: Spacing.large)

            artworkBlock(item: item, side: side)

            Spacer(minLength: Spacing.large)

            titleBlock(title: item.title, subtitle: item.displayArtist)
                .padding(.bottom, Spacing.medium)

            scrubber(item: item)
                .padding(.bottom, Spacing.medium)

            PlayerTransportView(
                isPlaying: engine.isPlaying,
                canGoPrevious: hasPrevious,
                canGoNext: hasNext,
                isShuffled: engine.queueLogic.isShuffled,
                repeatMode: engine.queueLogic.repeatMode,
                onShuffle: { engine.toggleShuffle() },
                onPrevious: { engine.previous() },
                onTogglePlay: { engine.togglePlayPause() },
                onNext: { engine.next() },
                onCycleRepeat: { engine.cycleRepeatMode() }
            )
            .padding(.bottom, Spacing.large)

            PlayerActionBarView(
                isFavorite: item.isFavorite,
                speed: engine.playbackSpeed,
                prioritizesVideoDevices: item.kind == .video,
                onQueue: { showQueue = true },
                onSpeed: { engine.setSpeed($0) },
                onFavorite: { item.isFavorite.toggle() },
                onInfo: { showInfo = true }
            )

            Spacer(minLength: Spacing.small)
        }
        .padding(.horizontal, Spacing.large)
        .frame(width: size.width, height: size.height)
        .contentShape(Rectangle())
        // simultaneous: не мешает системному свайпу-вниз закрытия листа,
        // но ловит горизонтальные движения по всей области.
        .simultaneousGesture(horizontalSwipe)
    }

    // MARK: - Радио

    private func radioContent(radio: MediaPlayerEngine.RadioNowPlaying, size: CGSize) -> some View {
        let side = artworkSide(in: size)

        return VStack(spacing: 0) {
            Spacer(minLength: Spacing.large)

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
                .overlay(
                    Image(systemName: "antenna.radiowaves.left.and.right")
                        .font(.system(size: side * 0.3, weight: .medium))
                        .foregroundStyle(.white.opacity(0.9))
                )
                .shadow(color: .black.opacity(0.35), radius: 24, y: 14)
                .accessibilityHidden(true)

            Spacer(minLength: Spacing.large)

            titleBlock(title: radio.title, subtitle: "Радио · \(radio.subtitle)")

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

    // MARK: - Геометрия

    /// Обложка ограничена и шириной, и высотой кадра, чтобы не вылезать
    /// за экран ни по одной оси.
    private func artworkSide(in size: CGSize) -> CGFloat {
        max(160, min(size.width - 56, size.height * 0.42, Size.playerArtworkMax))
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
        .offset(x: swipeOffset)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { engine.togglePlayPause() }
        .accessibilityLabel("Обложка: \(item.title)")
        .accessibilityHint("Двойное касание — пауза или воспроизведение")
    }

    // MARK: - Заголовок

    private func titleBlock(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxSmall) {
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(subtitle)")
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

    // MARK: - Жесты

    private var horizontalSwipe: some Gesture {
        DragGesture(minimumDistance: 16)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) * 1.3 else { return }
                let raw = value.translation.width
                let goingNext = raw < 0
                let allowed = goingNext ? hasNext : hasPrevious
                let clamped = allowed ? raw : raw * 0.18
                swipeOffset = min(max(clamped, -pageDistance), pageDistance)
            }
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) * 1.3 else {
                    resetSwipe()
                    return
                }
                let distance = abs(value.translation.width)
                let projected = abs(value.predictedEndTranslation.width)
                let shouldCommit = distance > pageDistance * 0.2 || projected > pageDistance * 0.3
                let goingNext = value.translation.width < 0
                guard shouldCommit, (goingNext ? hasNext : hasPrevious) else {
                    resetSwipe()
                    return
                }
                swipeTick += 1
                let animation: Animation? = reduceMotion
                    ? nil
                    : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.22)
                withAnimation(animation) {
                    swipeOffset = goingNext ? -pageDistance : pageDistance
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 220))
                    if goingNext { engine.next() } else { engine.previous() }
                    resetSwipe()
                }
            }
    }

    private func resetSwipe() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { swipeOffset = 0 }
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
