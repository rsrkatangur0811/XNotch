import Foundation
import UserNotifications
import Combine
import AppKit
import ApplicationServices

enum NotificationActionPresentation: String, Equatable {
    case expanded
    case fullExpanded
}

struct NotificationTapAction: Equatable {
    let actionID: String
    let payload: [String: String]
    let presentation: NotificationActionPresentation
}

struct IslandNotification: Identifiable {
    var id: String { sourceID }
    let sourceID: String
    let appName: String
    let bundleIdentifier: String?
    let appIcon: String
    let appIconURL: String?
    let title: String
    let body: String
    let senderName: String?
    let previewText: String?
    let avatarURL: String?
    let timestamp: Date
    let tapAction: NotificationTapAction?
}

@MainActor
final class NotificationManager: ObservableObject {
    private static let accessibilityPromptedDefaultsKey = "notifications.accessibilityPrompted"

    private struct DismissedNotificationRecord {
        let sourceID: String
        let appName: String
        let senderName: String?
        let previewText: String?
        let timestamp: Date
        let dismissedAt: Date
        let qualityScore: Int
    }

    static let shared = NotificationManager()

    @Published var latestNotification: IslandNotification?
    @Published var recentNotifications: [IslandNotification] = []
    @Published var hasPermission: Bool = false

    private let maxNotifications = 10
    private let deliveredMonitorQueue = DispatchQueue(label: "xnotch.notifications-delivered-monitor", qos: .utility)
    private var deliveredNotificationMonitorTimer: DispatchSourceTimer?
    private var seenDeliveredNotificationIDs: [String] = []
    private let maxSeenDeliveredNotificationIDs = 200
    private let maxDismissedNotifications = 80
    private let dismissedNotificationRetention: TimeInterval = 300
    private let lowInformationSuppressionWindow: TimeInterval = 10
    private var dismissedNotifications: [DismissedNotificationRecord] = []
    private var hasRequestedAccessibilityPrompt = UserDefaults.standard.bool(
        forKey: NotificationManager.accessibilityPromptedDefaultsKey
    )

    private init() {
        checkPermission()
        startMonitoring()
    }

    // MARK: - Permission

    func checkPermission() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            DispatchQueue.main.async {
                self?.hasPermission = settings.authorizationStatus == .authorized
            }
        }
    }

    func requestPermission() {
        Task {
            do {
                let granted = try await UNUserNotificationCenter.current()
                    .requestAuthorization(options: [.alert, .sound, .badge])
                await MainActor.run {
                    hasPermission = granted
                }
            } catch {
                print("Notification permission error: \(error)")
            }
        }
    }

    // MARK: - Monitoring

    private func startMonitoring() {
        startDeliveredNotificationMonitor()
    }

    private func startDeliveredNotificationMonitor() {
        let timer = DispatchSource.makeTimerSource(queue: deliveredMonitorQueue)
        timer.schedule(deadline: .now(), repeating: .seconds(2))
        timer.setEventHandler { [weak self] in
            Task { @MainActor in
                self?.pollDeliveredNotifications()
            }
        }
        deliveredNotificationMonitorTimer = timer
        timer.resume()
    }

    private func pollDeliveredNotifications() {
        UNUserNotificationCenter.current().getDeliveredNotifications { notifications in
            let sorted = notifications.sorted { $0.date > $1.date }
            
            for notification in sorted {
                let id = notification.request.identifier
                
                Task { @MainActor in
                    if !self.seenDeliveredNotificationIDs.contains(id) {
                        self.processDeliveredNotification(notification)
                        self.seenDeliveredNotificationIDs.append(id)
                        if self.seenDeliveredNotificationIDs.count > self.maxSeenDeliveredNotificationIDs {
                            self.seenDeliveredNotificationIDs.removeFirst()
                        }
                    }
                }
            }
        }
    }

    private func processDeliveredNotification(_ delivered: UNNotification) {
        let content = delivered.request.content
        let appName = bundleDisplayName(for: delivered.request.content.userInfo["bundleId"] as? String) ?? "System"
        
        let incoming = IslandNotification(
            sourceID: "delivered:\(delivered.request.identifier)",
            appName: appName,
            bundleIdentifier: delivered.request.content.userInfo["bundleId"] as? String,
            appIcon: "bell.fill",
            appIconURL: nil,
            title: content.title,
            body: content.body,
            senderName: content.subtitle.isEmpty ? nil : content.subtitle,
            previewText: content.body,
            avatarURL: nil,
            timestamp: delivered.date,
            tapAction: nil
        )

        addNotification(incoming)
    }

    private func bundleDisplayName(for bundleID: String?) -> String? {
        guard let bundleID,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID),
              let bundle = Bundle(url: url) else {
            return nil
        }
        return bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
    }

    // MARK: - Public API

    func addNotification(_ notification: IslandNotification) {
        if shouldSuppressIncomingNotification(notification) {
            return
        }

        if let duplicateIndex = duplicateNotificationIndex(for: notification) {
            let existing = recentNotifications[duplicateIndex]
            let preferred = preferredNotification(between: existing, and: notification)
            
            if preferred.id == notification.id {
                recentNotifications.remove(at: duplicateIndex)
                insertAndShow(notification)
            }
            return
        }

        insertAndShow(notification)
    }

    private func insertAndShow(_ notification: IslandNotification) {
        latestNotification = notification
        recentNotifications.insert(notification, at: 0)
        if recentNotifications.count > maxNotifications {
            recentNotifications.removeLast()
        }
        AppState.shared.showHUD(module: .notifications)
    }

    func clearNotification(_ id: String) {
        recentNotifications.removeAll { $0.id == id }
        if latestNotification?.id == id {
            latestNotification = recentNotifications.first
        }
    }

    func clearAll() {
        recentNotifications.removeAll()
        latestNotification = nil
    }

    func activateNotification(_ notification: IslandNotification) {
        if let bundleID = notification.bundleIdentifier {
            NSWorkspace.shared.launchApplication(withBundleIdentifier: bundleID, options: [], additionalEventParamDescriptor: nil, launchIdentifier: nil)
        }
    }

    // MARK: - Helpers

    private func duplicateNotificationIndex(for incoming: IslandNotification) -> Int? {
        recentNotifications.firstIndex { existing in
            notificationsMatch(existing, incoming)
        }
    }

    private func notificationsMatch(_ existing: IslandNotification, _ incoming: IslandNotification) -> Bool {
        if existing.sourceID == incoming.sourceID {
            return true
        }

        if existing.appName.localizedCaseInsensitiveCompare(incoming.appName) == .orderedSame &&
            existing.title == incoming.title &&
            existing.body == incoming.body &&
            abs(existing.timestamp.timeIntervalSince(incoming.timestamp)) <= 15 {
            return true
        }

        return false
    }

    private func shouldSuppressIncomingNotification(_ notification: IslandNotification) -> Bool {
        pruneDismissedNotifications()
        return dismissedNotifications.contains(where: { $0.sourceID == notification.sourceID })
    }

    private func pruneDismissedNotifications(now: Date = Date()) {
        dismissedNotifications.removeAll { now.timeIntervalSince($0.dismissedAt) > dismissedNotificationRetention }
    }

    private func preferredNotification(
        between existing: IslandNotification,
        and incoming: IslandNotification
    ) -> IslandNotification {
        let existingScore = notificationQualityScore(existing)
        let incomingScore = notificationQualityScore(incoming)
        return incomingScore > existingScore ? incoming : existing
    }

    private func notificationQualityScore(_ notification: IslandNotification) -> Int {
        var score = 0
        if !notification.title.isEmpty { score += 2 }
        if !notification.body.isEmpty { score += 3 }
        return score
    }

    private func cleanText(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    deinit {
        deliveredNotificationMonitorTimer?.cancel()
        deliveredNotificationMonitorTimer = nil
    }
}
