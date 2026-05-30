import AppKit
import Foundation
import SwiftUI

@MainActor
@Observable
final class AutoTargetViewModel {
    let permissions = PermissionService()
    let windows = WindowService()
    let hotkeys = HotkeyService()
    let clicker = AutoClickerService()
    let pointPicker = ClickPointPickerService()
    let clickButtonRecorder = ClickButtonRecorderService()

    var targetMode: TargetMode = .application
    var selectedApplication: ApplicationTarget?
    var selectedWindow: WindowTarget?
    var options = AutoClickerOptions()

    var canArm: Bool {
        guard permissions.isAccessibilityTrusted, toggleHotkey != nil else { return false }
        guard targetMode == .desktop || hasTargetSelected else { return false }
        if options.clickAction.kind == .mouse,
           !options.clickAtCurrentPosition,
           !options.hasFixedClickPoint { return false }
        return true
    }

    var hasTargetSelected: Bool {
        switch targetMode {
        case .application: selectedApplication != nil
        case .window: selectedWindow != nil
        case .desktop: true
        }
    }

    var toggleHotkey: RecordedHotkey? {
        hotkeys.recordedHotkey
    }

    var fixedPointDisplay: String {
        guard options.hasFixedClickPoint else { return "Not set" }
        let p = options.fixedClickPointDisplay
        return "(\(Int(p.x)), \(Int(p.y)))"
    }

    var toolbarHelp: String {
        if !permissions.isAccessibilityTrusted { return "Grant Accessibility access first" }
        if toggleHotkey == nil { return "Record a toggle binding first" }
        if targetMode != .desktop && !hasTargetSelected { return "Choose a target first" }
        if options.clickAction.kind == .mouse,
           !options.clickAtCurrentPosition,
           !options.hasFixedClickPoint { return "Pick a click location first" }
        return "Start or stop auto-clicking"
    }

    func onAppear() {
        permissions.refresh()
        windows.onRefresh = { [weak self] in
            self?.validateSelections()
        }
        windows.startAutoRefresh()
        loadSettings()
        applyOptions()
        restartHotkeyMonitoring()
    }

    func onDisappear() {
        saveSettings()
        windows.stopAutoRefresh()
        windows.onRefresh = nil
        pointPicker.cancel()
        clickButtonRecorder.stopRecording()
    }

    func requestAccessibility() {
        permissions.requestAccessibility()
        saveSettings()
    }

    func openAccessibilitySettings() {
        permissions.openAccessibilitySettings()
    }

    func startRecordingHotkey() {
        hotkeys.startRecording { [weak self] hotkey in
            self?.hotkeys.recordedHotkey = hotkey
            self?.saveSettings()
            self?.restartHotkeyMonitoring()
        }
    }

    func clearHotkey() {
        hotkeys.recordedHotkey = nil
        stopHotkeyMonitoring()
        saveSettings()
    }

    func startRecordingClickAction() {
        clickButtonRecorder.startRecording { [weak self] action in
            guard let self else { return }
            self.options.clickAction = action
            self.applyOptions()
        }
    }

    func resetClickAction() {
        options.clickAction = .defaultMouseClick
        clickButtonRecorder.recordedAction = .defaultMouseClick
        applyOptions()
    }

    func applyOptions() {
        options.intervalSeconds = min(max(options.intervalSeconds, 0.01), 60)
        if options.isClickLimitEnabled {
            options.maxClicks = max(options.maxClicks, 1)
        }
        if targetMode == .desktop {
            options.requireTargetFocused = false
        }
        syncClickerConfiguration()
        saveSettings()
    }

    func targetSelectionChanged() {
        applyOptions()
        restartHotkeyMonitoring()
    }

    func beginPickingClickPoint() {
        pointPicker.begin { [weak self] cgPoint, displayPoint in
            guard let self else { return }
            self.options.fixedClickPoint = cgPoint
            self.options.fixedClickPointDisplay = displayPoint
            self.options.hasFixedClickPoint = true
            self.options.clickAtCurrentPosition = false
            self.applyOptions()
        }
    }

    func cancelPickingClickPoint() {
        pointPicker.cancel()
    }

    func clearFixedClickPoint() {
        options.hasFixedClickPoint = false
        options.clickAtCurrentPosition = true
        applyOptions()
    }

    func validateSelections() {
        var selectionChanged = false

        if let app = selectedApplication,
           !windows.applications.contains(where: { $0.pid == app.pid }) {
            if let match = windows.applications.first(where: {
                $0.bundleIdentifier == app.bundleIdentifier && $0.name == app.name
            }) {
                selectedApplication = match
            } else {
                selectedApplication = nil
                selectionChanged = true
            }
        }

        if let window = selectedWindow,
           !windows.windows.contains(where: { $0.id == window.id }) {
            if let match = windows.windows.first(where: {
                $0.ownerName == window.ownerName && $0.title == window.title
            }) {
                selectedWindow = match
            } else {
                selectedWindow = nil
                selectionChanged = true
            }
        }

        if selectionChanged {
            saveSettings()
            restartHotkeyMonitoring()
        }
    }

    private func syncClickerConfiguration() {
        clicker.configure(options: options) { [weak self] in
            guard let self else { return false }
            if self.targetMode == .desktop || !self.options.requireTargetFocused {
                return true
            }
            return self.windows.isTargetFocused(
                mode: self.targetMode,
                application: self.selectedApplication,
                window: self.selectedWindow
            )
        }
    }

    func restartHotkeyMonitoring() {
        stopHotkeyMonitoring()
        guard toggleHotkey != nil, permissions.isAccessibilityTrusted else { return }
        guard targetMode == .desktop || hasTargetSelected else { return }

        guard let hotkey = toggleHotkey else { return }
        hotkeys.startMonitoring(hotkey: hotkey) { [weak self] in
            self?.handleToggleHotkey()
        }
    }

    private func handleToggleHotkey() {
        if options.clickAction.kind == .mouse,
           !options.clickAtCurrentPosition,
           !options.hasFixedClickPoint { return }
        clicker.toggle()
    }

    func stopHotkeyMonitoring() {
        hotkeys.stopMonitoring()
    }

    func stopClicker() {
        clicker.stop()
    }

    func startClicker() {
        syncClickerConfiguration()
        clicker.start()
    }

    func setClickerRunning(_ running: Bool) {
        if running {
            startClicker()
        } else {
            stopClicker()
        }
    }

    private func loadSettings() {
        guard let saved = SettingsStore.load() else { return }

        targetMode = saved.targetMode
        options = saved.options
        hotkeys.recordedHotkey = saved.hotkey
        clickButtonRecorder.recordedAction = saved.options.clickAction

        if let bundleID = saved.appBundleID, let name = saved.appName {
            selectedApplication = windows.applications.first {
                $0.bundleIdentifier == bundleID && $0.name == name
            }
        }

        if let owner = saved.windowOwner, let title = saved.windowTitle {
            selectedWindow = windows.windows.first {
                $0.ownerName == owner && $0.title == title
            }
        }
    }

    private func saveSettings() {
        let settings = SavedSettings(
            targetMode: targetMode,
            appBundleID: selectedApplication?.bundleIdentifier,
            appName: selectedApplication?.name,
            windowOwner: selectedWindow?.ownerName,
            windowTitle: selectedWindow?.title,
            options: options,
            hotkey: hotkeys.recordedHotkey
        )
        SettingsStore.save(settings)
    }
}
