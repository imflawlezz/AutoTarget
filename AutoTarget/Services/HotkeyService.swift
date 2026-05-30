import AppKit
import CoreGraphics
import Foundation

@MainActor
@Observable
final class HotkeyService {
    var recordedHotkey: RecordedHotkey?
    var isRecording = false
    var recordingNotice: String?

    private var localMonitor: Any?
    private var globalRecordingMonitor: Any?
    private var onHotkeyPressed: (() -> Void)?

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var monitoredHotkey: RecordedHotkey?

    private static let recordingMask: NSEvent.EventTypeMask = [.keyDown, .otherMouseDown, .leftMouseDown, .rightMouseDown]
    private static let localMonitoringMask: NSEvent.EventTypeMask = [.keyDown, .otherMouseDown]

    private static let eventTapMask: CGEventMask = {
        CGEventMask(
            (1 << CGEventType.keyDown.rawValue)
                | (1 << CGEventType.otherMouseDown.rawValue)
        )
    }()

    func startRecording(onCaptured: @escaping (RecordedHotkey) -> Void) {
        stopRecording()
        isRecording = true
        recordingNotice = nil

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: Self.recordingMask) { [weak self] event in
            guard let self else { return event }
            return self.handleRecordingEvent(event, onCaptured: onCaptured)
        }

        globalRecordingMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.otherMouseDown]) { event in
            Task { @MainActor [weak self] in
                guard let self, self.isRecording else { return }
                _ = self.handleRecordingEvent(event, onCaptured: onCaptured)
            }
        }
    }

    private func handleRecordingEvent(_ event: NSEvent, onCaptured: (RecordedHotkey) -> Void) -> NSEvent? {
        if let hotkey = parseRecordingEvent(event) {
            recordedHotkey = hotkey
            stopRecording()
            onCaptured(hotkey)
            return nil
        }

        if event.type == .leftMouseDown || event.type == .rightMouseDown {
            recordingNotice = "Left and right mouse buttons can't be used as toggles."
        }

        return event
    }

    func stopRecording() {
        isRecording = false
        recordingNotice = nil
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        if let globalRecordingMonitor {
            NSEvent.removeMonitor(globalRecordingMonitor)
            self.globalRecordingMonitor = nil
        }
    }

    func startMonitoring(hotkey: RecordedHotkey, handler: @escaping () -> Void) {
        stopMonitoring()
        onHotkeyPressed = handler
        monitoredHotkey = hotkey

        startEventTap()

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: Self.localMonitoringMask) { [weak self] event in
            guard let self, let hotkey = self.monitoredHotkey, hotkey.matches(event) else { return event }
            self.onHotkeyPressed?()
            return event
        }
    }

    func stopMonitoring() {
        onHotkeyPressed = nil
        monitoredHotkey = nil

        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }

        stopEventTap()
    }

    func shutdown() {
        stopRecording()
        stopMonitoring()
    }

    private func startEventTap() {
        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: Self.eventTapMask,
            callback: HotkeyService.eventTapCallback,
            userInfo: userInfo
        ) else {
            return
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        if let runLoopSource {
            CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func stopEventTap() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
    }

    fileprivate func handleEventTap(_ event: CGEvent) {
        guard let hotkey = monitoredHotkey, hotkey.matches(event) else { return }
        onHotkeyPressed?()
    }

    fileprivate func reenableEventTap() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: true)
        }
    }

    private static let eventTapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else {
            return Unmanaged.passUnretained(event)
        }

        let service = Unmanaged<HotkeyService>.fromOpaque(userInfo).takeUnretainedValue()

        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            Task { @MainActor in
                service.reenableEventTap()
            }
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown || type == .otherMouseDown else {
            return Unmanaged.passUnretained(event)
        }

        Task { @MainActor in
            service.handleEventTap(event)
        }

        return Unmanaged.passUnretained(event)
    }

    private func parseRecordingEvent(_ event: NSEvent) -> RecordedHotkey? {
        switch event.type {
        case .keyDown:
            return .keyboard(
                keyCode: event.keyCode,
                modifiers: event.modifierFlags.intersection(.deviceIndependentFlagsMask).rawValue
            )
        case .otherMouseDown:
            let buttonNumber = Int(event.buttonNumber)
            guard buttonNumber >= 2 else { return nil }
            return .mouse(buttonNumber: buttonNumber)
        default:
            return nil
        }
    }
}
