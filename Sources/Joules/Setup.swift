import AppKit
import SwiftUI

/// What macOS's own battery icon is doing. Read from Control Center's preferences, which
/// System Settings writes: whether the icon is in the menu bar, and whether it shows a percentage.
enum AppleBattery {
  static var iconShown: Bool? {
    let domain = "com.apple.controlcenter" as CFString
    for key in ["NSStatusItem VisibleCC Battery", "NSStatusItem Visible Battery"] {
      if let v = CFPreferencesCopyValue(key as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? Bool {
        return v
      }
    }
    return nil
  }

  static var percentShown: Bool? {
    CFPreferencesCopyValue("BatteryShowPercentage" as CFString, "com.apple.controlcenter" as CFString,
                           kCFPreferencesCurrentUser, kCFPreferencesCurrentHost) as? Bool
  }

  /// Flips the same switch System Settings does. Control Center only reads it at launch, so it
  /// is restarted (launchd brings it straight back; the menu bar icons blink once).
  static func setIconShown(_ on: Bool) {
    write("NSStatusItem VisibleCC Battery", on, host: kCFPreferencesAnyHost)
  }

  static func setPercentShown(_ on: Bool) {
    write("BatteryShowPercentage", on, host: kCFPreferencesCurrentHost)
  }

  private static func write(_ key: String, _ value: Bool, host: CFString) {
    let domain = "com.apple.controlcenter" as CFString
    CFPreferencesSetValue(key as CFString, value as CFBoolean, domain, kCFPreferencesCurrentUser, host)
    CFPreferencesSynchronize(domain, kCFPreferencesCurrentUser, host)
    let kill = Process()
    kill.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
    kill.arguments = ["ControlCenter"]
    try? kill.run()
  }

  static func openSettings() {
    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension")!)
  }
}

/// Two ways to share the menu bar with macOS's battery icon.
enum Layout: String, CaseIterable, Identifiable {
  case joulesOnly, besideApple
  var id: String { rawValue }
  var display: Display { self == .joulesOnly ? .all : .time }
}

final class SetupModel: ObservableObject {
  @Published var layout: Layout
  @Published var iconShown = AppleBattery.iconShown
  @Published var percentShown = AppleBattery.percentShown
  private var timer: Timer?

  init() {
    let d = Display(rawValue: UserDefaults.standard.string(forKey: Key.display) ?? "")
    layout = d == .time ? .besideApple : .joulesOnly
  }

  /// Re-read every second while the window is open, so each step ticks off as you change it.
  func watch(_ on: Bool) {
    timer?.invalidate()
    timer = nil
    guard on else { return }
    let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
      CFPreferencesAppSynchronize("com.apple.controlcenter" as CFString)
      self?.iconShown = AppleBattery.iconShown
      self?.percentShown = AppleBattery.percentShown
    }
    RunLoop.main.add(t, forMode: .common)
    timer = t
  }
}

struct SetupView: View {
  @ObservedObject var model: SetupModel
  var done: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      VStack(alignment: .leading, spacing: 4) {
        Text("Set up Joules!").font(.system(size: 22, weight: .bold, design: .rounded))
        Text("macOS has its own battery icon. Pick how Joules! shares the menu bar with it.")
          .foregroundStyle(.secondary)
      }

      HStack(alignment: .top, spacing: 12) {
        card(.joulesOnly, title: "Joules! does it all",
             detail: "Joules! shows the gauge, percentage and time. Hide Apple's icon so you don't see two batteries.") {
          HStack(spacing: 5) {
            Image(nsImage: Gauge.image(percent: 72, charging: false, plugged: false, low: false))
            Text("72% 2:41 left")
          }
        }
        card(.besideApple, title: "Time next to Apple's icon",
             detail: "Apple's icon shows the charge with its percentage. Joules! adds the time beside it.") {
          HStack(spacing: 5) {
            Text("(2:41)")
            Image(systemName: "battery.75percent")
            Text("72%")
          }
        }
      }

      steps
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.primary.opacity(0.05)))

      HStack {
        Text("You can change this later: click Joules! and open Settings.")
          .font(.callout).foregroundStyle(.secondary)
        Spacer()
        Button("Done", action: done).keyboardShortcut(.defaultAction)
      }
    }
    .padding(24)
    .frame(width: 560)
  }

  private func card<Preview: View>(_ layout: Layout, title: String, detail: String,
                                   @ViewBuilder preview: () -> Preview) -> some View {
    let chosen = model.layout == layout
    return Button {
      model.layout = layout
      UserDefaults.standard.set(layout.display.rawValue, forKey: Key.display)
    } label: {
      VStack(alignment: .leading, spacing: 10) {
        preview()
          .font(.system(size: 13).monospacedDigit())
          .padding(.horizontal, 10).padding(.vertical, 5)
          .frame(maxWidth: .infinity)
          .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.07)))
        Text(title).font(.headline)
        Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
      .padding(12)
      .frame(maxWidth: .infinity, alignment: .topLeading)
      .background(RoundedRectangle(cornerRadius: 10).fill(chosen ? Color.accentColor.opacity(0.12) : Color.clear))
      .overlay(RoundedRectangle(cornerRadius: 10)
        .strokeBorder(chosen ? Color.accentColor : Color.primary.opacity(0.15), lineWidth: chosen ? 2 : 1))
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  private var iconOn: Binding<Bool> {
    Binding(get: { model.iconShown != false },
            set: { AppleBattery.setIconShown($0); model.iconShown = $0 })
  }

  private var percentOn: Binding<Bool> {
    Binding(get: { model.percentShown == true },
            set: { AppleBattery.setPercentShown($0); model.percentShown = $0 })
  }

  /// Whether Apple's icon is already set up the way the chosen layout wants it.
  private var ready: Bool {
    switch model.layout {
    case .joulesOnly: model.iconShown == false
    case .besideApple: model.iconShown != false && model.percentShown == true
    }
  }

  @ViewBuilder private var steps: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text("Apple's battery icon").font(.headline)
        Spacer()
        Label(ready ? "Set up" : "Needs a change", systemImage: ready ? "checkmark.circle.fill" : "circle.dashed")
          .font(.callout)
          .foregroundStyle(ready ? Color.green : Color.secondary)
      }
      Toggle("Show it in the menu bar", isOn: iconOn).toggleStyle(.switch)
      Toggle("Show the percentage inside it", isOn: percentOn).toggleStyle(.switch)
        .disabled(model.iconShown == false)
      Text(model.layout == .joulesOnly
           ? "Turn the icon off: Joules! shows the charge itself."
           : "Keep the icon on with its percentage: Joules! adds the time next to it.")
        .font(.callout).foregroundStyle(.secondary)
      Text("These are the same switches as in Control Center settings. The menu bar blinks once when one changes.")
        .font(.caption).foregroundStyle(.secondary)
      Button("Open Control Center settings") { AppleBattery.openSettings() }
        .buttonStyle(.link).font(.caption)
    }
  }
}

/// The setup window: shown on first launch, and again from Settings.
@MainActor final class SetupWindow: NSObject, NSWindowDelegate {
  static let shared = SetupWindow()
  private var window: NSWindow?
  private let model = SetupModel()

  func show() {
    if window == nil {
      let host = NSHostingController(rootView: SetupView(model: model) { [weak self] in self?.window?.close() })
      let w = NSWindow(contentViewController: host)
      w.title = "Joules!"
      w.styleMask = [.titled, .closable]
      w.isReleasedWhenClosed = false
      w.delegate = self
      w.center()
      window = w
    }
    model.watch(true)
    NSApp.activate(ignoringOtherApps: true)
    window?.makeKeyAndOrderFront(nil)
  }

  func windowWillClose(_ note: Notification) {
    model.watch(false)
    UserDefaults.standard.set(true, forKey: Key.setupDone)
  }
}
