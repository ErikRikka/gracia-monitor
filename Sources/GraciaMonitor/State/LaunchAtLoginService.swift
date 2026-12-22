import Foundation
import ServiceManagement

enum LaunchAtLoginService {
    static let agentLabel = "com.erikrikka.gracia-monitor"

    enum State: Equatable {
        case enabled
        case disabled
        case requiresApproval
    }

    static var launchAgentURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library")
            .appendingPathComponent("LaunchAgents")
            .appendingPathComponent("\(agentLabel).plist")
    }

    static func currentState() -> State {
        if FileManager.default.fileExists(atPath: launchAgentURL.path) {
            return .enabled
        }
        switch SMAppService.mainApp.status {
        case .enabled:
            return .enabled
        case .requiresApproval:
            return .requiresApproval
        default:
            return .disabled
        }
    }

    static func setEnabled(_ enabled: Bool) throws -> State {
        let fm = FileManager.default
        if enabled {
            if Bundle.main.bundlePath.hasSuffix(".app") {
                do {
                    try SMAppService.mainApp.register()
                    if fm.fileExists(atPath: launchAgentURL.path) {
                        try? fm.removeItem(at: launchAgentURL)
                    }
                    return currentState()
                } catch {
                    // Fall back to LaunchAgent plist for ad-hoc signed apps if SMAppService rejects registration
                }
            }

            let appPath = Bundle.main.bundlePath.hasSuffix(".app")
                ? Bundle.main.bundlePath
                : "/Applications/Gracia Monitor.app"
            let plist: [String: Any] = [
                "Label": agentLabel,
                "ProgramArguments": ["/usr/bin/open", "-a", appPath],
                "RunAtLoad": true,
                "KeepAlive": false,
                "LimitLoadToSessionType": "Aqua"
            ]
            let parent = launchAgentURL.deletingLastPathComponent()
            try fm.createDirectory(at: parent, withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: launchAgentURL, options: .atomic)
            return currentState()
        } else {
            if fm.fileExists(atPath: launchAgentURL.path) {
                try fm.removeItem(at: launchAgentURL)
            }
            if SMAppService.mainApp.status == .enabled || SMAppService.mainApp.status == .requiresApproval {
                try? SMAppService.mainApp.unregister()
            }
            return currentState()
        }
    }

    static func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
