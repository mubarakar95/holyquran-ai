// Turns the pen strokes in qalam.txt into filled outlines, as JSON lines.
import CoreGraphics
import Foundation

// A reed pen: a flat nib held at an angle, thick one way and thin the other.
let thick = 2.1, thin = 1.2, tilt = -Double.pi / 4
let nib = CGAffineTransform(rotationAngle: tilt).scaledBy(x: 1, y: thin / thick)

func parse(_ text: String) -> [CGPath] {
  let spaced = text.replacingOccurrences(of: "([A-Z])", with: " $1 ", options: .regularExpression)
  let t = spaced.split(whereSeparator: { $0 == " " || $0 == "," }).map(String.init)
  var i = 0, command = "", out: [CGPath] = [], path = CGMutablePath()
  func n() -> Double { i += 1; return Double(t[i - 1])! }
  func flush() { if !path.isEmpty { out.append(path.copy()!); path = CGMutablePath() } }
  while i < t.count {
    if Double(t[i]) == nil { command = t[i]; i += 1 }
    switch command {
    case "M": flush(); path.move(to: CGPoint(x: n(), y: n())); command = "L"
    case "L": path.addLine(to: CGPoint(x: n(), y: n()))
    case "H": path.addLine(to: CGPoint(x: n(), y: path.currentPoint.y))
    case "V": path.addLine(to: CGPoint(x: path.currentPoint.x, y: n()))
    case "C":
      let a = CGPoint(x: n(), y: n()), b = CGPoint(x: n(), y: n()), c = CGPoint(x: n(), y: n())
      path.addCurve(to: c, control1: a, control2: b)
    case "Z": path.closeSubpath()
    case "O":
      flush(); let x = n(), y = n(), r = n()
      path.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)); flush()
    case "R":
      flush(); let r = CGRect(x: n(), y: n(), width: n(), height: n()), c = n()
      path.addRoundedRect(in: r, cornerWidth: c, cornerHeight: c); flush()
    case "A":
      flush(); let c = CGPoint(x: n(), y: n()), r = n(), a = n() * .pi / 180, b = n() * .pi / 180
      path.addArc(center: c, radius: r, startAngle: a, endAngle: b, clockwise: false); flush()
    case "S":
      flush(); let x = n(), y = n(), outer = n(), inner = n(), points = Int(n())
      for k in 0..<(points * 2) {
        let a = -Double.pi / 2 + Double(k) * .pi / Double(points), r = k % 2 == 0 ? outer : inner
        let p = CGPoint(x: x + cos(a) * r, y: y + sin(a) * r)
        k == 0 ? path.move(to: p) : path.addLine(to: p)
      }
      path.closeSubpath(); flush()
    default: fatalError("unknown command \(command)")
    }
  }
  flush()
  return out
}

func outline(_ paths: [CGPath]) -> CGPath {
  var whole: CGPath = CGMutablePath()
  for p in paths {
    var toPen = nib.inverted(), toPage = nib
    let inked = p.copy(using: &toPen)!
      .copy(strokingWithWidth: thick, lineCap: .round, lineJoin: .round, miterLimit: 4)
      .copy(using: &toPage)!
    whole = whole.union(inked, using: .winding)
  }
  return whole
}

/// Slightly round, as ink is.
func nuqta(_ x: Double, _ y: Double, _ r: Double) -> CGPath {
  let core = CGMutablePath(), s = r - 0.35
  core.addLines(between: [CGPoint(x: x, y: y - s * 1.12), CGPoint(x: x + s, y: y),
                          CGPoint(x: x, y: y + s * 1.12), CGPoint(x: x - s, y: y)])
  core.closeSubpath()
  return core.union(core.copy(strokingWithWidth: 0.7, lineCap: .round, lineJoin: .round, miterLimit: 4), using: .winding)
}

func json(_ path: CGPath) -> [[Any]] {
  var out: [[Any]] = []
  path.applyWithBlock { e in
    let p = e.pointee.points
    func at(_ k: Int) -> [Double] { [p[k].x, p[k].y] }
    switch e.pointee.type {
    case .moveToPoint: out.append(["M", at(0)])
    case .addLineToPoint: out.append(["L", at(0)])
    case .addQuadCurveToPoint: out.append(["Q", at(0), at(1)])
    case .addCurveToPoint: out.append(["C", at(0), at(1), at(2)])
    case .closeSubpath: out.append(["Z"])
    @unknown default: break
    }
  }
  return out
}

for line in try! String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8).split(separator: "\n") where !line.hasPrefix("#") {
  let part = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
  let strokes = outline(parse(part[1]))
  let m = part[2].split(separator: " ").map { Double($0)! }
  var dots: CGPath = CGMutablePath()
  for k in stride(from: 0, to: m.count, by: 3) { dots = dots.union(nuqta(m[k], m[k + 1], m[k + 2]), using: .winding) }
  let row: [String: Any] = ["name": part[0], "strokes": json(strokes), "dots": json(dots)]
  print(String(data: try! JSONSerialization.data(withJSONObject: row), encoding: .utf8)!)
}
