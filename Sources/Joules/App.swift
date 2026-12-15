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
    UserDefaults.standard.register(defaults: Key.defaults)

    item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    item.autosaveName = "joules"
    item.button?.target = self
    item.button?.action = #selector(toggle)
    item.button?.imagePosition = .imageLeading

    let host = NSHostingController(rootView: Panel(ui: PanelState()).environmentObject(monitor))
    host.sizingOptions = .preferredContentSize
    popover.contentViewController = host
    popover.behavior = .transient
    popover.delegate = self

    monitor.onChange = { [weak self] in self?.render() }
    monitor.start()
    NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
      MainActor.assumeIsolated { self?.render() }
    }
    if UserDefaults.standard.bool(forKey: Key.alertsOn) { Alerts.requestPermission() }
    if !UserDefaults.standard.bool(forKey: Key.setupDone) { SetupWindow.shared.show() }
    Updater.shared.start()
  }

  private func render() {
    guard let button = item.button else { return }
    let d = UserDefaults.standard
    let s = monitor.now
    let display = Display(rawValue: d.string(forKey: Key.display) ?? "") ?? .all
    let style = TimeStyle(rawValue: d.string(forKey: Key.timeStyle) ?? "") ?? .words

    guard s.hasBattery else {
      button.image = nil
      button.attributedTitle = title("No battery")
      return
    }

    let low = !s.onAC && s.percent <= d.integer(forKey: Key.alertLow)
    button.image = display == .time ? nil
      : Gauge.image(percent: s.percent, charging: s.state == .charging, plugged: s.onAC, low: low)

    let full = s.state == .charged
    let percent = full ? "Fully charged" : "\(s.percent)%"
    let text: String?
    switch display {
    case .all: text = full ? percent : percent + (Format.menuText(s, style).map { " " + $0 } ?? "")
    case .time: text = Format.menuText(s, style) ?? percent  // never empty, so it stays clickable
    case .gaugeTime: text = full ? percent : Format.menuText(s, style)
    case .gauge: text = nil
    case .gaugePercent: text = percent
    }
    button.attributedTitle = title(text.map { button.image == nil ? $0 : " " + $0 } ?? "")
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
