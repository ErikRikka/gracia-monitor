import Foundation
import UserNotifications
import GraciaMonitorCore

final class NotificationService: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = NotificationService()

    private let isBundleSupported: Bool
    private var authorizationRequested = false

    private override init() {
        self.isBundleSupported =
            Bundle.main.bundleURL.pathExtension == "app" &&
            Bundle.main.bundleIdentifier != nil
        super.init()
    }

    func configure() {
        guard isBundleSupported else { return }
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        guard !authorizationRequested else { return }
        authorizationRequested = true
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func send(transitions: [StatusTransition], language: ResolvedLanguage = .ru) {
        guard isBundleSupported, !transitions.isEmpty else { return }
        let center = UNUserNotificationCenter.current()

        for transition in transitions {
            let segment = transition.segment
            let content = UNMutableNotificationContent()

            switch transition.newStatus {
            case .failed:
                content.title = language == .ru
                    ? "Ошибка: \(segment.shortDatasetName)"
                    : "Failed: \(segment.shortDatasetName)"
                content.sound = .default
            case .successful:
                content.title = language == .ru
                    ? "Готово: \(segment.shortDatasetName)"
                    : "Done: \(segment.shortDatasetName)"
                content.sound = .default
            default:
                continue
            }

            var parts: [String] = []
            if segment.rangeFormatted != "—" {
                parts.append(segment.rangeFormatted)
            }
            if segment.chunks.isParallelized {
                parts.append(segment.chunks.progressText)
            }
            if !segment.comment.isEmpty {
                parts.append(segment.comment)
            } else {
                parts.append(segment.groupName)
            }

            content.body = parts.joined(separator: " · ")
            content.userInfo = ["segmentId": segment.id]

            let request = UNNotificationRequest(
                identifier: "segment-\(segment.id)-\(transition.newStatus.rawValue)",
                content: content,
                trigger: nil
            )
            center.add(request)
        }
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if let segmentId = response.notification.request.content.userInfo["segmentId"] as? String,
           let url = URL(string: "https://gracia.ai/training-segment/\(segmentId)") {
            Task { @MainActor in
                BrowserOpener.open(url)
            }
        }
        completionHandler()
    }
}
