import AppKit
import Charts
import ServiceManagement
import SwiftUI

/// View state kept outside the view: the Command Line Tools have no plugin for SwiftUI's @State macro,
/// so Joules builds without Xcode.
final class PanelState: ObservableObject {
  @Published var showSettings = false
  @Published var openAtLogin = SMAppService.mainApp.status == .enabled
}

/// The popover: time, a segmented ThinkPad-style bar, battery details, history and settings.
struct Panel: View {
  @EnvironmentObject var monitor: Monitor
  @AppStorage(Key.display) private var display = Display.all.rawValue
  @AppStorage(Key.timeStyle) private var timeStyle = TimeStyle.words.rawValue
  @AppStorage(Key.alertsOn) private var alertsOn = true
  @AppStorage(Key.alertLow) private var alertLow = 20
  @AppStorage(Key.alertCritical) private var alertCritical = 10
  @AppStorage(Key.alertFull) private var alertFull = false
  @AppStorage(Key.range) private var rangeHours = 6
  @AppStorage(Key.autoUpdate) private var autoUpdate = true
  @ObservedObject var ui: PanelState
  @ObservedObject var updater = Updater.shared

  private var s: Snapshot { monitor.now }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      header
      if s.hasBattery {
        bar
        Divider()
        details
        Divider()
        history
      }
      if let r = updater.available {
        HStack {
          Text("Joules! \(r.version) is out.").font(.callout)
          Spacer()
          Button("Release notes") { NSWorkspace.shared.open(r.page) }.buttonStyle(.link).font(.callout)
          Button(updater.busy ? "Updating…" : "Update") { updater.install() }.disabled(updater.busy)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.accentColor.opacity(0.12)))
      }
      Divider()
      DisclosureGroup("Settings", isExpanded: $ui.showSettings) { settings.padding(.top, 8) }
      HStack {
        Button("Battery Settings…") {
          NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension")!)
        }
        Spacer()
        Button("Quit Joules!") { NSApp.terminate(nil) }
      }
      .buttonStyle(.link)
      .font(.callout)
    }
    .padding(16)
    .frame(width: 320)
  }

  private var header: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(alignment: .firstTextBaseline) {
        Text(Format.headline(s)).font(.system(size: 26, weight: .semibold, design: .rounded))
        Spacer()
        if s.hasBattery {
          Text("\(s.percent)%").font(.system(size: 20, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
        }
      }
      .monospacedDigit()
      Text(Format.status(s)).font(.callout).foregroundStyle(.secondary)
    }
  }

  private var barColor: Color {
    if !s.onAC && s.percent <= alertCritical { return .red }
    if !s.onAC && s.percent <= alertLow { return .orange }
    return .green
  }

  /// Ten cells, like the ThinkPad Power Manager gauge.
  private var bar: some View {
    HStack(spacing: 3) {
      ForEach(0..<10, id: \.self) { i in
        let part = Double(s.percent) / 10 - Double(i)
        RoundedRectangle(cornerRadius: 2)
          .fill(barColor.opacity(part >= 1 ? 1 : part > 0 ? 0.3 + 0.7 * part : 0.12))
          .frame(height: 10)
      }
    }
  }

  private var details: some View {
    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 5) {
      row("Power", Format.power(s))
      if let w = s.adapterWatts { row("Adapter", "\(w) W" + (s.adapterName.map { " · \($0)" } ?? "")) }
      if let h = s.health, let full = s.fullMAh, let design = s.designMAh {
        row("Health", "\(Int((h * 100).rounded()))% · \(full) of \(design) mAh")
      }
      if let c = s.cycles { row("Cycles", "\(c)") }
      if let t = s.celsius { row("Temperature", String(format: "%.1f °C", t)) }
      if let v = s.volts { row("Voltage", String(format: "%.2f V", v)) }
      if let c = s.condition { row("Condition", c) }
    }
    .font(.callout)
  }

  private func row(_ label: String, _ value: String) -> some View {
    GridRow {
      Text(label).foregroundStyle(.secondary)
      Text(value).monospacedDigit()
    }
  }

  private var history: some View {
    let since = Date().addingTimeInterval(-Double(rangeHours) * 3600)
    let points = monitor.samples.filter { $0.t >= since }
    let watts = points.filter { $0.watts != nil }
    return VStack(alignment: .leading, spacing: 6) {
      HStack {
        Text("History").font(.callout).foregroundStyle(.secondary)
        Spacer()
        Picker("Range", selection: $rangeHours) {
          Text("1h").tag(1)
          Text("6h").tag(6)
          Text("24h").tag(24)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(width: 130)
      }
      if points.count < 2 {
        Text("Collecting: one point a minute.")
          .font(.caption).foregroundStyle(.secondary)
          .frame(maxWidth: .infinity, minHeight: 90)
      } else {
        Chart(points) { p in
          AreaMark(x: .value("Time", p.t), y: .value("Charge", p.pct))
            .foregroundStyle(Color.green.opacity(0.18))
          LineMark(x: .value("Time", p.t), y: .value("Charge", p.pct))
            .foregroundStyle(Color.green)
        }
        .chartYScale(domain: 0...100)
        .chartYAxis {
          AxisMarks(values: [0, 50, 100]) { v in
            AxisGridLine()
            AxisValueLabel { Text("\(v.as(Int.self) ?? 0)%") }
          }
        }
        .frame(height: 90)

        Chart {
          ForEach(watts) { p in
            LineMark(x: .value("Time", p.t), y: .value("Watts", p.watts ?? 0))
              .foregroundStyle(Color.orange)
          }
          RuleMark(y: .value("Zero", 0)).foregroundStyle(.secondary.opacity(0.4))
        }
        .chartYAxis {
          AxisMarks(values: .automatic(desiredCount: 3)) { v in
            AxisGridLine()
            AxisValueLabel { Text("\(v.as(Int.self) ?? 0) W") }
          }
        }
        .frame(height: 55)
      }
    }
  }

  private var settings: some View {
    VStack(alignment: .leading, spacing: 8) {
      Button("Set up the menu bar again…") { SetupWindow.shared.show() }
      Picker("Menu bar", selection: $display) {
        ForEach(Display.allCases) { Text($0.title).tag($0.rawValue) }
      }
      Picker("Time", selection: $timeStyle) {
        ForEach(TimeStyle.allCases) { Text($0.title).tag($0.rawValue) }
      }
      Toggle("Low battery alerts", isOn: $alertsOn)
        .onChange(of: alertsOn) { _, on in if on { Alerts.requestPermission() } }
      if alertsOn {
        Stepper("Low at \(alertLow)%", value: $alertLow, in: 5...50, step: 5)
        Stepper("Critical at \(alertCritical)%", value: $alertCritical, in: 1...30)
        Toggle("Alert when charging finishes", isOn: $alertFull)
      }
      Toggle("Open at login", isOn: Binding(
        get: { ui.openAtLogin },
        set: { on in
          if on { try? SMAppService.mainApp.register() } else { try? SMAppService.mainApp.unregister() }
          ui.openAtLogin = SMAppService.mainApp.status == .enabled
        }))
      Toggle("Check for updates on GitHub", isOn: $autoUpdate)
        .onChange(of: autoUpdate) { _, on in if on { updater.check(quiet: true) } }
      HStack {
        Text("Version \(updater.current)").foregroundStyle(.secondary)
        Button("Check now") { updater.check() }.buttonStyle(.link).disabled(updater.busy)
      }
      if let status = updater.status {
        Text(status).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      }
    }
    .font(.callout)
  }
}
