import AppKit
import Foundation

@MainActor
@Observable
final class ClickPointPickerService {
    private(set) var isPicking = false

    private var monitor: Any?

    func begin(onPicked: @escaping (_ cgPoint: CGPoint, _ displayPoint: CGPoint) -> Void) {
        cancel()
        isPicking = true

        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.isPicking else { return }
                let captured = MouseCoordinateConverter.captureGlobalClickPoint()
                self.cancel()
                onPicked(captured.cg, captured.display)
            }
        }
    }

    func cancel() {
        isPicking = false
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}
