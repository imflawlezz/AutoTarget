import CoreGraphics
import Foundation

struct SavedSettings: Codable {
    var targetMode: TargetMode
    var appBundleID: String?
    var appName: String?
    var windowOwner: String?
    var windowTitle: String?
    var options: AutoClickerOptions
    var hotkey: RecordedHotkey?
}

enum SettingsStore {
    private static let key = "dev.imflawlezz.AutoTarget.settings"

    static func load() -> SavedSettings? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(SavedSettings.self, from: data)
    }

    static func save(_ settings: SavedSettings) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
