import Foundation

enum Key {
  static let display = "display"
  static let timeStyle = "timeStyle"
  static let alertsOn = "alertsOn"
  static let alertLow = "alertLow"
  static let alertCritical = "alertCritical"
  static let alertFull = "alertFull"
  static let range = "rangeHours"
  static let setupDone = "setupDone"
  static let autoUpdate = "autoUpdate"

  static let defaults: [String: Any] = [
    display: Display.all.rawValue,
    timeStyle: TimeStyle.words.rawValue,
    alertsOn: true,
    alertLow: 20,
    alertCritical: 10,
    alertFull: false,
    range: 6,
    autoUpdate: true,
  ]
}

/// What sits in the menu bar.
enum Display: String, CaseIterable, Identifiable {
  case all, time, gaugeTime, gauge, gaugePercent
  var id: String { rawValue }
  var title: String {
    switch self {
    case .all: "Gauge, percentage and time"
    case .time: "Time only"
    case .gaugeTime: "Gauge and time"
    case .gauge: "Gauge only"
    case .gaugePercent: "Gauge and percentage"
    }
  }
}

/// How the time reads: "2:41 left", the classic Mac OS X "(2:41)", or a bare "2:41".
enum TimeStyle: String, CaseIterable, Identifiable {
  case words, classic, bare
  var id: String { rawValue }
  var title: String {
    switch self {
    case .words: "2:41 left"
    case .classic: "(2:41)"
    case .bare: "2:41"
    }
  }
}

enum Format {
  static func hm(_ minutes: Int) -> String { String(format: "%d:%02d", minutes / 60, minutes % 60) }

  /// Menu bar text, or nil when there is no time to show (charged, or held while plugged in).
  static func menuText(_ s: Snapshot, _ style: TimeStyle) -> String? {
    let minutes: Int?, suffix: String
    switch s.state {
    case .discharging: (minutes, suffix) = (s.minutesToEmpty, "left")
    case .charging: (minutes, suffix) = (s.minutesToFull, "to full")
    default: return nil
    }
    let time = minutes.map(hm) ?? "–:––"
    switch style {
    case .words: return "\(time) \(suffix)"
    case .classic: return "(\(time))"
    case .bare: return time
    }
  }

  static func headline(_ s: Snapshot) -> String {
    switch s.state {
    case .discharging: s.minutesToEmpty.map { "\(hm($0)) left" } ?? "Estimating…"
    case .charging: s.minutesToFull.map { "\(hm($0)) to full" } ?? "Estimating…"
    case .charged: "Fully charged"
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
