// Draws docs/banner.png, the README header, using the app's own gauge (Sources/Joules/Gauge.swift).
// Built and run by scripts/art.sh.
import AppKit

let W: CGFloat = 1280, H: CGFloat = 440, scale: CGFloat = 2

func font(_ size: CGFloat, _ weight: NSFont.Weight, rounded: Bool = false, mono: Bool = false) -> NSFont {
  if mono { return .monospacedDigitSystemFont(ofSize: size, weight: weight) }
  let f = NSFont.systemFont(ofSize: size, weight: weight)
  guard rounded, let d = f.fontDescriptor.withDesign(.rounded) else { return f }
  return NSFont(descriptor: d, size: size) ?? f
}

func text(_ s: String, _ f: NSFont, _ color: NSColor, at p: NSPoint, kern: CGFloat = 0) {
  NSAttributedString(string: s, attributes: [.font: f, .foregroundColor: color, .kern: kern]).draw(at: p)
}

func size(_ s: String, _ f: NSFont, kern: CGFloat = 0) -> NSSize {
  NSAttributedString(string: s, attributes: [.font: f, .kern: kern]).size()
}

/// The menu bar gauge is a template image (black on clear); tint it for the dark banner.
func tinted(_ img: NSImage, _ color: NSColor) -> NSImage {
  NSImage(size: img.size, flipped: false) { r in
    img.draw(in: r)
    color.set()
    r.fill(using: .sourceAtop)
    return true
  }
}

let white = NSColor.white
let dim = NSColor(white: 1, alpha: 0.55)
let faint = NSColor(white: 1, alpha: 0.32)
let green = NSColor(calibratedRed: 0.33, green: 0.80, blue: 0.42, alpha: 1)

func draw() {
  // background
  NSGradient(colors: [NSColor(calibratedWhite: 0.075, alpha: 1), NSColor(calibratedWhite: 0.14, alpha: 1)])!
    .draw(in: NSRect(x: 0, y: 0, width: W, height: H), angle: 90)

  // left: name and what it is
  let x0: CGFloat = 84
  text("Joules!", font(104, .heavy, rounded: true), white, at: NSPoint(x: x0 - 4, y: 222), kern: -2)
  text("Mac OS X's battery time", font(30, .semibold), white, at: NSPoint(x: x0, y: 168))
  text("meets the ThinkPad power gauge.", font(30, .semibold), dim, at: NSPoint(x: x0, y: 130))
  text("A menu bar battery meter for macOS", font(19, .regular), faint, at: NSPoint(x: x0, y: 82))

  // right, top: the menu bar readout
  let x1: CGFloat = 742, cardW: CGFloat = 454
  let bar = NSRect(x: x1, y: 262, width: cardW, height: 68)
  NSColor(white: 1, alpha: 0.10).setFill()
  NSBezierPath(roundedRect: bar, xRadius: 14, yRadius: 14).fill()
  let gauge = tinted(Gauge.image(percent: 72, charging: false, plugged: false, low: false), white)
  let gSize = NSSize(width: gauge.size.width * 2.3, height: gauge.size.height * 2.3)
  gauge.draw(in: NSRect(x: x1 + 28, y: bar.midY - gSize.height / 2, width: gSize.width, height: gSize.height))
  let readout = "72%  (2:41)"
  let rf = font(32, .medium, mono: true)
  text(readout, rf, white, at: NSPoint(x: x1 + 28 + gSize.width + 18, y: bar.midY - size(readout, rf).height / 2))
  let clock = "Tue 9:41"
  let cf = font(24, .regular)
  text(clock, cf, dim, at: NSPoint(x: bar.maxX - 26 - size(clock, cf).width, y: bar.midY - size(clock, cf).height / 2))

  // right, bottom: the gauge and the numbers, like ThinkPad's Power Manager
  let card = NSRect(x: x1, y: 76, width: cardW, height: 168)
  NSColor(white: 1, alpha: 0.06).setFill()
  NSBezierPath(roundedRect: card, xRadius: 14, yRadius: 14).fill()
  let cells = 10, gap: CGFloat = 7
  let cellW = (cardW - 56 - gap * CGFloat(cells - 1)) / CGFloat(cells)
  for i in 0..<cells {
    let part = 7.2 - Double(i)
    let a: CGFloat = part >= 1 ? 1 : part > 0 ? 0.3 + 0.7 * CGFloat(part) : 0.13
    green.withAlphaComponent(a).setFill()
    NSBezierPath(roundedRect: NSRect(x: x1 + 28 + CGFloat(i) * (cellW + gap), y: 200, width: cellW, height: 22),
                 xRadius: 4, yRadius: 4).fill()
  }
  let rows = [("Power", "11.4 W from the battery"), ("Health", "82%  ·  4968 of 6075 mAh"), ("Cycles", "301")]
  for (i, (k, v)) in rows.enumerated() {
    let y = 156 - CGFloat(i) * 30
    text(k, font(19, .regular), dim, at: NSPoint(x: x1 + 28, y: y))
    text(v, font(19, .medium, mono: true), white, at: NSPoint(x: x1 + 124, y: y))
  }
}

@main enum Banner {
  static func main() {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W * scale), pixelsHigh: Int(H * scale), bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: W, height: H)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "docs/banner.png"))
    print("wrote docs/banner.png")
  }
}
