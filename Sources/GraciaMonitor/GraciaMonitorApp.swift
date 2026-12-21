import AppKit
import SwiftUI
import GraciaMonitorCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        FontLoader.registerBundledFonts()
        NSApplication.shared.setActivationPolicy(.regular)
    }
}

@main
struct GraciaMonitorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = MonitorStore()
    @StateObject private var updateManager = UpdateManager()

    var body: some Scene {
        Window("Gracia Monitor", id: "main") {
            MainWindowView(store: store, updateManager: updateManager)
        }
        .defaultSize(width: 1140, height: 740)
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(after: .appInfo) {
                Button(store.lang == .ru ? "Проверить обновления..." : "Check for Updates...") {
                    Task { await updateManager.checkManually(language: store.lang) }
                }
            }
        }

        MenuBarExtra {
            MenuBarContentView(store: store, updateManager: updateManager)
        } label: {
            HStack(spacing: 4) {
                Image(
                    systemName: updateManager.availableRelease != nil
                        ? "arrow.down.circle.fill"
                        : (store.failedCount > 0 ? "exclamationmark.triangle.fill" : "circle.grid.2x2.fill")
                )
                if !store.menuBarLabel.isEmpty {
                    Text(store.menuBarLabel)
                        .monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}
