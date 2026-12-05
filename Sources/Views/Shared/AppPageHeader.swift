import SwiftUI

/// Верхняя строка корневой вкладки. В отличие от navigation large title,
/// заголовок и action находятся на одной базовой линии — как в Music.
struct AppPageHeader<Trailing: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let trailing: () -> Trailing

    init(_ title: LocalizedStringKey, @ViewBuilder trailing: @escaping () -> Trailing) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.medium) {
            Text(title)
                .font(.largeTitle.weight(.bold))
            Spacer(minLength: Spacing.medium)
            trailing()
                .frame(minWidth: Size.minTouch, minHeight: Size.minTouch)
        }
        .padding(.horizontal, Spacing.mediumLarge)
        .padding(.top, Spacing.xSmall)
        .padding(.bottom, Spacing.small)
    }
}
