import Foundation

enum Format {
  static func hm(_ minutes: Int) -> String { String(format: "%d:%02d", minutes / 60, minutes % 60) }

  /// Menu bar text, or nil when there is no time to show (charged, or held while plugged in).
  static func menuText(_ s: Snapshot) -> String? {
    let minutes: Int?, suffix: String
    switch s.state {
    case .discharging: (minutes, suffix) = (s.minutesToEmpty, "left")
    case .charging: (minutes, suffix) = (s.minutesToFull, "to full")
    default: return nil
    }
    return "\(minutes.map(hm) ?? "–:––") \(suffix)"
  }

  static func headline(_ s: Snapshot) -> String {
    switch s.state {
    case .discharging: s.minutesToEmpty.map { "\(hm($0)) left" } ?? "Estimating…"
    case .charging: s.minutesToFull.map { "\(hm($0)) to full" } ?? "Estimating…"
    case .charged: "Charged"
    case .notCharging: "Not charging"
    case .none: "No battery"
    }
  }

  static func status(_ s: Snapshot) -> String {
    let adapter = s.adapterWatts.map { " · \($0) W adapter" } ?? ""
    switch s.state {
    case .discharging: return "On battery"
    case .charging: return "Charging" + adapter
    case .charged: return "Plugged in, fully charged" + adapter
    case .notCharging: return "Plugged in, charge on hold" + adapter
    case .none: return "This Mac has no internal battery"
    }
  }

  static func power(_ s: Snapshot) -> String {
    guard let w = s.watts else { return "—" }
    if abs(w) < 0.1 { return "idle" }
    return w > 0 ? String(format: "%.1f W into the battery", w) : String(format: "%.1f W from the battery", -w)
  }
}
