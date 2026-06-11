import Foundation
import UserNotifications

@MainActor
final class NotificationService {
    static let shared = NotificationService()

    private(set) var isAuthorized = false

    func requestPermission() async {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        isAuthorized = granted
    }

    func checkAuthorization() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        isAuthorized = settings.authorizationStatus == .authorized
    }

    /// Schedule a reminder N days before the deadline string (format "d MMMM yyyy" or "dd/MM/yyyy").
    func scheduleReminder(
        for document: AdminDocument,
        daysBeforeDeadline: Int
    ) async throws {
        guard let deadlineDate = parseDate(document.dateLimite) else { return }
        guard let fireDate = Calendar.current.date(byAdding: .day, value: -daysBeforeDeadline, to: deadlineDate) else { return }
        guard fireDate > .now else { return }

        let content = UNMutableNotificationContent()
        content.title = document.organisme
        content.body = daysBeforeDeadline == 0
            ? "⚠️ Échéance aujourd'hui : \(document.titre)"
            : "⏰ Dans \(daysBeforeDeadline) jour\(daysBeforeDeadline > 1 ? "s" : "") : \(document.titre)"
        content.sound = .default
        content.userInfo = ["documentID": document.id]

        var dateComponents = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fireDate)
        dateComponents.hour = 9
        dateComponents.minute = 0

        let trigger = UNCalendarNotificationTrigger(dateMatching: dateComponents, repeats: false)
        let request = UNNotificationRequest(
            identifier: notificationID(documentID: document.id, days: daysBeforeDeadline),
            content: content,
            trigger: trigger
        )
        try await UNUserNotificationCenter.current().add(request)
    }

    func cancelReminders(for documentID: Int64) {
        let ids = [0, 1, 3, 7].map { notificationID(documentID: documentID, days: $0) }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
    }

    func scheduledReminders(for documentID: Int64) async -> [UNNotificationRequest] {
        let pending = await UNUserNotificationCenter.current().pendingNotificationRequests()
        let prefix = "l99.reminder.\(documentID)."
        return pending.filter { $0.identifier.hasPrefix(prefix) }
    }

    private func notificationID(documentID: Int64, days: Int) -> String {
        "l99.reminder.\(documentID).j\(days)"
    }

    private func parseDate(_ string: String?) -> Date? {
        guard let string else { return nil }
        let formatters: [DateFormatter] = [
            { let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "d MMMM yyyy"; return f }(),
            { let f = DateFormatter(); f.locale = Locale(identifier: "fr_FR"); f.dateFormat = "dd/MM/yyyy"; return f }(),
            { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f }(),
        ]
        return formatters.compactMap { $0.date(from: string) }.first
    }
}
