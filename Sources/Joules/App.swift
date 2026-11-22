import AppKit
import IOKit.ps

@main
enum Main {
  static func main() {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)  // menu bar only: no Dock icon
    app.run()
  }
}

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
  private var item: NSStatusItem!

  func applicationDidFinishLaunching(_ note: Notification) {
    item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    item.autosaveName = "joules"
    item.button?.imagePosition = .imageLeading

    // Redraw the moment macOS says power changed, plus once a minute as a backstop.
    let ctx = Unmanaged.passUnretained(self).toOpaque()
    if let src = IOPSNotificationCreateRunLoopSource({ ctx in
      guard let ctx else { return }
      let d = Unmanaged<AppDelegate>.fromOpaque(ctx).takeUnretainedValue()
      MainActor.assumeIsolated { d.render() }
    }, ctx)?.takeRetainedValue() {
      CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
    }
    let t = Timer(timeInterval: 60, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.render() } }
    RunLoop.main.add(t, forMode: .common)
    render()
  }

  private func render() {
    let s = Battery.read()
    guard let button = item.button else { return }
    guard s.hasBattery else {
      button.image = nil
      button.attributedTitle = title("No battery")
      return
    }
    button.image = Gauge.image(percent: s.percent, charging: s.charging, plugged: s.onAC, low: !s.onAC && s.percent <= 20)
    button.attributedTitle = title(Format.menuText(s).map { " " + $0 } ?? "")
  }

  private func title(_ text: String) -> NSAttributedString {
    NSAttributedString(string: text, attributes: [
      .font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)])
  }
}
