import CoreGraphics

/// Дизайн-токены приложения: единая 4pt-сетка отступов и радиусы.
///
/// Согласно HIG-разделу design-polish: не изобретаем значения между
/// шагами сетки — только 4/8/12/16/20/24/32/40/48.
enum Spacing {
    static let xxSmall: CGFloat = 4
    static let xSmall: CGFloat = 8
    static let small: CGFloat = 12
    static let medium: CGFloat = 16
    static let mediumLarge: CGFloat = 20
    static let large: CGFloat = 24
    static let xLarge: CGFloat = 32
    static let xxLarge: CGFloat = 40
}

enum Radius {
    static let artworkLarge: CGFloat = 16
    static let artworkRow: CGFloat = 8
    static let capsule: CGFloat = 999
}

enum Size {
    /// Минимальная зона касания по HIG.
    static let minTouch: CGFloat = 44
    /// Крупная обложка раскрытого плеера.
    static let playerArtworkMax: CGFloat = 340
    /// Обложка строки списка.
    static let rowArtwork: CGFloat = 48
    /// Обложка мини-плеера.
    static let miniArtwork: CGFloat = 34
}

enum RussianPlural {
    static func tracks(_ count: Int) -> String {
        let mod100 = count % 100
        let mod10 = count % 10
        let word: String
        if mod100 >= 11 && mod100 <= 14 {
            word = "треков"
        } else if mod10 == 1 {
            word = "трек"
        } else if mod10 >= 2 && mod10 <= 4 {
            word = "трека"
        } else {
            word = "треков"
        }
        return "\(count) \(word)"
    }

    static func count(_ count: Int, kind: MediaKind) -> String {
        kind == .video ? "\(count) видео" : tracks(count)
    }
}
