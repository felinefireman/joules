import Foundation
import IOKit.ps

struct Sample: Codable, Identifiable {
  var t: Date
  var pct: Int
  var watts: Double?
  var ac: Bool
  var id: Date { t }
}

/// Reads the battery when macOS says power changed, once a minute as a backstop, and every
/// 2 seconds while the panel is open. Keeps a 24-hour history, one sample a minute.
@MainActor final class Monitor: ObservableObject {
  @Published private(set) var now = Snapshot()
  @Published private(set) var samples: [Sample] = []
  var onChange: (() -> Void)?

  private var fast: Timer?
  private let file: URL = {
    let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Joules", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir.appendingPathComponent("history.json")
  }()

  func start() {
    samples = (try? JSONDecoder().decode([Sample].self, from: Data(contentsOf: file))) ?? []
    refresh()
    let ctx = Unmanaged.passUnretained(self).toOpaque()
    if let src = IOPSNotificationCreateRunLoopSource({ ctx in
      guard let ctx else { return }
      let monitor = Unmanaged<Monitor>.fromOpaque(ctx).takeUnretainedValue()
      MainActor.assumeIsolated { monitor.refresh() }
    }, ctx)?.takeRetainedValue() {
      CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
    }
    schedule(every: 60)
  }

  /// Panel open: refresh every 2 s so the watts are live.
  func setFast(_ on: Bool) {
    fast?.invalidate()
    fast = on ? schedule(every: 2) : nil
  }

  func refresh() {
    let s = Battery.read()
    Alerts.check(old: now, new: s)
    if s != now { now = s }
    record(s)
    onChange?()
  }

  @discardableResult private func schedule(every seconds: TimeInterval) -> Timer {
    let t = Timer(timeInterval: seconds, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.refresh() }
    }
    RunLoop.main.add(t, forMode: .common)
    return t
  }

  private func record(_ s: Snapshot) {
    guard s.hasBattery else { return }
    if let last = samples.last, Date().timeIntervalSince(last.t) < 55 { return }
    samples.append(Sample(t: Date(), pct: s.percent, watts: s.watts, ac: s.onAC))
    let cutoff = Date().addingTimeInterval(-24 * 3600)
    if let first = samples.firstIndex(where: { $0.t >= cutoff }), first > 0 {
      samples.removeFirst(first)
    }
    try? JSONEncoder().encode(samples).write(to: file, options: .atomic)
  }
}
