import SwiftUI
import SwiftData

/// «Музыка» — страница по образцу медиатеки Apple Music: заголовок в одну
/// строку с кнопками, строки «Все треки» / «Избранное», ниже — сетка
/// плейлистов с закреплением (pin) и перетаскиванием порядка.
///
/// Специально НЕ List: NavigationLink внутри List-секций получает системные
/// шевроны и участвует в жесте «назад» как строка — отсюда были «стрелки у
/// карточек» и «перебор всех альбомов при возврате».
struct MusicLibraryView: View {
    @Environment(AppEnvironment.self) private var app

    @Query(filter: #Predicate<MediaItem> { $0.kindRaw == "audio" })
    private var items: [MediaItem]

    @Query private var playlists: [Playlist]

    @State private var path = NavigationPath()
    @State private var showCreatePlaylist = false

    private var audioPlaylists: [Playlist] {
        PlaylistOrdering.sorted(playlists, kind: .audio)
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if items.isEmpty {
                    emptyState
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            header
                            rows
                        }
                    }
                    .scrollIndicators(.hidden)
                    // Пул-ту-рефреш: ручной перескан папки.
                    .refreshable { await app.rescanLibrary() }
                }
            }
            // Навбар скрыт, как в медиатеке Apple Music: крупный заголовок и
            // кнопка «+» живут в одной строке внутри контента.
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: MusicRoute.self) { route in
                switch route {
                case .songs: SongsPage(kind: .audio)
                case .favorites: FavoritesPage(kind: .audio)
                case .playlists: PlaylistsPage(kind: .audio)
                case .albums: AlbumsPage()
                case .album(let id): AlbumDetailPage(albumID: id)
                case .artists: ArtistsPage()
                case .artist(let id): ArtistDetailPage(artistID: id)
                }
            }
            .navigationDestination(for: UUID.self) { id in
                PlaylistDetailResolver(id: id)
            }
            .sheet(isPresented: $showCreatePlaylist) {
                PlaylistCreateSheet(kind: .audio)
            }
        }
    }

    /// Пустое состояние: заголовок сверху, по центру — пояснение и действие.
    private var emptyState: some View {
        VStack(spacing: 0) {
            header
            Spacer(minLength: 0)
            ContentUnavailableView {
                Label("Музыки пока нет", systemImage: "music.note")
            } description: {
                Text("Скопируйте файлы в папку StrayWave в приложении «Файлы» или добавьте их из хранилища.")
            } actions: {
                Button {
                    FilePickerPresenter.present { urls in
                        Task { await app.importer.importFromFiles(urls: urls) }
                    }
                } label: {
                    Text("Добавить из «Файлов»…")
                }
                .buttonStyle(.borderedProminent)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Музыка")
                .font(.system(size: 32, weight: .bold))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Menu {
                Button {
                    FilePickerPresenter.present { urls in
                        Task { await app.importer.importFromFiles(urls: urls) }
                    }
                } label: {
                    Label("Добавить из «Файлов»…", systemImage: "folder")
                }
                Button {
                    showCreatePlaylist = true
                } label: {
                    Label("Новый плейлист", systemImage: "music.note.list")
                }
            } label: {
                Image(systemName: "plus")
                    .font(.title3.weight(.medium))
                    .frame(width: Size.minTouch, height: Size.minTouch)
                    .background(.thinMaterial, in: Circle())
                    .contentShape(Circle())
            }
            .accessibilityLabel("Добавить")
        }
        .padding(.horizontal, Spacing.mediumLarge)
        .padding(.top, Spacing.xxSmall)
        .padding(.bottom, Spacing.small)
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            categoryRow("Все треки", icon: "music.note") { path.append(MusicRoute.songs) }
            divider
            categoryRow("Избранное", icon: "heart") { path.append(MusicRoute.favorites) }

            if !audioPlaylists.isEmpty {
                sectionHeader("Плейлисты")
                PlaylistGrid(kind: .audio)
                    .padding(.horizontal, Spacing.mediumLarge)
            }
        }
        .padding(.bottom, Spacing.medium)
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.title3.weight(.bold))
            .padding(.horizontal, Spacing.mediumLarge)
            .padding(.top, Spacing.xLarge)
            .padding(.bottom, Spacing.small)
    }

    /// Строка категории: стеклянная иконка в круге, название, шеврон.
    private func categoryRow(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Spacing.medium) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.tint)
                    .frame(width: 34, height: 34)
                    .background(.thinMaterial, in: Circle())
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer(minLength: Spacing.xSmall)
                Image(systemName: "chevron.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, Spacing.mediumLarge)
            .padding(.vertical, Spacing.small)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
    }

    private var divider: some View {
        Divider()
            .padding(.leading, Spacing.mediumLarge + 34 + Spacing.medium)
    }
}

/// Квадратная плитка трека для «Недавно добавлено».
struct TrackTile: View {
    let item: MediaItem

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ArtworkImage(item: item, size: nil)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            Text(item.title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Text(item.displayArtist)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}
