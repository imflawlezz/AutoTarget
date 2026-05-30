import AppKit
import Foundation

@MainActor
@Observable
final class ClickButtonRecorderService {
    var recordedAction: RecordedHotkey = .defaultMouseClick
    var isRecording = false

    private var localMonitor: Any?
    private var globalMonitor: Any?
    private var globalKeyboardMonitor: Any?

    private static let mouseMask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
    private static let keyboardMask: NSEvent.EventTypeMask = [.keyDown]
    private static let localMask: NSEvent.EventTypeMask = [.keyDown, .leftMouseDown, .rightMouseDown, .otherMouseDown]

    var displayName: String {
        recordedAction.displayName
    }

    func startRecording(onCaptured: @escaping (RecordedHotkey) -> Void) {
        stopRecording()
        isRecording = true

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: Self.localMask) { [weak self] event in
            guard let self else { return event }
            return self.handleRecordingEvent(event, onCaptured: onCaptured)
        }

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: Self.mouseMask) { event in
            Task { @MainActor [weak self] in
                guard let self, self.isRecording else { return }
                _ = self.handleRecordingEvent(event, onCaptured: onCaptured)
            }
        }

        globalKeyboardMonitor = NSEvent.addGlobalMonitorForEvents(matching: Self.keyboardMask) { event in
            Task { @MainActor [weak self] in
                guard let self, self.isRecording else { return }
                _ = self.handleRecordingEvent(event, onCaptured: onCaptured)
            }
        }
    }

    func stopRecording() {
        isRecording = false
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let globalKeyboardMonitor {
            NSEvent.removeMonitor(globalKeyboardMonitor)
            self.globalKeyboardMonitor = nil
        }
    }

    private func handleRecordingEvent(_ event: NSEvent, onCaptured: (RecordedHotkey) -> Void) -> NSEvent? {
        guard let action = InputActionParser.from(event: event) else { return event }
        recordedAction = action
        stopRecording()
        onCaptured(action)
        return nil
    }
}
