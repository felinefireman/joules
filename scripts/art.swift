// Draws Joules!'s artwork as 1-bit pixel art, System 7 style, and writes:
//   docs/banner.png     the README header: a little Mac desktop with Joules! in the menu bar
//   docs/icon.png       the app icon at 1024 px
//   build/AppIcon.iconset/*   every size iconutil needs (scripts/art.sh turns it into the .icns)
// Run:  swift scripts/art.swift   (from the repo root)
import AppKit

// MARK: canvas

enum Ink: UInt8 { case clear = 0, black, white }

struct Canvas {
  let w: Int, h: Int
  var px: [Ink]
  init(_ w: Int, _ h: Int, fill: Ink = .clear) { self.w = w; self.h = h; px = Array(repeating: fill, count: w * h) }

  subscript(x: Int, y: Int) -> Ink {
    get { x >= 0 && y >= 0 && x < w && y < h ? px[y * w + x] : .clear }
    set { if x >= 0 && y >= 0 && x < w && y < h { px[y * w + x] = newValue } }
  }
  mutating func rect(_ x: Int, _ y: Int, _ rw: Int, _ rh: Int, _ ink: Ink) {
    for j in y..<(y + rh) { for i in x..<(x + rw) { self[i, j] = ink } }
  }
  mutating func frame(_ x: Int, _ y: Int, _ rw: Int, _ rh: Int) {
    rect(x, y, rw, 1, .black); rect(x, y + rh - 1, rw, 1, .black)
    rect(x, y, 1, rh, .black); rect(x + rw - 1, y, 1, rh, .black)
  }
  /// The classic 50% grey desktop pattern.
  mutating func dither(_ x: Int, _ y: Int, _ rw: Int, _ rh: Int) {
    for j in y..<(y + rh) { for i in x..<(x + rw) { self[i, j] = (i + j) % 2 == 0 ? .black : .white } }
  }
  /// Stamps a sprite; "#" is black, "." white, anything else leaves the pixel alone.
  /// xor: black pixels flip what is underneath (how the bolt shows on both the fill and the empty part).
  mutating func stamp(_ rows: [String], _ x: Int, _ y: Int, scale: Int = 1, xor: Bool = false) {
    for (j, row) in rows.enumerated() {
      for (i, c) in row.enumerated() {
        for sy in 0..<scale { for sx in 0..<scale {
          let (px, py) = (x + i * scale + sx, y + j * scale + sy)
          if xor { if c == "#" { self[px, py] = self[px, py] == .black ? .white : .black } }
          else if c == "#" { self[px, py] = .black } else if c == "." { self[px, py] = .white }
        } }
      }
    }
  }
}

// MARK: the battery

/// 30x16: rounded body, nub, black fill up to `level` (0...1), and a lightning bolt in the empty part.
func battery(level: Double, bolt: Bool) -> Canvas {
  var c = Canvas(30, 16)
  c.rect(1, 2, 25, 12, .white); c.rect(2, 1, 23, 14, .white)
  c.rect(2, 0, 23, 1, .black); c.rect(2, 15, 23, 1, .black)
  c.rect(0, 2, 1, 12, .black); c.rect(26, 2, 1, 12, .black)
  c[1, 1] = .black; c[25, 1] = .black; c[1, 14] = .black; c[25, 14] = .black
  c.rect(27, 5, 2, 6, .black); c.rect(29, 6, 1, 4, .black)
  c.rect(3, 3, max(1, Int((21 * level).rounded())), 10, .black)
  if bolt {
    c.stamp([
      ".....###",
      "....###.",
      "...###..",
      "..###...",
      ".#######",
      "#######.",
      "...###..",
      "..###...",
      ".###....",
      ".##.....",
    ], 15, 3)
  }
  return c
}

// MARK: Chicago-ish pixel font (5x7, drawn bold like Chicago by smearing one pixel right)

let glyphs: [Character: [String]] = [
  "J": ["..###", "...#.", "...#.", "...#.", "#..#.", "#..#.", ".##.."],
  "o": [".....", ".....", ".###.", "#...#", "#...#", "#...#", ".###."],
  "u": [".....", ".....", "#...#", "#...#", "#...#", "#..##", ".##.#"],
  "l": [".##..", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
  "e": [".....", ".....", ".###.", "#...#", "#####", "#....", ".###."],
  "s": [".....", ".....", ".####", "#....", ".###.", "....#", "####."],
  "f": ["..##.", ".#..#", ".#...", "###..", ".#...", ".#...", ".#..."],
  "t": [".#...", ".#...", "###..", ".#...", ".#...", ".#..#", "..##."],
  "!": ["..#..", "..#..", "..#..", "..#..", "..#..", ".....", "..#.."],
  "(": ["...#.", "..#..", ".#...", ".#...", ".#...", "..#..", "...#."],
  ")": [".#...", "..#..", "...#.", "...#.", "...#.", "..#..", ".#..."],
  ":": [".....", ".....", ".#...", ".....", ".....", ".#...", "....."],
  "0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
  "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
  "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
  "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
  " ": [".....", ".....", ".....", ".....", ".....", ".....", "....."],
]

func textWidth(_ s: String, scale: Int = 1) -> Int { s.count * 7 * scale - scale }

func text(_ c: inout Canvas, _ s: String, _ x: Int, _ y: Int, scale: Int = 1) {
  var cx = x
  for ch in s {
    guard let g = glyphs[ch] else { cx += 7 * scale; continue }
    let bold = g.map { row -> String in
      let a = Array(row)
      return String((0..<6).map { i in (i < 5 && a[i] == "#") || (i > 0 && a[i - 1] == "#") ? "#" : " " })
    }
    c.stamp(bold, cx, y, scale: scale)
    cx += 7 * scale
  }
}

// MARK: banner: a tiny Mac desktop with Joules! in the menu bar and its window open

func banner() -> Canvas {
  var c = Canvas(256, 104, fill: .white)
  c.dither(0, 12, 256, 92)
  // menu bar
  c.rect(0, 0, 256, 12, .white); c.rect(0, 12, 256, 1, .black)
  c.stamp([
    ".############.  ",
    "#............#  ",
    "#.#######....###",
    "#.#######....###",
    "#.#######....###",
    "#.#######....###",
    "#............#  ",
    ".############.  ",
  ], 192, 2)
  text(&c, "(2:41)", 212, 3)
  // rounded screen corners, like the old compact Macs
  for (x, y) in [(0, 0), (1, 0), (0, 1), (255, 0), (254, 0), (255, 1), (0, 103), (1, 103), (0, 102), (255, 103), (254, 103), (255, 102)] { c[x, y] = .black }

  // window with a 1 px drop shadow
  let (wx, wy, ww, wh) = (36, 26, 184, 66)
  c.rect(wx + 1, wy + 1, ww, wh, .black)
  c.rect(wx, wy, ww, wh, .white); c.frame(wx, wy, ww, wh)
  // title bar: stripes, close box, title
  for j in stride(from: wy + 3, to: wy + 11, by: 2) { c.rect(wx + 2, j, ww - 4, 1, .black) }
  c.rect(wx, wy + 12, ww, 1, .black)
  c.rect(wx + 8, wy + 2, 11, 9, .white); c.frame(wx + 9, wy + 3, 9, 7)
  let title = "Joules!", tw = textWidth(title)
  c.rect(wx + (ww - tw) / 2 - 5, wy + 2, tw + 10, 9, .white)
  text(&c, title, wx + (ww - tw) / 2, wy + 3)
  // content: the big battery and the time
  let big = battery(level: 0.43, bolt: true)
  c.stamp(big.rows(), wx + 14, wy + 27, scale: 2)
  text(&c, "2:41", wx + 92, wy + 24, scale: 3)
  text(&c, "to full", wx + 94, wy + 52)
  return c
}

extension Canvas {
  /// Back to sprite rows, so a canvas can be stamped into another one.
  func rows() -> [String] {
    (0..<h).map { y in String((0..<w).map { x in self[x, y] == .black ? "#" : self[x, y] == .white ? "." : " " }) }
  }
}

// MARK: icon: the battery on a Platinum-grey tile

func iconImage(size: Int) -> NSImage {
  NSImage(size: NSSize(width: size, height: size), flipped: true) { r in
    let s = CGFloat(size)
    let tile = NSRect(x: s * 0.1, y: s * 0.1, width: s * 0.8, height: s * 0.8)
    let path = NSBezierPath(roundedRect: tile, xRadius: s * 0.18, yRadius: s * 0.18)
    NSColor(calibratedRed: 0.87, green: 0.86, blue: 0.83, alpha: 1).setFill(); path.fill()
    NSColor.black.setStroke(); path.lineWidth = max(1, s * 0.012); path.stroke()
    let b = battery(level: 0.43, bolt: true)
    let cell = floor(s * 0.62 / CGFloat(b.w))
    let ox = (s - cell * CGFloat(b.w)) / 2, oy = (s - cell * CGFloat(b.h)) / 2
    for y in 0..<b.h { for x in 0..<b.w where b[x, y] != .clear {
      (b[x, y] == .black ? NSColor.black : NSColor.white).setFill()
      NSRect(x: ox + CGFloat(x) * cell, y: oy + CGFloat(y) * cell, width: cell, height: cell).fill()
    } }
    return true
  }
}

// MARK: output

func png(_ c: Canvas, scale: Int) -> Data {
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: c.w * scale, pixelsHigh: c.h * scale, bitsPerSample: 8,
                             samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  for y in 0..<(c.h * scale) { for x in 0..<(c.w * scale) {
    let ink = c[x / scale, y / scale]
    let v: CGFloat = ink == .black ? 0 : 1
    rep.setColor(NSColor(deviceRed: v, green: v, blue: v, alpha: ink == .clear ? 0 : 1), atX: x, y: y)
  } }
  return rep.representation(using: .png, properties: [:])!
}

func png(_ img: NSImage, size: Int) -> Data {
  let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
                             hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
  NSGraphicsContext.saveGraphicsState()
  NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
  NSGraphicsContext.current?.imageInterpolation = .none
  img.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
  NSGraphicsContext.restoreGraphicsState()
  return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
try fm.createDirectory(atPath: "docs", withIntermediateDirectories: true)
try png(banner(), scale: 4).write(to: URL(fileURLWithPath: "docs/banner.png"))
try png(iconImage(size: 1024), size: 1024).write(to: URL(fileURLWithPath: "docs/icon.png"))
let set = "build/AppIcon.iconset"
try? fm.removeItem(atPath: set)
try fm.createDirectory(atPath: set, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
  try png(iconImage(size: base), size: base).write(to: URL(fileURLWithPath: "\(set)/icon_\(base)x\(base).png"))
  try png(iconImage(size: base * 2), size: base * 2).write(to: URL(fileURLWithPath: "\(set)/icon_\(base)x\(base)@2x.png"))
}
print("wrote docs/banner.png, docs/icon.png, \(set)")
