import Foundation
import UserNotifications
import os

protocol StatusNotifying: Sendable {
    func requestAuthorization() async -> Bool
    func notify(events: [StatusChangeEvent]) async
}

struct UserNotificationService: StatusNotifying {
    private static let logger = Logger(subsystem: "io.github.benjagc2002.reviewbar", category: "notifications")

    private var isAvailableInCurrentProcess: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    func requestAuthorization() async -> Bool {
        guard isAvailableInCurrentProcess else { return false }
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            Self.logger.error("Failed to request notification permission: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    func notify(events: [StatusChangeEvent]) async {
        guard isAvailableInCurrentProcess, !events.isEmpty else { return }
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else {
            return
        }

        for event in events {
            let content = UNMutableNotificationContent()
            content.title = event.notificationTitle
            content.body = event.notificationBody
            content.sound = .default

            let request = UNNotificationRequest(
                identifier: "reviewbar.status.\(event.appID).\(UUID().uuidString)",
                content: content,
                trigger: nil
            )

            do {
                try await center.add(request)
            } catch {
                Self.logger.error("Failed to post notification: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}
