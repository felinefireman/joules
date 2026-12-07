// Draws the app icon and writes:
//   docs/icon.png             the icon at 1024 px
//   build/AppIcon.iconset/*   every size iconutil needs (scripts/art.sh turns it into the .icns)
// A dark tile, like the banner, with a battery whose charge is ThinkPad-style cells.
import AppKit

let green = NSColor(calibratedRed: 0.36, green: 0.84, blue: 0.45, alpha: 1)
let greenDeep = NSColor(calibratedRed: 0.20, green: 0.66, blue: 0.31, alpha: 1)

func drawIcon(_ s: CGFloat) {
  let u = s / 1024  // everything below is laid out on a 1024 grid

  // tile, with the soft shadow macOS icons sit on
  let tile = NSRect(x: 100 * u, y: 100 * u, width: 824 * u, height: 824 * u)
  let shape = NSBezierPath(roundedRect: tile, xRadius: 186 * u, yRadius: 186 * u)
  NSGraphicsContext.saveGraphicsState()
  let shadow = NSShadow()
  shadow.shadowColor = NSColor(white: 0, alpha: 0.35)
  shadow.shadowBlurRadius = 24 * u
  shadow.shadowOffset = NSSize(width: 0, height: -10 * u)
  shadow.set()
  NSColor.black.setFill()
  shape.fill()
  NSGraphicsContext.restoreGraphicsState()
  NSGradient(colors: [NSColor(calibratedWhite: 0.22, alpha: 1), NSColor(calibratedWhite: 0.08, alpha: 1)])!
    .draw(in: shape, angle: -90)
  NSColor(white: 1, alpha: 0.10).setStroke()
  let rim = NSBezierPath(roundedRect: tile.insetBy(dx: 2 * u, dy: 2 * u), xRadius: 184 * u, yRadius: 184 * u)
  rim.lineWidth = 4 * u
  rim.stroke()

  // battery outline and nub
  let body = NSRect(x: 214 * u, y: 352 * u, width: 548 * u, height: 320 * u)
  let outline = NSBezierPath(roundedRect: body, xRadius: 74 * u, yRadius: 74 * u)
  outline.lineWidth = 34 * u
  NSColor.white.setStroke()
  outline.stroke()
  NSColor.white.setFill()
  NSBezierPath(roundedRect: NSRect(x: body.maxX + 30 * u, y: body.midY - 62 * u, width: 40 * u, height: 124 * u),
               xRadius: 20 * u, yRadius: 20 * u).fill()

  // the charge: five cells, the last one half-lit
  let inner = body.insetBy(dx: 52 * u, dy: 52 * u)
  let cells = 5, gap: CGFloat = 20 * u
  let w = (inner.width - gap * CGFloat(cells - 1)) / CGFloat(cells)
  for i in 0..<cells {
    let r = NSRect(x: inner.minX + CGFloat(i) * (w + gap), y: inner.minY, width: w, height: inner.height)
    let cell = NSBezierPath(roundedRect: r, xRadius: 22 * u, yRadius: 22 * u)
    if i < cells - 1 {
      NSGradient(colors: [green, greenDeep])!.draw(in: cell, angle: -90)
    } else {
      green.withAlphaComponent(0.28).setFill()
      cell.fill()
    }
  }
}

func png(size: Int) -> Data {
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                             hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  drawIcon(CGFloat(size))
  NSGraphicsContext.restoreGraphicsState()
  return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
try fm.createDirectory(atPath: "docs", withIntermediateDirectories: true)
try png(size: 1024).write(to: URL(fileURLWithPath: "docs/icon.png"))
let set = "build/AppIcon.iconset"
try? fm.removeItem(atPath: set)
try fm.createDirectory(atPath: set, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
  try png(size: base).write(to: URL(fileURLWithPath: "\(set)/icon_\(base)x\(base).png"))
  try png(size: base * 2).write(to: URL(fileURLWithPath: "\(set)/icon_\(base)x\(base)@2x.png"))
}
print("wrote docs/icon.png, \(set)")
