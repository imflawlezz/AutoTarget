import AppKit
import CoreGraphics
import Foundation

@MainActor
@Observable
final class AutoClickerService {
    private(set) var isRunning = false
    private(set) var clicksPerformed = 0

    private var timer: Timer?
    private var options = AutoClickerOptions()
    private var shouldClick: (() -> Bool)?

    func configure(options: AutoClickerOptions, shouldClick: @escaping () -> Bool) {
        let intervalChanged = abs(self.options.intervalSeconds - options.intervalSeconds) > 0.000_1
        let clickLimitChanged = self.options.effectiveMaxClicks != options.effectiveMaxClicks
        let clickModeChanged = self.options.clickAtCurrentPosition != options.clickAtCurrentPosition
            || self.options.fixedClickPoint != options.fixedClickPoint
            || self.options.clickAction != options.clickAction

        self.options = options
        self.shouldClick = shouldClick

        if isRunning && (intervalChanged || clickLimitChanged || clickModeChanged) {
            restartTimer()
        }
    }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        clicksPerformed = 0
        restartTimer()
        performActionIfNeeded()
    }

    func stop() {
        isRunning = false
        timer?.invalidate()
        timer = nil
    }

    func toggle() {
        if isRunning {
            stop()
        } else {
            start()
        }
    }

    private func restartTimer() {
        timer?.invalidate()
        timer = nil

        let interval = max(options.intervalSeconds, 0.01)
        let newTimer = Timer(timeInterval: interval, repeats: true) { _ in
            Task { @MainActor [weak self] in
                self?.performActionIfNeeded()
            }
        }
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    private func performActionIfNeeded() {
        guard isRunning else { return }
        guard shouldClick?() ?? true else { return }

        let limit = options.effectiveMaxClicks
        if limit > 0, clicksPerformed >= limit {
            stop()
            return
        }

        if options.clickAction.kind == .mouse {
            let eventPoint: CGPoint
            if options.clickAtCurrentPosition {
                eventPoint = CGEvent(source: nil)?.location ?? .zero
            } else {
                eventPoint = options.fixedClickPoint
            }
            InputEventFactory.post(action: options.clickAction, at: eventPoint)
        } else {
            InputEventFactory.post(action: options.clickAction, at: .zero)
        }

        clicksPerformed += 1

        if limit > 0, clicksPerformed >= limit {
            stop()
        }
    }
}
