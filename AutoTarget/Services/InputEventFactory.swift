import AppKit
import CoreGraphics

enum InputEventFactory {
    static func post(action: RecordedHotkey, at point: CGPoint) {
        switch action.kind {
        case .keyboard:
            postKeyboard(keyCode: action.keyCode, modifiers: action.modifiers)
        case .mouse:
            postMouseClick(at: point, buttonNumber: action.mouseButtonNumber)
        }
    }

    private static func postKeyboard(keyCode: UInt16, modifiers: UInt) {
        let flags = CGEventFlags(rawValue: UInt64(modifiers))
        guard
            let down = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: true),
            let up = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(keyCode), keyDown: false)
        else {
            return
        }

        down.flags = flags
        up.flags = flags
        down.post(tap: .cghidEventTap)
        usleep(10_000)
        up.post(tap: .cghidEventTap)
    }

    private static func postMouseClick(at point: CGPoint, buttonNumber: Int) {
        CGEvent(
            mouseEventSource: nil,
            mouseType: .mouseMoved,
            mouseCursorPosition: point,
            mouseButton: .left
        )?.post(tap: .cghidEventTap)

        guard
            let down = makeMouseEvent(type: downType(for: buttonNumber), at: point, buttonNumber: buttonNumber),
            let up = makeMouseEvent(type: upType(for: buttonNumber), at: point, buttonNumber: buttonNumber)
        else {
            return
        }

        down.post(tap: .cghidEventTap)
        usleep(10_000)
        up.post(tap: .cghidEventTap)
    }

    private static func downType(for buttonNumber: Int) -> CGEventType {
        switch buttonNumber {
        case 0: .leftMouseDown
        case 1: .rightMouseDown
        default: .otherMouseDown
        }
    }

    private static func upType(for buttonNumber: Int) -> CGEventType {
        switch buttonNumber {
        case 0: .leftMouseUp
        case 1: .rightMouseUp
        default: .otherMouseUp
        }
    }

    private static func cgMouseButton(for buttonNumber: Int) -> CGMouseButton {
        switch buttonNumber {
        case 0: .left
        case 1: .right
        default: .center
        }
    }

    private static func makeMouseEvent(type: CGEventType, at point: CGPoint, buttonNumber: Int) -> CGEvent? {
        let event = CGEvent(
            mouseEventSource: nil,
            mouseType: type,
            mouseCursorPosition: point,
            mouseButton: cgMouseButton(for: buttonNumber)
        )
        if buttonNumber >= 2 {
            event?.setIntegerValueField(.mouseEventButtonNumber, value: Int64(buttonNumber))
        }
        return event
    }
}

enum InputActionParser {
    static func from(event: NSEvent) -> RecordedHotkey? {
        switch event.type {
        case .keyDown:
            return .keyboard(
                keyCode: event.keyCode,
                modifiers: event.modifierFlags.intersection(.deviceIndependentFlagsMask).rawValue
            )
        case .leftMouseDown:
            return .mouse(buttonNumber: 0)
        case .rightMouseDown:
            return .mouse(buttonNumber: 1)
        case .otherMouseDown:
            return .mouse(buttonNumber: Int(event.buttonNumber))
        default:
            return nil
        }
    }
}
