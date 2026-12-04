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
