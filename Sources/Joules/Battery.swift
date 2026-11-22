import Foundation
import IOKit.ps

/// One reading of the internal battery.
struct Snapshot: Equatable {
  var hasBattery = false
  var percent = 0
  var onAC = false
  var charging = false
  var minutesToEmpty: Int?  // nil while macOS is still estimating
  var minutesToFull: Int?
}

enum Battery {
  static func read() -> Snapshot {
    var s = Snapshot()
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
          let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef],
          let b = list.lazy
            .compactMap({ IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] })
            .first(where: { ($0[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType }) else { return s }
    s.hasBattery = true
    let cur = b[kIOPSCurrentCapacityKey] as? Int ?? 0
    let max = b[kIOPSMaxCapacityKey] as? Int ?? 100
    s.percent = max > 0 ? Int((Double(cur) * 100 / Double(max)).rounded()) : cur
    s.onAC = (b[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
    s.charging = b[kIOPSIsChargingKey] as? Bool ?? false
    let toEmpty = b[kIOPSTimeToEmptyKey] as? Int ?? -1
    let toFull = b[kIOPSTimeToFullChargeKey] as? Int ?? -1
    s.minutesToEmpty = toEmpty > 0 ? toEmpty : nil
    s.minutesToFull = toFull > 0 ? toFull : nil
    return s
  }
}
