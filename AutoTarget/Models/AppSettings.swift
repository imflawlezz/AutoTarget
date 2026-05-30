import AppKit
import CoreGraphics
import Foundation

enum TargetMode: String, CaseIterable, Identifiable, Codable {
    case application
    case window
    case desktop

    var id: String { rawValue }

    var label: String {
        switch self {
        case .application: "App"
        case .window: "Window"
        case .desktop: "Desktop"
        }
    }

    var icon: String {
        switch self {
        case .application: "app.fill"
        case .window: "macwindow"
        case .desktop: "desktopcomputer"
        }
    }
}

struct AutoClickerOptions: Equatable, Codable {
    var intervalSeconds: Double = 0.1
    var clickAction: RecordedHotkey = .defaultMouseClick
    var clickAtCurrentPosition: Bool = true
    var fixedClickPoint: CGPoint = .zero
    var fixedClickPointDisplay: CGPoint = .zero
    var hasFixedClickPoint: Bool = false
    var requireTargetFocused: Bool = true
    var isClickLimitEnabled: Bool = false
    var maxClicks: Int = 100

    var effectiveMaxClicks: Int {
        isClickLimitEnabled ? max(maxClicks, 1) : 0
    }

    var clickActionDisplayName: String {
        clickAction.displayName
    }

    var clickActionUsesMouse: Bool {
        clickAction.kind == .mouse
    }

    enum CodingKeys: String, CodingKey {
        case intervalSeconds
        case clickAction
        case clickButtonNumber
        case mouseButton
        case clickAtCurrentPosition
        case fixedClickPoint
        case fixedClickPointDisplay
        case hasFixedClickPoint
        case requireTargetFocused
        case isClickLimitEnabled
        case maxClicks
    }

    init(
        intervalSeconds: Double = 0.1,
        clickAction: RecordedHotkey = .defaultMouseClick,
        clickAtCurrentPosition: Bool = true,
        fixedClickPoint: CGPoint = .zero,
        fixedClickPointDisplay: CGPoint = .zero,
        hasFixedClickPoint: Bool = false,
        requireTargetFocused: Bool = true,
        isClickLimitEnabled: Bool = false,
        maxClicks: Int = 100
    ) {
        self.intervalSeconds = intervalSeconds
        self.clickAction = clickAction
        self.clickAtCurrentPosition = clickAtCurrentPosition
        self.fixedClickPoint = fixedClickPoint
        self.fixedClickPointDisplay = fixedClickPointDisplay
        self.hasFixedClickPoint = hasFixedClickPoint
        self.requireTargetFocused = requireTargetFocused
        self.isClickLimitEnabled = isClickLimitEnabled
        self.maxClicks = maxClicks
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        intervalSeconds = try container.decodeIfPresent(Double.self, forKey: .intervalSeconds) ?? 0.1
        if let action = try container.decodeIfPresent(RecordedHotkey.self, forKey: .clickAction) {
            clickAction = action
        } else if let number = try container.decodeIfPresent(Int.self, forKey: .clickButtonNumber) {
            clickAction = .mouse(buttonNumber: number)
        } else if let legacy = try container.decodeIfPresent(LegacyMouseButton.self, forKey: .mouseButton) {
            clickAction = .mouse(buttonNumber: legacy == .left ? 0 : 1)
        } else {
            clickAction = .defaultMouseClick
        }
        clickAtCurrentPosition = try container.decodeIfPresent(Bool.self, forKey: .clickAtCurrentPosition) ?? true
        fixedClickPoint = try container.decodeIfPresent(CGPoint.self, forKey: .fixedClickPoint) ?? .zero
        fixedClickPointDisplay = try container.decodeIfPresent(CGPoint.self, forKey: .fixedClickPointDisplay) ?? .zero
        hasFixedClickPoint = try container.decodeIfPresent(Bool.self, forKey: .hasFixedClickPoint) ?? false
        requireTargetFocused = try container.decodeIfPresent(Bool.self, forKey: .requireTargetFocused) ?? true
        isClickLimitEnabled = try container.decodeIfPresent(Bool.self, forKey: .isClickLimitEnabled) ?? false
        maxClicks = try container.decodeIfPresent(Int.self, forKey: .maxClicks) ?? 100
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(intervalSeconds, forKey: .intervalSeconds)
        try container.encode(clickAction, forKey: .clickAction)
        try container.encode(clickAtCurrentPosition, forKey: .clickAtCurrentPosition)
        try container.encode(fixedClickPoint, forKey: .fixedClickPoint)
        try container.encode(fixedClickPointDisplay, forKey: .fixedClickPointDisplay)
        try container.encode(hasFixedClickPoint, forKey: .hasFixedClickPoint)
        try container.encode(requireTargetFocused, forKey: .requireTargetFocused)
        try container.encode(isClickLimitEnabled, forKey: .isClickLimitEnabled)
        try container.encode(maxClicks, forKey: .maxClicks)
    }

    private enum LegacyMouseButton: String, Codable {
        case left
        case right
    }
}

struct RecordedHotkey: Equatable, Codable {
    enum Kind: String, Codable {
        case keyboard
        case mouse
    }

    var kind: Kind
    var keyCode: UInt16
    var modifiers: UInt
    var mouseButtonNumber: Int

    var displayName: String {
        switch kind {
        case .keyboard:
            HotkeyFormatter.displayName(keyCode: keyCode, modifiers: modifiers)
        case .mouse:
            switch mouseButtonNumber {
            case 0: "Left Click"
            case 1: "Right Click"
            default: HotkeyFormatter.mouseButtonName(buttonNumber: mouseButtonNumber)
            }
        }
    }

    static var defaultMouseClick: RecordedHotkey {
        .mouse(buttonNumber: 0)
    }

    static func keyboard(keyCode: UInt16, modifiers: UInt) -> RecordedHotkey {
        RecordedHotkey(kind: .keyboard, keyCode: keyCode, modifiers: modifiers, mouseButtonNumber: 0)
    }

    static func mouse(buttonNumber: Int) -> RecordedHotkey {
        RecordedHotkey(kind: .mouse, keyCode: 0, modifiers: 0, mouseButtonNumber: buttonNumber)
    }

    func matches(_ event: NSEvent) -> Bool {
        switch kind {
        case .keyboard:
            event.type == .keyDown
                && event.keyCode == keyCode
                && event.modifierFlags.intersection(.deviceIndependentFlagsMask).rawValue == modifiers
        case .mouse:
            event.type == .otherMouseDown && Int(event.buttonNumber) == mouseButtonNumber
        }
    }

    func matches(_ event: CGEvent) -> Bool {
        switch kind {
        case .keyboard:
            guard event.type == .keyDown else { return false }
            guard event.getIntegerValueField(.keyboardEventKeycode) == Int64(keyCode) else { return false }
            let flags = event.flags.rawValue & UInt64(NSEvent.ModifierFlags.deviceIndependentFlagsMask.rawValue)
            return UInt(flags) == modifiers
        case .mouse:
            guard event.type == .otherMouseDown else { return false }
            return Int(event.getIntegerValueField(.mouseEventButtonNumber)) == mouseButtonNumber
        }
    }
}

struct WindowTarget: Identifiable, Equatable, Hashable {
    let windowID: CGWindowID
    let ownerPID: pid_t
    let ownerName: String
    let title: String

    var id: String { "\(windowID)-\(ownerPID)" }

    var displayName: String {
        if title.isEmpty {
            ownerName
        } else {
            "\(title) — \(ownerName)"
        }
    }
}

struct ApplicationTarget: Identifiable, Equatable, Hashable {
    let pid: pid_t
    let name: String
    let bundleIdentifier: String?

    var id: pid_t { pid }
}

enum HotkeyFormatter {
    static func displayName(keyCode: UInt16, modifiers: UInt) -> String {
        var parts: [String] = []
        let flags = NSEvent.ModifierFlags(rawValue: modifiers)

        if flags.contains(.control) { parts.append("⌃") }
        if flags.contains(.option) { parts.append("⌥") }
        if flags.contains(.shift) { parts.append("⇧") }
        if flags.contains(.command) { parts.append("⌘") }

        parts.append(keyName(for: keyCode))
        return parts.joined()
    }

    static func mouseButtonName(buttonNumber: Int) -> String {
        switch buttonNumber {
        case 2: "Middle Click"
        case 3: "Mouse Button 4"
        case 4: "Mouse Button 5"
        default: "Mouse Button \(buttonNumber + 1)"
        }
    }

    private static func keyName(for keyCode: UInt16) -> String {
        switch Int(keyCode) {
        case 0x00: return "A"
        case 0x01: return "S"
        case 0x02: return "D"
        case 0x03: return "F"
        case 0x04: return "H"
        case 0x05: return "G"
        case 0x06: return "Z"
        case 0x07: return "X"
        case 0x08: return "C"
        case 0x09: return "V"
        case 0x0B: return "B"
        case 0x0C: return "Q"
        case 0x0D: return "W"
        case 0x0E: return "E"
        case 0x0F: return "R"
        case 0x10: return "Y"
        case 0x11: return "T"
        case 0x12: return "1"
        case 0x13: return "2"
        case 0x14: return "3"
        case 0x15: return "4"
        case 0x16: return "6"
        case 0x17: return "5"
        case 0x18: return "="
        case 0x19: return "9"
        case 0x1A: return "7"
        case 0x1B: return "-"
        case 0x1C: return "8"
        case 0x1D: return "0"
        case 0x1E: return "]"
        case 0x1F: return "O"
        case 0x20: return "U"
        case 0x21: return "["
        case 0x22: return "I"
        case 0x23: return "P"
        case 0x24: return "Return"
        case 0x25: return "L"
        case 0x26: return "J"
        case 0x27: return "'"
        case 0x28: return "K"
        case 0x29: return ";"
        case 0x2A: return "\\"
        case 0x2B: return ","
        case 0x2C: return "/"
        case 0x2D: return "N"
        case 0x2E: return "M"
        case 0x2F: return "."
        case 0x30: return "Tab"
        case 0x31: return "Space"
        case 0x32: return "`"
        case 0x33: return "Delete"
        case 0x35: return "Escape"
        case 0x37: return "⌘"
        case 0x38: return "⇧"
        case 0x39: return "Caps Lock"
        case 0x3A: return "⌥"
        case 0x3B: return "⌃"
        case 0x3C: return "Fn"
        case 0x3D: return "F17"
        case 0x3E: return "Volume Up"
        case 0x3F: return "Volume Down"
        case 0x40: return "Mute"
        case 0x41: return "F18"
        case 0x43: return "F19"
        case 0x45: return "F20"
        case 0x48: return "F5"
        case 0x49: return "F6"
        case 0x4A: return "F7"
        case 0x4B: return "F3"
        case 0x4C: return "F8"
        case 0x4D: return "F9"
        case 0x4E: return "F11"
        case 0x4F: return "F10"
        case 0x50: return "F12"
        case 0x51: return "F13"
        case 0x52: return "F14"
        case 0x53: return "F15"
        case 0x54: return "F16"
        case 0x55: return "F1"
        case 0x56: return "F2"
        case 0x57: return "F4"
        case 0x58: return "F13"
        case 0x59: return "F14"
        case 0x5A: return "F15"
        case 0x5B: return "F16"
        case 0x5C: return "F17"
        case 0x5D: return "F18"
        case 0x5E: return "F19"
        case 0x5F: return "F20"
        case 0x60: return "F5"
        case 0x61: return "F6"
        case 0x62: return "F7"
        case 0x63: return "F3"
        case 0x64: return "F8"
        case 0x65: return "F9"
        case 0x67: return "F11"
        case 0x69: return "F10"
        case 0x6A: return "F12"
        case 0x6B: return "F1"
        case 0x6C: return "F2"
        case 0x6D: return "F4"
        case 0x6E: return "Help"
        case 0x6F: return "Home"
        case 0x71: return "Clear"
        case 0x72: return "←"
        case 0x73: return "Home"
        case 0x74: return "Page Up"
        case 0x75: return "Delete"
        case 0x76: return "F4"
        case 0x77: return "End"
        case 0x78: return "F2"
        case 0x79: return "Page Down"
        case 0x7A: return "F1"
        case 0x7B: return "←"
        case 0x7C: return "→"
        case 0x7D: return "↓"
        case 0x7E: return "↑"
        default:
            return "Key \(keyCode)"
        }
    }
}
