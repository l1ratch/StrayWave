import SwiftUI
import SwiftData

/// «Видео» — как «Музыка»: строки категорий сверху (Плейлисты / Избранное),
/// внизу — сетка «Недавно добавленные».
struct VideoLibraryView: View {
    @Environment(AppEnvironment.self) private var app

    @Query(filter: #Predicate<MediaItem> { $0.kindRaw == "video" })
    private var items: [MediaItem]

    @State private var path = NavigationPath()
    @State private var showCreatePlaylist = false

    private var recent: [MediaItem] {
        items.sorted { $0.dateAdded > $1.dateAdded }
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if items.isEmpty {
                    VStack(spacing: 0) {
                        AppPageHeader("Видео") { addMenu }
                        ContentUnavailableView {
                        Label("Видео пока нет", systemImage: "film")
                    } description: {
                        Text("Скопируйте mp4/mov/m4v в папку StrayWave в «Файлах» или добавьте кнопкой «+» — они появятся здесь автоматически.")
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
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            AppPageHeader("Видео") { addMenu }
                            rows
                        }
                    }
                    .scrollIndicators(.hidden)
                    .refreshable { await app.rescanLibrary() }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: VideoRoute.self) { route in
                switch route {
                case .all: VideoAllPage()
                case .favorites: FavoritesPage(kind: .video)
                case .playlists: PlaylistsPage(kind: .video)
                }
            }
            .navigationDestination(for: UUID.self) { id in
                PlaylistDetailResolver(id: id)
            }
            .sheet(isPresented: $showCreatePlaylist) {
                PlaylistCreateSheet(kind: .video)
            }
        }
    }

    private var addMenu: some View {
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
        }
        .accessibilityLabel("Добавить")
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            categoryRow("Плейлисты", icon: "music.note.list") { path.append(VideoRoute.playlists) }
            divider
            categoryRow("Избранное", icon: "heart") { path.append(VideoRoute.favorites) }

            if !recent.isEmpty {
                Text("Недавно добавленные")
                    .font(.title3.weight(.bold))
                    .padding(.horizontal, 20)
                    .padding(.top, 26)
                    .padding(.bottom, 12)
                VideoGrid(items: recent)
                    .padding(.horizontal, 20)
            }
        }
        .padding(.bottom, 12)
    }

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
    }

    private var divider: some View {
        Divider()
            .padding(.leading, Spacing.mediumLarge + 34 + Spacing.medium)
    }
}
