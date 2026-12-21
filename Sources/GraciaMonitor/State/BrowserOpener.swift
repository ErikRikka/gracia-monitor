import AppKit
import Foundation

@MainActor
enum BrowserOpener {
    private static let chromeBundleID = "com.google.Chrome"

    static func open(_ url: URL?) {
        guard let url else { return }
        if let chromeURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: chromeBundleID) {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.open([url], withApplicationAt: chromeURL, configuration: config) { _, error in
                if error != nil {
                    DispatchQueue.main.async {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        } else {
            NSWorkspace.shared.open(url)
        }
    }
}
