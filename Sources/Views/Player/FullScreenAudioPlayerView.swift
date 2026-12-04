import SwiftUI
import UIKit
import CoreGraphics

/// Раскрытый аудиоплеер.
///
/// Структура: размытый фон от обложки → вертикальный контент
/// (обложка · заголовок · перемотка · транспорт · нижний ряд).
///
/// Жесты:
/// • свайп ← → по ЛЮБОЙ области — следующий/предыдущий трек (обложка едет
///   за пальцем, как в Apple Music);
/// • свайп вниз — закрыть плеер;
/// • двойной тап по обложке — пауза/воспроизведение;
/// • долгое нажатие по обложке — контекстное меню (избранное, очередь, инфо).
///
/// Геометрия: корневой GeometryReader даёт фактический размер кадра, фон и
/// контент получают его явно. Обложка ограничена и шириной, и остатком
/// высоты, поэтому не может вылезти за экран ни по одной оси.
struct FullScreenAudioPlayerView: View {
    @Environment(MediaPlayerEngine.self) private var engine
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showQueue = false
    @State private var showInfo = false
    @State private var scrubberValue: Double?
    @State private var palette: [ArtworkPalette.RGB] = []
    @State private var artwork: UIImage?

    @State private var artworkDrag: CGFloat = 0
    @State private var swipeBusy = false
    @State private var swipeTick = 0

    /// Высота всего, кроме обложки: заголовки, перемотка, транспорт и нижний
    /// ряд с отступами (измерено по фактическим размерам элементов).
    private let chromeHeight: CGFloat = 300
    private let pageDistance: CGFloat = 300

    private var currentItem: MediaItem? { engine.currentItem }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                backdrop(width: geo.size.width, height: geo.size.height)

                if let item = currentItem {
                    playerContent(item: item, size: geo.size)
                } else {
                    ContentUnavailableView("Ничего не играет", systemImage: "music.note")
                        .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .task(id: currentItem?.artworkFileName) { await loadArtwork() }
        .sensoryFeedback(.impact(weight: .light), trigger: swipeTick)
        .sheet(isPresented: $showQueue) { QueueSheetView() }
        .sheet(isPresented: $showInfo) {
            if let item = currentItem { MediaInfoSheet(item: item) }
        }
    }

    // MARK: - Content

    private func playerContent(item: MediaItem, size: CGSize) -> some View {
        // Высота дока действий (капсула + отступы): из неё считаем и
        // доступную высоту под обложку, и центрирование середины.
        let dockHeight: CGFloat = 76
        let middleHeight = max(0, size.height - dockHeight)
        let side = artworkSide(in: CGSize(width: size.width, height: middleHeight))

        // Двухуровневая композиция: прокручиваемая СЕРЕДИНА, отцентрованная
        // по доступной высоте (Spacer'ы внутри minHeight), и закреплённый
        // док действий внизу. Пустого поля под транспортом больше нет.
        return VStack(spacing: 0) {
            ScrollView(.vertical) {
                VStack(spacing: 0) {
                    Spacer(minLength: Spacing.medium)

                    artworkBlock(item: item, side: side)
                        .padding(.bottom, Spacing.large)

                    titleBlock(item: item)
                        .padding(.bottom, Spacing.medium)

                    scrubber(item: item)
                        .padding(.bottom, Spacing.xSmall)

                    PlayerTransportView(
                        isPlaying: engine.isPlaying,
                        isShuffled: engine.queueLogic.isShuffled,
                        repeatMode: engine.queueLogic.repeatMode,
                        onShuffle: { engine.toggleShuffle() },
                        onPrevious: { engine.previous() },
                        onTogglePlay: { engine.togglePlayPause() },
                        onNext: { engine.next() },
                        onCycleRepeat: { engine.cycleRepeatMode() }
                    )

                    Spacer(minLength: Spacing.large)
                }
                .padding(.horizontal, Spacing.large)
                .frame(maxWidth: .infinity)
                .frame(minHeight: middleHeight)
                .contentShape(Rectangle())
                .simultaneousGesture(horizontalSwipe)
            }
            .scrollIndicators(.hidden)
            .frame(height: middleHeight)

            PlayerActionBarView(
                isFavorite: item.isFavorite,
                speed: engine.playbackSpeed,
                prioritizesVideoDevices: item.kind == .video,
                onQueue: { showQueue = true },
                onSpeed: { engine.setSpeed($0) },
                onFavorite: { item.isFavorite.toggle() },
                onInfo: { showInfo = true }
            )
            .padding(.horizontal, Spacing.large)
            .padding(.bottom, Spacing.small)
        }
        .frame(width: size.width, height: size.height)
        .simultaneousGesture(dismissDrag)
    }

    // MARK: - Геометрия

    private func artworkSide(in size: CGSize) -> CGFloat {
        max(140, min(size.width - 64, size.height - chromeHeight, Size.playerArtworkMax))
    }

    // MARK: - Обложка

    private func artworkBlock(item: MediaItem, side: CGFloat) -> some View {
        artworkView(item: item)
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: Radius.artworkLarge, style: .continuous))
            .shadow(color: .black.opacity(0.45), radius: 28, y: 16)
            .scaleEffect(engine.isPlaying ? 1 : 0.9)
            .animation(reduceMotion ? nil : .spring(response: 0.45, dampingFraction: 0.78), value: engine.isPlaying)
            .offset(x: artworkDrag)
            .contentShape(Rectangle())
            .onTapGesture(count: 2) { engine.togglePlayPause() }
            .contextMenu {
                Button {
                    item.isFavorite.toggle()
                } label: {
                    Label(item.isFavorite ? "Убрать из избранного" : "В избранное",
                          systemImage: item.isFavorite ? "heart.slash" : "heart")
                }
                Button { showQueue = true } label: {
                    Label("Очередь", systemImage: "list.bullet")
                }
                Button { showInfo = true } label: {
                    Label("Информация", systemImage: "info.circle")
                }
            }
            .accessibilityAddTraits(.isImage)
            .accessibilityLabel("Обложка: \(item.title)")
            .accessibilityHint("Двойное касание — пауза или воспроизведение")
    }

    @ViewBuilder
    private func artworkView(item: MediaItem) -> some View {
        if let artwork {
            Image(uiImage: artwork)
                .resizable()
                .scaledToFill()
        } else {
            ArtworkImage(item: item, size: nil, cornerRadius: Radius.artworkLarge)
        }
    }

    // MARK: - Заголовок

    private func titleBlock(item: MediaItem) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xxSmall) {
            Text(item.title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
            Text(item.displayArtist)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.title), \(item.displayArtist)")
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
                guard !swipeBusy,
                      abs(value.translation.width) > abs(value.translation.height) * 1.2 else { return }
                let raw = value.translation.width
                let goingNext = raw < 0
                let allowed = goingNext ? hasNext : hasPrevious
                let clamped = allowed ? raw : raw * 0.18
                artworkDrag = min(max(clamped, -pageDistance), pageDistance)
            }
            .onEnded { value in
                guard !swipeBusy,
                      abs(value.translation.width) > abs(value.translation.height) * 1.2 else {
                    resetDrag()
                    return
                }
                let distance = abs(value.translation.width)
                let projected = abs(value.predictedEndTranslation.width)
                let shouldCommit = distance > pageDistance * 0.2 || projected > pageDistance * 0.3
                let goingNext = value.translation.width < 0
                guard shouldCommit, (goingNext ? hasNext : hasPrevious) else {
                    resetDrag()
                    return
                }
                swipeBusy = true
                swipeTick += 1
                let animation: Animation? = reduceMotion
                    ? nil
                    : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.24)
                withAnimation(animation) {
                    artworkDrag = goingNext ? -pageDistance : pageDistance
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(reduceMotion ? 0 : 230))
                    if goingNext { engine.next() } else { engine.previous() }
                    resetDrag()
                    swipeBusy = false
                }
            }
    }

    private var dismissDrag: some Gesture {
        DragGesture(minimumDistance: 40)
            .onEnded { value in
                let dy = value.translation.height
                let dx = abs(value.translation.width)
                guard dy > 120, dy > dx * 1.5 else { return }
                dismiss()
            }
    }

    private func resetDrag() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { artworkDrag = 0 }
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
