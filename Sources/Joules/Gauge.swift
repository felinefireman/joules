import AppKit

/// The ThinkPad-style gauge: an outlined battery with a fill level, a bolt while charging and
/// a plug while plugged in but not charging. A template image (follows the menu bar's color)
/// except when low, where the fill turns red.
enum Gauge {
  static func image(percent: Int, charging: Bool, plugged: Bool, low: Bool) -> NSImage {
    let img = NSImage(size: NSSize(width: 26, height: 13), flipped: false) { _ in
      let ink: NSColor = low ? .labelColor : .black
      let body = NSRect(x: 0.75, y: 0.75, width: 22, height: 11.5)

      ink.withAlphaComponent(0.5).setStroke()
      let outline = NSBezierPath(roundedRect: body, xRadius: 3.2, yRadius: 3.2)
      outline.lineWidth = 1
      outline.stroke()
      ink.withAlphaComponent(0.5).setFill()
      NSBezierPath(roundedRect: NSRect(x: 23.6, y: 4.5, width: 1.8, height: 4), xRadius: 0.9, yRadius: 0.9).fill()

      let inner = body.insetBy(dx: 2, dy: 2)
      let level = CGFloat(min(max(percent, 0), 100)) / 100
      let width = percent > 0 ? max(1.5, inner.width * level) : 0
      (low ? NSColor.systemRed : .black).setFill()
      NSBezierPath(roundedRect: NSRect(x: inner.minX, y: inner.minY, width: width, height: inner.height),
                   xRadius: 1.5, yRadius: 1.5).fill()

      if charging || plugged {
        // XOR knocks the mark out of the fill and draws it solid over the empty part.
        NSGraphicsContext.current?.compositingOperation = .xor
        ink.setFill()
        (charging ? bolt(in: body) : plug(in: body)).fill()
      }
      return true
    }
    img.isTemplate = !low
    return img
  }

  private static func bolt(in r: NSRect) -> NSBezierPath {
    let points: [(CGFloat, CGFloat)] = [(1.4, 4.6), (-3.2, -0.7), (-0.2, -0.7), (-1.4, -4.6), (3.2, 0.7), (0.2, 0.7)]
    let p = NSBezierPath()
    for (i, (x, y)) in points.enumerated() {
      let pt = NSPoint(x: r.midX + x, y: r.midY + y)
      if i == 0 { p.move(to: pt) } else { p.line(to: pt) }
    }
    p.close()
    return p
  }

  private static func plug(in r: NSRect) -> NSBezierPath {
    let cx = r.midX, cy = r.midY
    let p = NSBezierPath(roundedRect: NSRect(x: cx - 3, y: cy - 2.5, width: 4.5, height: 5), xRadius: 1, yRadius: 1)
    p.append(NSBezierPath(rect: NSRect(x: cx + 1.5, y: cy + 0.8, width: 2.5, height: 1)))
    p.append(NSBezierPath(rect: NSRect(x: cx + 1.5, y: cy - 1.8, width: 2.5, height: 1)))
    p.append(NSBezierPath(rect: NSRect(x: cx - 5.5, y: cy - 0.5, width: 2.5, height: 1)))
    return p
  }
}
