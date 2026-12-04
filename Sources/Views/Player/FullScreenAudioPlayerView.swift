import SwiftUI
import UIKit
import CoreGraphics

/// Раскрытый плеер в стиле Apple Music: обложка, заголовок с избранным/меню,
/// перемотка (или LIVE-индикатор для радио), транспорт, громкость и нижний
/// стеклянный ряд действий.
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
    @State private var swipeDirection: Edge = .trailing
    @State private var swipeTick = 0

    var body: some View {
        GeometryReader { geo in
            ZStack {
                backdrop(width: geo.size.width, height: geo.size.height)

                if let item = engine.currentItem {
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
        .task(id: engine.currentItem?.artworkFileName) { await loadArtwork() }
        .sensoryFeedback(.impact(weight: .light), trigger: swipeTick)
        .sheet(isPresented: $showQueue) { QueueSheetView() }
        .sheet(isPresented: $showInfo) {
            if let item = engine.currentItem { MediaInfoSheet(item: item) }
        }
    }

    // MARK: - Трек

    private func trackContent(item: MediaItem, size: CGSize) -> some View {
        let side = max(160, min(size.width - 56, size.height * 0.43, Size.playerArtworkMax))

        return VStack(spacing: 0) {
            Spacer(minLength: Spacing.large)

            artworkBlock(item: item, side: side)
                .id(item.id)
                .transition(
                    reduceMotion
                        ? .opacity
                        : .asymmetric(
                            insertion: .move(edge: swipeDirection).combined(with: .opacity),
                            removal: .move(edge: swipeDirection == .trailing ? .leading : .trailing).combined(with: .opacity)
                        )
                )

            Spacer(minLength: Spacing.mediumLarge)

            titleRow(item: item)
                .padding(.bottom, Spacing.medium)

            scrubber(item: item)
                .padding(.bottom, Spacing.medium)

            PlayerTransportView(
                isPlaying: engine.isPlaying,
                canGoPrevious: hasPrevious,
                canGoNext: hasNext,
                onPrevious: {
                    swipeDirection = .leading
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) {
                        engine.previous()
                    }
                },
                onTogglePlay: { engine.togglePlayPause() },
                onNext: {
                    swipeDirection = .trailing
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) {
                        engine.next()
                    }
                }
            )
            .padding(.bottom, Spacing.mediumLarge)

            volumeSlider
                .padding(.bottom, Spacing.mediumLarge)

            PlayerActionBarView(
                speed: engine.playbackSpeed,
                isShuffled: engine.queueLogic.isShuffled,
                repeatMode: engine.queueLogic.repeatMode,
                prioritizesVideoDevices: item.kind == .video,
                onSpeed: { engine.setSpeed($0) },
                onShuffle: { engine.toggleShuffle() },
                onCycleRepeat: { engine.cycleRepeatMode() },
                onQueue: { showQueue = true }
            )
            .padding(.bottom, Spacing.medium)
        }
        .padding(.horizontal, Spacing.large)
        .frame(width: size.width, height: size.height)
    }

    // MARK: - Радио

    private func radioContent(radio: MediaPlayerEngine.RadioNowPlaying, size: CGSize) -> some View {
        let side = max(160, min(size.width - 56, size.height * 0.43, Size.playerArtworkMax))

        return VStack(spacing: 0) {
            Spacer(minLength: Spacing.large)

            ZStack {
                RoundedRectangle(cornerRadius: Radius.artworkLarge, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.35, green: 0.16, blue: 0.65), Color(red: 0.12, green: 0.25, blue: 0.58)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: side * 0.32, weight: .medium))
                    .foregroundStyle(.white.opacity(0.9))
                    .symbolEffect(.variableColor.iterative, options: .repeating, isActive: engine.isPlaying)
            }
            .frame(width: side, height: side)
            .shadow(color: .black.opacity(engine.isPlaying ? 0.45 : 0.2), radius: engine.isPlaying ? 26 : 12, y: engine.isPlaying ? 14 : 6)
            .scaleEffect(engine.isPlaying ? 1 : 0.86)
            .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.25), value: engine.isPlaying)

            Spacer(minLength: Spacing.mediumLarge)

            VStack(alignment: .leading, spacing: Spacing.xxSmall) {
                Text(radio.title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                Text("Радио · \(radio.subtitle)")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, Spacing.medium)

            HStack(spacing: Spacing.xSmall) {
                Circle()
                    .fill(engine.isPlaying ? Color.red : Color.white.opacity(0.4))
                    .frame(width: 8, height: 8)
                Text(engine.isPlaying ? "ПРЯМОЙ ЭФИР" : "ПАУЗА")
                    .font(.caption.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.75))
                Spacer()
            }
            .frame(height: 36)
            .padding(.bottom, Spacing.medium)

            HStack(spacing: Spacing.xxLarge) {
                Button {
                    engine.isPlaying ? engine.pause() : engine.play()
                } label: {
                    Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 72, height: 72)
                        .contentShape(Circle())
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(engine.isPlaying ? "Пауза" : "Воспроизвести")

                Button {
                    RadioService.shared.stop()
                    dismiss()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 56, height: 56)
                        .contentShape(Circle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Остановить радио")
            }
            .padding(.bottom, Spacing.mediumLarge)

            volumeSlider
                .padding(.bottom, Spacing.mediumLarge)

            GlassEffectContainer(spacing: 12) {
                HStack(spacing: Spacing.medium) {
                    AirPlayRoutePicker(prioritizesVideoDevices: false, tintColor: .white)
                        .frame(width: 24, height: 24)
                        .frame(width: Size.minTouch, height: Size.minTouch)
                        .glassEffect(.regular.interactive(), in: Circle())
                        .accessibilityLabel("AirPlay")
                }
            }
            .padding(.bottom, Spacing.medium)
        }
        .padding(.horizontal, Spacing.large)
        .frame(width: size.width, height: size.height)
    }

    // MARK: - Обложка

    private func artworkBlock(item: MediaItem, side: CGFloat) -> some View {
        artworkView(item: item)
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: Radius.artworkLarge, style: .continuous))
            .shadow(
                color: .black.opacity(engine.isPlaying ? 0.45 : 0.22),
                radius: engine.isPlaying ? 26 : 12,
                y: engine.isPlaying ? 14 : 6
            )
            .scaleEffect(engine.isPlaying ? 1 : 0.86)
            .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.25), value: engine.isPlaying)
            .offset(x: artworkDrag)
            .contentShape(Rectangle())
            .gesture(horizontalSwipe)
            .onTapGesture(count: 2) { engine.togglePlayPause() }
            .contextMenu {
                Button {
                    item.isFavorite.toggle()
                } label: {
                    Label(
                        item.isFavorite ? "Убрать из избранного" : "В избранное",
                        systemImage: item.isFavorite ? "heart.slash" : "heart"
                    )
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

    // MARK: - Заголовок + Избранное + Меню

    private func titleRow(item: MediaItem) -> some View {
        HStack(alignment: .center, spacing: Spacing.small) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                Text(item.displayArtist)
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(item.title), \(item.displayArtist)")

            GlassEffectContainer(spacing: 8) {
                HStack(spacing: Spacing.xSmall) {
                    Button {
                        item.isFavorite.toggle()
                    } label: {
                        Image(systemName: item.isFavorite ? "heart.fill" : "heart")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(item.isFavorite ? Color.pink : Color.white.opacity(0.9))
                            .frame(width: 36, height: 36)
                            .contentShape(Circle())
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(PressableStyle())
                    .glassEffect(.regular.interactive(), in: Circle())
                    .sensoryFeedback(.selection, trigger: item.isFavorite)
                    .accessibilityLabel(item.isFavorite ? "Убрать из избранного" : "В избранное")

                    Menu {
                        Button { showInfo = true } label: {
                            Label("Информация о треке", systemImage: "info.circle")
                        }
                        Button { showQueue = true } label: {
                            Label("Открыть очередь", systemImage: "list.bullet")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.9))
                            .frame(width: 36, height: 36)
                            .contentShape(Circle())
                    }
                    .glassEffect(.regular.interactive(), in: Circle())
                    .accessibilityLabel("Дополнительно")
                }
            }
        }
    }

    // MARK: - Перемотка и громкость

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

    private var volumeSlider: some View {
        @Bindable var engine = engine
        return HStack(spacing: Spacing.small) {
            Image(systemName: "speaker.fill")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.55))
                .accessibilityHidden(true)

            CapsuleSlider(
                value: Binding(
                    get: { Double(engine.volume) },
                    set: { engine.volume = Float($0) }
                ),
                range: 0...1,
                idleHeight: 5,
                activeHeight: 8,
                fillColor: .white.opacity(0.85)
            )
            .frame(height: 22)
            .accessibilityLabel("Громкость")

            Image(systemName: "speaker.wave.3.fill")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.55))
                .accessibilityHidden(true)
        }
    }

    // MARK: - Свайп обложки (переключение треков)

    private var horizontalSwipe: some Gesture {
        DragGesture(minimumDistance: 16)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                let raw = value.translation.width
                let goingNext = raw < 0
                let allowed = goingNext ? hasNext : hasPrevious
                artworkDrag = allowed ? raw * 0.65 : raw * 0.18
            }
            .onEnded { value in
                let distance = abs(value.translation.width)
                let projected = abs(value.predictedEndTranslation.width)
                let shouldCommit = (distance > 70 || projected > 140)
                    && abs(value.translation.width) > abs(value.translation.height)
                let goingNext = value.translation.width < 0

                if shouldCommit, (goingNext ? hasNext : hasPrevious) {
                    swipeTick += 1
                    swipeDirection = goingNext ? .trailing : .leading
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) {
                        artworkDrag = 0
                        if goingNext { engine.next() } else { engine.previous() }
                    }
                } else {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.25)) {
                        artworkDrag = 0
                    }
                }
            }
    }

    private var hasNext: Bool {
        engine.queueLogic.next() != nil || engine.queueLogic.repeatMode != .off
    }

    private var hasPrevious: Bool {
        engine.queueLogic.previous() != nil || engine.displayedPosition > 3
    }

    // MARK: - Фон

    private func backdrop(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Color.black
            if let artwork, engine.currentItem != nil {
                Image(uiImage: artwork)
                    .resizable()
                    .scaledToFill()
                    .frame(width: width, height: height)
                    .clipped()
                    .blur(radius: 90, opaque: true)
                    .saturation(1.4)
                    .opacity(0.55)
            }
            if palette.count == 3, engine.currentItem != nil {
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
                .opacity(0.45)
            } else if engine.radioNowPlaying != nil {
                LinearGradient(
                    colors: [
                        Color(red: 0.24, green: 0.12, blue: 0.48),
                        Color(red: 0.08, green: 0.16, blue: 0.36),
                        Color.black
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(width: width, height: height)
            }
            Color.black.opacity(0.22)
        }
        .frame(width: width, height: height)
        .clipped()
        .ignoresSafeArea()
    }

    private func color(_ rgb: ArtworkPalette.RGB) -> Color {
        Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    // MARK: - Обложка из кэша

    private func loadArtwork() async {
        artwork = nil
        palette = []
        guard let fileName = engine.currentItem?.artworkFileName,
              let cgImage = await ArtworkCacheService.shared.loadImage(fileName: fileName) else { return }
        let colors = await Task.detached(priority: .utility) {
            ArtworkPalette.extract(from: cgImage)
        }.value
        artwork = UIImage(cgImage: cgImage)
        palette = colors
    }
}
