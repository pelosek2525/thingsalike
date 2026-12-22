import Foundation
import UserNotifications

public final class ReminderService {
    private var isAppBundle: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    public init() {}

    public func requestAuthorization() {
        guard isAppBundle else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    public func scheduleReminder(for todo: TodoItem) {
        guard isAppBundle else { return }
        let center = UNUserNotificationCenter.current()
        let identifier = "todo-\(todo.id.uuidString)"
        center.removePendingNotificationRequests(withIdentifiers: [identifier])

        guard todo.isOpen, let reminderTime = todo.reminderTime, reminderTime > Date() else {
            return
        }

        let content = UNMutableNotificationContent()
        content.title = todo.title.isEmpty ? "Reminder" : todo.title
        if !todo.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            content.body = todo.notes
        }
        content.sound = .default

        let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: reminderTime)
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.add(request) { _ in }
    }

    public func cancelReminder(for todoId: UUID) {
        guard isAppBundle else { return }
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["todo-\(todoId.uuidString)"])
    }
}
