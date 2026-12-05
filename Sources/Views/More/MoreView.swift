import SwiftUI
import SwiftData

/// Вкладка «Настройки» (бывшая «Ещё»): всё приложение в одной странице —
/// профиль со статистикой, воспроизведение, хранилище, журнал, о программе.
struct SettingsRootView: View {
    @Environment(MediaPlayerEngine.self) private var engine

    @Query private var items: [MediaItem]
    @Query private var playlists: [Playlist]

    @State private var skipInterval = AppConfig.skipInterval
    @State private var cacheCleared = false

    private var librarySize: Int64 { items.reduce(Int64(0)) { $0 + $1.fileSize } }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                AppPageHeader("Настройки") { EmptyView() }

                List {
                Section("Профиль") {
                    NavigationLink {
                        ProfileView()
                    } label: {
                        Label("Статистика и прослушивание", systemImage: "person.crop.circle")
                    }
                }

                Section("Воспроизведение") {
                    Picker("Шаг перемотки", selection: $skipInterval) {
                        Text("15 секунд").tag(15)
                        Text("30 секунд").tag(30)
                        Text("60 секунд").tag(60)
                    }
                    .onChange(of: skipInterval) { _, newValue in
                        AppConfig.skipInterval = newValue
                        engine.refreshRemoteSkipIntervals()
                    }
                    Text("Применяется к кнопкам перемотки на локскрине и в наушниках сразу.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Библиотека") {
                    LabeledContent("Файлов", value: "\(items.count)")
                    LabeledContent("Плейлистов", value: "\(playlists.count)")
                    LabeledContent("Размер медиатеки", value: Self.byteString(librarySize))
                    Button {
                        Task {
                            await ArtworkCacheService.shared.clearCache()
                            cacheCleared = true
                        }
                    } label: {
                        Label("Очистить кэш обложек", systemImage: "paintbrush")
                    }
                    if cacheCleared {
                        Text("Кэш очищен. Обложки вырежутся заново при следующем сканировании.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Приложение") {
                    NavigationLink {
                        AboutPage()
                    } label: {
                        Label("О программе", systemImage: "info.circle")
                    }
                }
                }
                .listStyle(.insetGrouped)
                .scrollIndicators(.hidden)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    static func byteString(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

// MARK: - Профиль: статистика приложения и пользователя

struct ProfileView: View {
    @Query private var items: [MediaItem]
    @Query private var playlists: [Playlist]

    private var totalPlays: Int { items.reduce(0) { $0 + $1.playCount } }
    private var listenedSeconds: TimeInterval {
        items.reduce(TimeInterval(0)) { $0 + $1.duration * Double($1.playCount) }
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(colors: [.blue, .teal], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 60, height: 60)
                        Image(systemName: "music.note")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(.white)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("StrayWave")
                            .font(.headline)
                        Text("Версия \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section("Медиатека") {
                LabeledContent("Файлов", value: "\(items.count)")
                LabeledContent("Плейлистов", value: "\(playlists.count)")
                LabeledContent("Избранное", value: "\(items.filter(\.isFavorite).count)")
                LabeledContent("Размер", value: SettingsRootView.byteString(items.reduce(Int64(0)) { $0 + $1.fileSize }))
            }

            Section("Прослушивание") {
                LabeledContent("Отслушано времени", value: TimeFormatting.string(listenedSeconds))
            }
        }
        .listStyle(.insetGrouped)
        .scrollIndicators(.hidden)
        .navigationTitle("Профиль")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - О программе

struct AboutPage: View {
    @State private var showDebugLog = false

    private var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"
    }
    private var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
    }

    var body: some View {
        List {
            Section("StrayWave") {
                LabeledContent("Версия", value: version)
                    .contentShape(Rectangle())
                    .onLongPressGesture { showDebugLog = true }
                LabeledContent("Сборка", value: build)
            }

            Section("Импорт файлов") {
                Text("Добавляйте музыку и видео через «Поделиться» из любого приложения, кнопку «+» на вкладках или папку StrayWave в приложении «Файлы».")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section("Связь") {
                Link(destination: URL(string: "https://github.com/l1ratch/StrayWave")!) {
                    Label("GitHub проекта", systemImage: "chevron.left.forwardslash.chevron.right")
                }
                Link(destination: URL(string: "https://github.com/l1ratch/StrayWave/issues")!) {
                    Label("Сообщить о проблеме", systemImage: "ladybug")
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollIndicators(.hidden)
        .navigationTitle("О программе")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $showDebugLog) {
            DebugLogView()
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 2) {
                Text("© 2025 l1ratch")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("Все права защищены.")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 12)
        }
    }
}
