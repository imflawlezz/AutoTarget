import AppKit
import SwiftUI

enum FocusHelper {
    static func resignFocus() {
        NSApplication.shared.keyWindow?.makeFirstResponder(nil)
    }
}

struct CommittingDoubleField: View {
    @Binding var value: Double
    var format: FloatingPointFormatStyle<Double>
    var onCommit: () -> Void

    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("", text: $draft)
            .focused($isFocused)
            .frame(width: 56)
            .multilineTextAlignment(.trailing)
            .onAppear { syncDraftFromValue() }
            .onChange(of: value) { _, _ in
                if !isFocused { syncDraftFromValue() }
            }
            .onChange(of: isFocused) { _, focused in
                if !focused { commit() }
            }
            .onSubmit { commit() }
    }

    private func syncDraftFromValue() {
        draft = value.formatted(format)
    }

    private func commit() {
        let normalized = draft.replacingOccurrences(of: ",", with: ".")
        if let parsed = Double(normalized) {
            value = parsed
        }
        syncDraftFromValue()
        onCommit()
    }
}

struct CommittingIntField: View {
    @Binding var value: Int
    var onCommit: () -> Void

    @State private var draft = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        TextField("", text: $draft)
            .focused($isFocused)
            .frame(width: 56)
            .multilineTextAlignment(.trailing)
            .onAppear { syncDraftFromValue() }
            .onChange(of: value) { _, _ in
                if !isFocused { syncDraftFromValue() }
            }
            .onChange(of: isFocused) { _, focused in
                if !focused { commit() }
            }
            .onSubmit { commit() }
    }

    private func syncDraftFromValue() {
        draft = "\(value)"
    }

    private func commit() {
        if let parsed = Int(draft.filter(\.isNumber)), parsed >= 0 {
            value = parsed
        }
        syncDraftFromValue()
        onCommit()
    }
}
