// Original flat artwork for the iOS apps. Run from Apple/: swift Artwork/draw.swift
import AppKit

var rng: UInt64 = 7
func rnd(_ a: Double, _ b: Double) -> Double {
  rng = rng &* 6364136223846793005 &+ 1442695040888963407
  return a + (b - a) * Double(rng >> 33) / Double(1 << 31)
}
func col(_ h: Int) -> CGColor {
  CGColor(srgbRed: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255, alpha: 1)
}
var c: CGContext!
func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Int, _ r: Double = 0) {
  c.setFillColor(col(color))
  c.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: min(r, w / 2), cornerHeight: min(r, h / 2), transform: nil))
  c.fillPath()
}
func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ color: Int, _ turn: Double = 0) {
  c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: turn)
  c.setFillColor(col(color)); c.fillEllipse(in: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2))
  c.restoreGState()
}
func poly(_ p: [(Double, Double)], _ color: Int) {
  c.setFillColor(col(color)); c.move(to: CGPoint(x: p[0].0, y: p[0].1))
  p.dropFirst().forEach { c.addLine(to: CGPoint(x: $0.0, y: $0.1)) }
  c.closePath(); c.fillPath()
}
func draw(_ name: String, _ w: Int, _ h: Int, _ body: (Double, Double) -> Void) {
  c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
  body(Double(w), Double(h))
  let data = NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .jpeg, properties: [.compressionFactor: 0.85])!
  try! data.write(to: URL(fileURLWithPath: "Artwork/images/\(name).jpg"))
}
func pile(_ w: Double, _ h: Double, _ step: Double, _ item: (Double, Double, Double) -> Void) {
  var y = h + step / 2
  var odd = false
  while y > -step { var x = odd ? 0.0 : step / 2
    while x < w + step { item(x + rnd(-8, 8), y + rnd(-8, 8), rnd(-0.6, 0.6)); x += step }
    y -= step * 0.8; odd.toggle() }
}
func wheel(_ x: Double, _ y: Double, _ r: Double) { oval(x, y, r, r, 0x23302c); oval(x, y, r * 0.45, r * 0.45, 0xc9d2ce) }
func road(_ w: Double, _ h: Double) {
  rect(0, 0, w, h, 0xbfe3ef); oval(w * 0.8, h * 0.8, 55, 55, 0xffc24b)
  poly([(0, h * 0.35), (w * 0.3, h * 0.66), (w * 0.62, h * 0.35)], 0x6f9c87)
  poly([(w * 0.35, h * 0.35), (w * 0.72, h * 0.6), (w, h * 0.42), (w, h * 0.35)], 0x4f8270)
  rect(0, h * 0.22, w, h * 0.14, 0x8cbb52); rect(0, 0, w, h * 0.22, 0x505a5e)
  var x = 30.0; while x < w { rect(x, h * 0.1, 60, 9, 0xf4d35e, 4); x += 120 }
}
func lorry(_ x: Double, _ y: Double, _ load: Double, _ cargo: Int, _ cab: Int) {
  rect(x, y + 30, load, load * 0.42, cargo, 14)
  rect(x + load + 14, y + 30, 150, 150, cab, 26); rect(x + load + 80, y + 108, 66, 52, 0xd9f1f7, 10)
  rect(x, y + 14, load + 164, 22, 0x2f3b38, 8)
  [x + 70, x + 170, x + load + 90].forEach { wheel($0, y + 14, 40) }
}

draw("turmeric", 800, 533) { w, h in
  rect(0, 0, w, h, 0x8a5a36)
  for i in 0..<9 { rect(0, Double(i) * 62, w, 4, 0x744a2b) }
  for (x, y, r, col) in [(200.0, 330.0, 140.0, 0xf2a900), (540, 370, 125, 0xd9621e), (430, 140, 150, 0xf6b51b)] {
    oval(x, y, r, r, 0xd7b07a); oval(x, y, r * 0.82, r * 0.82, col)
    for _ in 0..<140 { oval(x + rnd(-r, r) * 0.55, y + rnd(-r, r) * 0.55, 4, 4, rnd(0, 1) > 0.5 ? 0xffd45a : 0xb96a12) } }
}
draw("orange", 900, 1350) { w, h in
  rect(0, 0, w, h, 0xdfeee8); rect(0, 0, w, h * 0.3, 0xf6f1e7)
  for (x, y, r) in [(330.0, 560.0, 220.0), (640, 500, 190)] {
    oval(x, y, r, r, 0xf58a1f); oval(x - r * 0.3, y + r * 0.35, r * 0.22, r * 0.14, 0xffb45c, 0.7)
    oval(x, y + r - 14, 16, 12, 0x3d6b2f) }
  oval(250, 850, 150, 60, 0x2f7d46, -0.5); oval(470, 860, 130, 52, 0x3f9257, 0.6)
}
draw("pomegranate", 900, 600) { w, h in
  rect(0, 0, w, h, 0x2c2430)
  for (x, y, r) in [(250.0, 300.0, 170.0), (640, 360, 140)] {
    oval(x, y, r, r, 0xb3263a); poly([(x - 40, y + r - 12), (x - 48, y + r + 40), (x - 12, y + r + 8), (x, y + r + 46), (x + 14, y + r + 8), (x + 46, y + r + 38), (x + 40, y + r - 12)], 0x8d1c2e) }
  oval(250, 300, 135, 135, 0xf3d6b0)
  for _ in 0..<170 { let a = rnd(0, 6.28), d = rnd(0, 118); oval(250 + cos(a) * d, 300 + sin(a) * d, 12, 15, 0xc81f45, a) }
  for _ in 0..<45 { oval(rnd(430, 850), rnd(50, 170), 12, 16, 0xd12c4f, rnd(-1, 1)) }
}
draw("grove", 900, 600) { w, h in
  rect(0, 0, w, h, 0x7c1620)
  pile(w, h, 130) { x, y, t in
    c.saveGState(); c.translateBy(x: x, y: y); c.rotate(by: t)
    c.setFillColor(col(0xe4322f)); c.move(to: CGPoint(x: 0, y: -66))
    c.addCurve(to: CGPoint(x: 0, y: 40), control1: CGPoint(x: -96, y: -6), control2: CGPoint(x: -52, y: 70))
    c.addCurve(to: CGPoint(x: 0, y: -66), control1: CGPoint(x: 52, y: 70), control2: CGPoint(x: 96, y: -6)); c.fillPath()
    for i in 0..<12 { oval(Double(i % 4) * 22 - 33, Double(i / 4) * 24 - 26, 3, 5, 0xffd166) }
    for a in [-1.1, -0.35, 0.35, 1.1] { oval(sin(a) * 24, 42 + cos(a) * 6, 8, 24, 0x2f8f4e, -a) }
    c.restoreGState() }
}
draw("farm", 1200, 800) { w, h in
  rect(0, 0, w, h, 0x6f4a30)
  for (x, y, r) in [(260.0, 570.0, 210.0), (780, 600, 190), (300, 170, 180), (1010, 260, 230), (660, 200, 170)] {
    oval(x, y, r, r, 0xc99a5b); oval(x, y, r - 26, r - 26, 0x8a6137) }
  for _ in 0..<60 { let x = 260 + rnd(-130, 130), y = 570 + rnd(-130, 130), t = rnd(-1, 1); oval(x, y, 68, 20, 0xf07c22, t) }
  for _ in 0..<45 { let x = 780 + rnd(-115, 115), y = 600 + rnd(-115, 115), t = rnd(-3, 3); oval(x, y, 56, 26, 0x4f9a43, t); oval(x, y, 44, 6, 0x8ccb6a, t) }
  for _ in 0..<110 { oval(300 + rnd(-110, 110), 170 + rnd(-110, 110), 46, 9, 0xd7342c, rnd(-3, 3)) }
  for _ in 0..<55 { let x = 1010 + rnd(-150, 150), y = 260 + rnd(-150, 150); oval(x, y, 40, 40, 0xd63b34); oval(x - 12, y + 12, 9, 7, 0xf58a80) }
  for _ in 0..<50 { oval(660 + rnd(-100, 100), 200 + rnd(-100, 100), 40, 34, 0x8e4f8f, rnd(-1, 1)) }
}
draw("orchard", 1200, 800) { w, h in
  rect(0, 0, w, h, 0xbfe3ef); oval(960, 640, 80, 80, 0xffc24b)
  rect(0, 0, w, 470, 0x9a6b43)
  for i in -5...5 { let x = 600 + Double(i) * 330; poly([(600 + Double(i) * 30, 470), (600 + Double(i) * 30 + 14, 470), (x + 90, 0), (x - 90, 0)], 0x4f9a43) }
  for i in 0..<13 { let x = Double(i) * 100; rect(x + 8, 470, 9, 46, 0x6f4a30); oval(x + 12, 535, 52, 48, i % 2 == 0 ? 0x2f7d46 : 0x3f9257) }
}
draw("warehouse", 900, 600) { w, h in
  rect(0, 0, w, h, 0xdbe4e2); rect(0, 0, w, 120, 0x9aa8a5)
  for x in stride(from: 40.0, to: w, by: 210) { rect(x, 470, 130, 80, 0xd9f1f7, 8) }
  for row in 0..<3 { let y = 130 + Double(row) * 105
    rect(30, y, w - 60, 12, 0x3d5a80)
    var x = 46.0; while x < w - 130 { let bw = rnd(60, 110); rect(x, y + 12, bw, rnd(50, 84), rnd(0, 1) > 0.5 ? 0xc99a5b : 0xe0b877, 5); x += bw + 14 } }
  for x in stride(from: 30.0, to: w, by: 210) { rect(x, 110, 14, 340, 0x3d5a80) }
}
draw("truck", 900, 600) { w, h in road(w, h); lorry(130, 130, 430, 0x1f7a5a, 0xf58a1f) }
draw("minitruck", 900, 597) { w, h in road(w, h); lorry(220, 120, 280, 0xf6f1e7, 0x2a6fb0) }
draw("lcv", 900, 600) { w, h in
  road(w, h); lorry(170, 120, 360, 0x35413e, 0xd9443a)
  for (x, y) in [(200.0, 300.0), (290, 300), (380, 300), (245, 372), (335, 372), (450, 300)] { rect(x, y, 80, 66, 0xd7a86e, 5); rect(x + 33, y, 14, 66, 0xb9854a) }
}
// Profile pictures are deliberately not people's likenesses: a sprout badge in a different colour each.
for (name, w, h, bg) in [("arul", 240, 360, 0x157a32), ("buyer", 240, 360, 0xc2410c), ("kannan", 240, 160, 0x0f766e), ("muthu", 240, 360, 0x7c3aed), ("ramesh", 240, 360, 0x1d4ed8), ("selvam", 240, 360, 0xb45309)] {
  draw(name, w, h) { w, h in
    rect(0, 0, w, h, bg); let x = w / 2, y = h / 2
    oval(x, y, 62, 62, 0xfdf6e3); rect(x - 4, y - 34, 8, 44, bg, 4)
    oval(x - 20, y + 10, 24, 12, bg, -0.5); oval(x + 20, y + 20, 24, 12, bg, 0.5) }
}
