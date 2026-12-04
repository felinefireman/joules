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

  @ViewBuilder private var steps: some View {
    VStack(alignment: .leading, spacing: 8) {
      switch model.layout {
      case .joulesOnly:
        step(model.iconShown == false,
             "In System Settings → Control Center, find Battery and turn off Show in Menu Bar.")
      case .besideApple:
        step(model.iconShown != false,
             "In System Settings → Control Center, find Battery and turn on Show in Menu Bar.")
        step(model.percentShown == true, "Under it, turn on Show Percentage.")
      }
      Button("Open Control Center Settings") { AppleBattery.openSettings() }
      Text("Then ⌘-drag the icons in the menu bar to put Joules! where you want it.")
        .font(.callout).foregroundStyle(.secondary)
    }
  }

  private func step(_ done: Bool, _ text: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Image(systemName: done ? "checkmark.circle.fill" : "circle")
        .foregroundStyle(done ? Color.green : Color.secondary)
      Text(text).fixedSize(horizontal: false, vertical: true)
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
