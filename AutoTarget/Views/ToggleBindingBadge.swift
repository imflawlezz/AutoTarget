import SwiftUI

struct BindingBadge: View {
    let text: String
    var isRecording = false

    var body: some View {
        Text(isRecording ? "Listening…" : text)
            .font(.system(.body, design: .monospaced))
            .foregroundStyle(isRecording ? .secondary : .primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 6))
            .overlay {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(.separator, lineWidth: 0.5)
            }
            .animation(.easeInOut(duration: 0.15), value: text)
    }
}

struct ToggleBindingBadge: View {
    let binding: RecordedHotkey?
    var isRecording = false

    var body: some View {
        BindingBadge(
            text: binding?.displayName ?? "None",
            isRecording: isRecording
        )
    }
}
