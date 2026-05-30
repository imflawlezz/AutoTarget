import AppKit
import CoreGraphics

enum MouseCoordinateConverter {
    static func captureGlobalClickPoint() -> (cg: CGPoint, display: CGPoint) {
        let cg = CGEvent(source: nil)?.location ?? .zero
        let display = NSEvent.mouseLocation
        return (cg, display)
    }
}
