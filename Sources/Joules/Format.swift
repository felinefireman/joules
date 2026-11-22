import Foundation

enum Format {
  static func hm(_ minutes: Int) -> String { String(format: "%d:%02d", minutes / 60, minutes % 60) }

  /// Menu bar text: "2:41 left" on battery, "1:05 to full" while charging, nothing otherwise.
  static func menuText(_ s: Snapshot) -> String? {
    guard s.hasBattery else { return nil }
    if !s.onAC { return "\(s.minutesToEmpty.map(hm) ?? "–:––") left" }
    if s.charging { return "\(s.minutesToFull.map(hm) ?? "–:––") to full" }
    return nil
  }
}
