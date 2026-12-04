import SwiftUI
import UIKit

/// Обложка из кэша с плейсхолдером. Загрузка — фоновая, через ArtworkCacheService.
struct ArtworkImage: View {
    let item: MediaItem
    /// nil — размер берётся из внешней геометрии (полноэкранный плеер).
    var size: CGFloat? = Size.rowArtwork
    var cornerRadius: CGFloat = Radius.artworkRow
    /// Для широких видео-превью соотношение задаётся снаружи.
    var aspectRatio: CGFloat?

    @State private var image: UIImage?

    var body: some View {
        // При size == nil НЕ применяем aspectRatio(nil): с nil-аспектом
        // SwiftUI берёт внутренний аспект контента (у плейсхолдера —
        // пропорции SF-глифа) и сжимает вью вместо заполнения фрейма.
        Group {
            if size == nil && aspectRatio == nil {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            } else {
                content
                    .frame(
                        width: aspectRatio == nil ? size : nil,
                        height: aspectRatio == nil ? size : nil
                    )
                    .aspectRatio(aspectRatio, contentMode: .fit)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        }
        .task(id: item.artworkFileName) {
            guard let fileName = item.artworkFileName,
                  let cgImage = await ArtworkCacheService.shared.loadImage(fileName: fileName) else { return }
            image = UIImage(cgImage: cgImage)
        }
    }

    @ViewBuilder
    private var content: some View {
        if let image {
            if size == nil {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            } else {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            }
        } else {
            ArtworkPlaceholder(kind: item.kind, size: size)
        }
    }
}

/// Плейсхолдер без обложки: мягкий градиент и символ типа контента.
struct ArtworkPlaceholder: View {
    let kind: MediaKind
    var size: CGFloat?

    var body: some View {
        ZStack {
            LinearGradient(
                colors: kind == .video
                    ? [Color.indigo.opacity(0.5), Color.purple.opacity(0.35)]
                    : [Color.blue.opacity(0.45), Color.teal.opacity(0.3)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Image(systemName: kind == .video ? "film" : "music.note")
                .font(.system(size: max(12, (size ?? 80) * 0.34)))
                .foregroundStyle(.white.opacity(0.85))
        }
        .accessibilityHidden(true)
    }
}

enum TimeFormatting {
    static func string(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    /// Оставшееся время со знаком минус, как в Apple Music.
    static func remaining(_ duration: TimeInterval, _ position: TimeInterval) -> String {
        "-" + string(max(0, duration - position))
    }
}

/// Порядок сортировки библиотеки (используется музыкой и видео).
enum MediaSortOrder: String, CaseIterable, Identifiable {
    case dateAdded, title, artist, duration, fileSize

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dateAdded: return "По дате добавления"
        case .title: return "По названию"
        case .artist: return "По исполнителю"
        case .duration: return "По длительности"
        case .fileSize: return "По размеру файла"
        }
    }

    func sort(_ items: [MediaItem]) -> [MediaItem] {
        switch self {
        case .dateAdded: return items.sorted { $0.dateAdded > $1.dateAdded }
        case .title: return items.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
        case .artist: return items.sorted { $0.displayArtist.localizedCaseInsensitiveCompare($1.displayArtist) == .orderedAscending }
        case .duration: return items.sorted { $0.duration > $1.duration }
        case .fileSize: return items.sorted { $0.fileSize > $1.fileSize }
        }
    }
}

/// Строка медиафайла в списках: обложка, название, исполнитель, длительность.
/// Текущий трек подсвечивается акцентом и значком воспроизведения.
struct MediaRowView: View {
    let item: MediaItem
    var showsStorageBadge = true

    @Environment(MediaPlayerEngine.self) private var engine

    private var isCurrent: Bool { engine.currentItem?.id == item.id }

    var body: some View {
        HStack(spacing: Spacing.small) {
            ArtworkImage(item: item, size: Size.rowArtwork, cornerRadius: Radius.artworkRow)
                .overlay(alignment: .bottomTrailing) {
                    if isCurrent {
                        Image(systemName: engine.isPlaying ? "waveform" : "pause.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                            .padding(3)
                            .background(.black.opacity(0.55), in: Circle())
                            .padding(3)
                    }
                }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: Spacing.xxSmall) {
                    Text(item.title)
                        .font(.body.weight(isCurrent ? .semibold : .regular))
                        .foregroundStyle(isCurrent ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary))
                        .lineLimit(1)
                    if showsStorageBadge, item.storageType == .securityBookmark {
                        Image(systemName: "link")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    if item.isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.caption2)
                            .foregroundStyle(.pink)
                            .accessibilityHidden(true)
                    }
                }
                Text(item.displayArtist)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: Spacing.xSmall)

            Text(TimeFormatting.string(item.duration))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        // Стабильная высота строки: без неё индикатор прокрутки «прыгает».
        .frame(minHeight: 56)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityAddTraits(.isButton)
    }

    private var accessibilityDescription: String {
        var parts = [item.title, item.displayArtist]
        if item.isFavorite { parts.append("избранное") }
        if isCurrent { parts.append(engine.isPlaying ? "играет" : "на паузе") }
        return parts.joined(separator: ", ")
    }
}
