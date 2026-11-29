import Foundation
import ServiceManagement

@available(macOS 13.0, *)
enum LaunchAtLoginManager {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    /// Syncs SMAppService with the UserDefaults preference, returning any error message.
    @discardableResult
    static func sync(with preference: Bool) -> String? {
        do {
            if preference && !isEnabled {
                try setEnabled(true)
            } else if !preference && isEnabled {
                try setEnabled(false)
            }
            return nil
        } catch {
            return error.localizedDescription
        }
    }
}
