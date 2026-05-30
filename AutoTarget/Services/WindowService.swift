import AppKit
import CoreGraphics
import Foundation

@MainActor
@Observable
final class WindowService {
    private(set) var applications: [ApplicationTarget] = []
    private(set) var windows: [WindowTarget] = []

    private var refreshTimer: Timer?
    private var workspaceObservers: [NSObjectProtocol] = []
    var onRefresh: (() -> Void)?

    func startAutoRefresh() {
        refresh()

        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }

        let center = NSWorkspace.shared.notificationCenter
        let names: [Notification.Name] = [
            NSWorkspace.didLaunchApplicationNotification,
            NSWorkspace.didTerminateApplicationNotification,
            NSWorkspace.didActivateApplicationNotification,
        ]

        workspaceObservers = names.map { name in
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                Task { @MainActor [weak self] in
                    self?.refresh()
                }
            }
        }
    }

    func stopAutoRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = nil
        for observer in workspaceObservers {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        workspaceObservers.removeAll()
    }

    func refresh() {
        applications = Self.runningApplications()
        windows = Self.onScreenWindows()
        onRefresh?()
    }

    func isTargetFocused(mode: TargetMode, application: ApplicationTarget?, window: WindowTarget?) -> Bool {
        switch mode {
        case .desktop:
            return true
        case .application:
            guard let frontApp = NSWorkspace.shared.frontmostApplication,
                  let application else { return false }
            if frontApp.processIdentifier == application.pid { return true }
            if let bundleID = application.bundleIdentifier,
               frontApp.bundleIdentifier == bundleID { return true }
            return false
        case .window:
            guard let frontApp = NSWorkspace.shared.frontmostApplication,
                  let window else { return false }
            guard frontApp.processIdentifier == window.ownerPID else { return false }
            return Self.frontmostWindowID(for: window.ownerPID) == window.windowID
        }
    }

    private static func runningApplications() -> [ApplicationTarget] {
        NSWorkspace.shared.runningApplications
            .filter { app in
                app.activationPolicy == .regular && !app.isHidden
            }
            .map { app in
                ApplicationTarget(
                    pid: app.processIdentifier,
                    name: app.localizedName ?? "Unknown",
                    bundleIdentifier: app.bundleIdentifier
                )
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func onScreenWindows() -> [WindowTarget] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let rawList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        return rawList.compactMap { info -> WindowTarget? in
            guard
                let windowID = info[kCGWindowNumber as String] as? CGWindowID,
                let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                let ownerName = info[kCGWindowOwnerName as String] as? String,
                let layer = info[kCGWindowLayer as String] as? Int,
                layer == 0
            else {
                return nil
            }

            let title = info[kCGWindowName as String] as? String ?? ""
            if title.isEmpty && ownerName == "Window Server" { return nil }

            return WindowTarget(
                windowID: windowID,
                ownerPID: ownerPID,
                ownerName: ownerName,
                title: title
            )
        }
        .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    private static func frontmostWindowID(for pid: pid_t) -> CGWindowID? {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let rawList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }

        for info in rawList {
            guard
                let windowID = info[kCGWindowNumber as String] as? CGWindowID,
                let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                ownerPID == pid,
                let layer = info[kCGWindowLayer as String] as? Int,
                layer == 0
            else {
                continue
            }
            return windowID
        }

        return nil
    }
}
