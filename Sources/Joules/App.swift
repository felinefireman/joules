import AppKit
import SwiftUI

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

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
  private let monitor = Monitor()
  private var item: NSStatusItem!
  private let popover = NSPopover()

  func applicationDidFinishLaunching(_ note: Notification) {
    item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    item.autosaveName = "joules"
    item.button?.target = self
    item.button?.action = #selector(toggle)
    item.button?.imagePosition = .imageLeading

    let host = NSHostingController(rootView: Panel().environmentObject(monitor))
    host.sizingOptions = .preferredContentSize
    popover.contentViewController = host
    popover.behavior = .transient
    popover.delegate = self

    monitor.onChange = { [weak self] in self?.render() }
    monitor.start()
  }

  private func render() {
    guard let button = item.button else { return }
    let s = monitor.now

    guard s.hasBattery else {
      button.image = nil
      button.attributedTitle = title("No battery")
      return
    }

    button.image = Gauge.image(percent: s.percent, charging: s.state == .charging, plugged: s.onAC,
                               low: !s.onAC && s.percent <= 20)
    button.attributedTitle = title(Format.menuText(s).map { " " + $0 } ?? "")
    button.toolTip = "\(Format.headline(s)) · \(s.percent)%"
  }

  private func title(_ s: String) -> NSAttributedString {
    NSAttributedString(string: s, attributes: [.font: NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)])
  }

  @objc private func toggle() {
    if popover.isShown { popover.performClose(nil); return }
    guard let button = item.button else { return }
    monitor.setFast(true)
    monitor.refresh()
    popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    NSApp.activate(ignoringOtherApps: true)
    popover.contentViewController?.view.window?.makeKey()
  }

  func popoverDidClose(_ note: Notification) { monitor.setFast(false) }
}
