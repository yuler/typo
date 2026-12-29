import Foundation
import UserNotifications

enum NotificationScheduler {
  static let reminderIdentifier = "cc.yuler.typo.daily_review_reminder"

  static func requestAuthorization() async -> Bool {
    do {
      return try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    } catch {
      return false
    }
  }

  static func scheduleDailyReminder(hour: Int, minute: Int, activeCount: Int) async {
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: [reminderIdentifier])

    guard activeCount > 0 else { return }

    let content = UNMutableNotificationContent()
    content.title = "Typo 今日复盘"
    content.body = "有 \(min(activeCount, 5)) 张精选错题卡等你瞄一眼，30 秒搞定。"
    content.sound = .default

    var components = DateComponents()
    components.hour = hour
    components.minute = minute

    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
    let request = UNNotificationRequest(identifier: reminderIdentifier, content: content, trigger: trigger)
    try? await center.add(request)
  }

  static func cancelDailyReminder() {
    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [reminderIdentifier])
  }
}
