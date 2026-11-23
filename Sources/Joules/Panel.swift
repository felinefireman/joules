import AppKit
import SwiftUI

/// The popover: time, a segmented ThinkPad-style bar and the battery's details.
struct Panel: View {
  @EnvironmentObject var monitor: Monitor

  private var s: Snapshot { monitor.now }

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      header
      if s.hasBattery {
        bar
        Divider()
        details
      }
      Divider()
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
    if !s.onAC && s.percent <= 10 { return .red }
    if !s.onAC && s.percent <= 20 { return .orange }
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
}
