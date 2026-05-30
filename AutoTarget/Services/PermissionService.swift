import AppKit
import ApplicationServices
import Foundation

@MainActor
@Observable
final class PermissionService {
    var isAccessibilityTrusted: Bool = AXIsProcessTrusted()

    func refresh() {
        isAccessibilityTrusted = AXIsProcessTrusted()
    }

    func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        isAccessibilityTrusted = AXIsProcessTrustedWithOptions(options)
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
