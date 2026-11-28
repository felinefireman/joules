import Foundation
import UserNotifications

/// Notifies once when the charge crosses a threshold on the way down, and (optionally)
/// when charging stops while plugged in.
enum Alerts {
  static func requestPermission() {
    UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
  }

  static func check(old: Snapshot, new: Snapshot) {
    let d = UserDefaults.standard
    guard d.bool(forKey: Key.alertsOn), old.hasBattery, new.hasBattery else { return }

    if !new.onAC {
      let critical = d.integer(forKey: Key.alertCritical), low = d.integer(forKey: Key.alertLow)
      if old.percent > critical && new.percent <= critical {
        post("Battery critical", remaining(new), sound: true)
      } else if old.percent > low && new.percent <= low {
        post("Battery low", remaining(new), sound: false)
      }
    }

    if d.bool(forKey: Key.alertFull), new.onAC, old.state == .charging,
       new.state == .charged || new.state == .notCharging {
      post("Charging finished", "\(new.percent)%. You can unplug.", sound: false)
    }
  }

  private static func remaining(_ s: Snapshot) -> String {
    s.minutesToEmpty.map { "\(s.percent)% left, about \(Format.hm($0))." } ?? "\(s.percent)% left."
  }

  private static func post(_ title: String, _ body: String, sound: Bool) {
    let c = UNMutableNotificationContent()
    c.title = title
    c.body = body
    if sound { c.sound = .default }
    UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
  }
}
