import Foundation
import IOKit.ps

/// Reads the battery when macOS says power changed, once a minute as a backstop, and every
/// 2 seconds while the panel is open.
@MainActor final class Monitor: ObservableObject {
  @Published private(set) var now = Snapshot()
  var onChange: (() -> Void)?

  private var fast: Timer?
  func start() {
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
    if s != now { now = s }
    onChange?()
  }

  @discardableResult private func schedule(every seconds: TimeInterval) -> Timer {
    let t = Timer(timeInterval: seconds, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.refresh() }
    }
    RunLoop.main.add(t, forMode: .common)
    return t
  }
}
