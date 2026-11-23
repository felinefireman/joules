import Foundation
import IOKit
import IOKit.ps

/// One reading of the internal battery. Everything past `minutesToFull` comes from the
/// AppleSmartBattery registry entry and can be missing on some Macs.
struct Snapshot: Equatable {
  var hasBattery = false
  var percent = 0
  var onAC = false
  var charging = false
  var charged = false
  var minutesToEmpty: Int?  // nil while macOS is still estimating
  var minutesToFull: Int?
  var volts: Double?
  var amps: Double?  // positive while charging, negative while discharging
  var celsius: Double?
  var cycles: Int?
  var designMAh: Int?
  var fullMAh: Int?  // what the battery holds when full today
  var adapterWatts: Int?
  var adapterName: String?
  var condition: String?  // set only when macOS flags the battery ("Check Battery", ...)

  var watts: Double? {
    guard let v = volts, let a = amps else { return nil }
    return v * a
  }
  var health: Double? {
    guard let d = designMAh, let f = fullMAh, d > 0 else { return nil }
    return Double(f) / Double(d)
  }

  enum State { case discharging, charging, charged, notCharging, none }
  var state: State {
    guard hasBattery else { return .none }
    if !onAC { return .discharging }
    if charging { return .charging }
    if charged || percent >= 100 { return .charged }
    return .notCharging  // plugged in but held, e.g. Optimized Battery Charging at 80%
  }
}

enum Battery {
  static func read() -> Snapshot {
    var s = Snapshot()

    if let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
       let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef],
       let b = list.lazy
         .compactMap({ IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] })
         .first(where: { ($0[kIOPSTypeKey] as? String) == kIOPSInternalBatteryType }) {
      s.hasBattery = true
      let cur = b[kIOPSCurrentCapacityKey] as? Int ?? 0
      let max = b[kIOPSMaxCapacityKey] as? Int ?? 100
      s.percent = max > 0 ? Int((Double(cur) * 100 / Double(max)).rounded()) : cur
      s.onAC = (b[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
      s.charging = b[kIOPSIsChargingKey] as? Bool ?? false
      s.charged = b[kIOPSIsChargedKey] as? Bool ?? false
      let toEmpty = b[kIOPSTimeToEmptyKey] as? Int ?? -1
      let toFull = b[kIOPSTimeToFullChargeKey] as? Int ?? -1
      s.minutesToEmpty = toEmpty > 0 ? toEmpty : nil
      s.minutesToFull = toFull > 0 ? toFull : nil
      s.condition = b["BatteryHealthCondition"] as? String
    }

    let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
    guard service != 0 else { return s }
    defer { IOObjectRelease(service) }
    var props: Unmanaged<CFMutableDictionary>?
    guard IORegistryEntryCreateCFProperties(service, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
          let d = props?.takeRetainedValue() as? [String: Any] else { return s }

    // Apple Silicon keeps some values only inside BatteryData. Negative currents arrive as
    // huge unsigned numbers, so read them through int64Value to get the sign back.
    let data = d["BatteryData"] as? [String: Any] ?? [:]
    func int(_ key: String) -> Int? {
      ((d[key] ?? data[key]) as? NSNumber).map { Int($0.int64Value) }
    }
    if let mV = int("Voltage") { s.volts = Double(mV) / 1000 }
    if let mA = int("InstantAmperage") ?? int("Amperage") { s.amps = Double(mA) / 1000 }
    if let t = int("Temperature") ?? int("VirtualTemperature"), t > 0 { s.celsius = Double(t) / 100 }
    s.cycles = int("CycleCount")
    s.designMAh = int("DesignCapacity")
    s.fullMAh = int("AppleRawMaxCapacity") ?? int("NominalChargeCapacity")
    if s.onAC, let a = d["AdapterDetails"] as? [String: Any] {
      s.adapterWatts = (a["Watts"] as? NSNumber)?.intValue
      s.adapterName = (a["Name"] as? String) ?? (a["Description"] as? String)
    }
    return s
  }
}
