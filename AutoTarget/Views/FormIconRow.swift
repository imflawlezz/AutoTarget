import SwiftUI

struct FormIconRow<Trailing: View>: View {
    let title: String
    let icon: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        LabeledContent {
            trailing()
                .fixedSize(horizontal: true, vertical: false)
                .lineLimit(1)
        } label: {
            Label(title, systemImage: icon)
        }
    }
}
