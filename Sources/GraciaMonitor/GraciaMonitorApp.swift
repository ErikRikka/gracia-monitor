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
        .defaultSize(width: 1180, height: 760)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(after: .appInfo) {
                Button(store.lang == .ru ? "Проверить обновления..." : "Check for Updates...") {
                    Task { await updateManager.checkManually(language: store.lang) }
                }
            }
            CommandMenu(store.lang == .ru ? "Вид" : "View") {
                Button(store.lang == .ru ? "Обновить" : "Refresh") {
                    Task { await store.refreshNow() }
                }
                .keyboardShortcut("r", modifiers: .command)

                Divider()

                Button(ViewMode.monitor.title(in: store.lang)) {
                    store.viewMode = .monitor
                }
                .keyboardShortcut("1", modifiers: .command)

                Button(ViewMode.alerts.title(in: store.lang)) {
                    store.viewMode = .alerts
                }
                .keyboardShortcut("2", modifiers: .command)

                Divider()

                Button(store.displayLayout == .table
                    ? (store.lang == .ru ? "Показать карточки" : "Show Cards")
                    : (store.lang == .ru ? "Показать таблицу" : "Show Table")) {
                    store.displayLayout = (store.displayLayout == .table) ? .cards : .table
                }
                .keyboardShortcut("t", modifiers: .command)
            }
        }

        MenuBarExtra {
            MenuBarContentView(store: store, updateManager: updateManager)
        } label: {
            Image(nsImage: MenuBarIconFactory.icon(
                hasAlert: store.failedCount > 0 || updateManager.availableRelease != nil
            ))
            .accessibilityLabel("Gracia Monitor")
        }
        .menuBarExtraStyle(.window)
    }
}
