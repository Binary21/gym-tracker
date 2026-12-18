import SwiftUI

// Flat muscle close-ups, same 64x64 SVG paths as the web app.

private let muscles: [(Regex<Substring>, String, String)] = [
    (#/calf/#, "calves", "Calves"), (#/leg curl/#, "ham", "Hamstrings"), (#/leg ext|leg press/#, "quads", "Quads"),
    (#/back ext/#, "low", "Lower back"), (#/\blat\b|pulldown|\brow\b/#, "back", "Back / lats"),
    (#/rear delt/#, "rear", "Rear delts"), (#/tricep/#, "tri", "Triceps"), (#/curl|bicep/#, "bi", "Biceps"),
    (#/shoulder|delt|lateral raise/#, "sh", "Shoulders"), (#/chest|pec|fly|bench/#, "chest", "Chest"),
]

func muscle(_ name: String) -> (key: String, label: String) {
    let n = name.lowercased()
    return muscles.first { n.contains($0.0) }.map { ($0.1, $0.2) } ?? ("", "Full body")
}

/// (filled shape, detail lines)
private let art: [String: (String, String)] = [
    "bi": ("M32 8C48 22 48 42 32 56C16 42 16 22 32 8Z", "M32 14V50M25 22C23 32 25 42 28 48M39 22C41 32 39 42 36 48"),
    "tri": ("M32 6C50 14 52 40 40 56C36 46 34 42 32 40C30 42 28 46 24 56C12 40 14 14 32 6Z", "M32 12V40M24 20C22 30 24 40 26 48M40 20C42 30 40 40 38 48"),
    "sh": ("M6 46C6 20 24 8 44 12C58 16 60 36 54 52C46 46 40 40 38 36C28 38 16 42 6 46Z", "M14 40C16 28 24 20 34 16M26 40C28 30 34 24 42 20M42 34C46 30 50 26 52 22"),
    "rear": ("M10 18C26 6 50 10 56 28C58 44 46 54 30 54C16 52 8 36 10 18Z", "M14 24C26 28 40 28 52 22M12 34C26 38 40 38 54 32M16 44C28 46 40 46 50 42"),
    "chest": ("M6 12C30 6 54 14 60 30C56 50 30 58 6 52Z", "M6 12V52M10 22C26 20 42 22 54 24M10 32C28 32 44 32 58 32M10 42C26 44 40 46 52 44"),
    "back": ("M32 4L60 18C60 42 46 56 32 62C18 56 4 42 4 18Z", "M32 4V62M32 20L52 22M32 32L54 36M32 44L46 50M32 20L12 22M32 32L10 36M32 44L18 50"),
    "low": ("M22 6C14 20 14 44 22 58C28 44 28 20 22 6ZM42 6C50 20 50 44 42 58C36 44 36 20 42 6Z", "M32 4V60M20 18V46M44 18V46"),
    "quads": ("M20 4C46 4 52 30 42 50C38 58 28 58 24 50C14 30 12 8 20 4Z", "M30 8C30 24 30 38 32 50M22 12C20 26 24 40 27 48M40 12C44 26 40 40 38 48"),
    "ham": ("M20 4C46 4 52 30 42 54C38 60 28 60 24 54C14 30 12 8 20 4Z", "M32 6V54M24 14C22 28 25 42 27 52M40 14C42 28 39 42 37 52"),
    "calves": ("M32 4C50 10 54 28 42 40C40 50 36 58 32 60C28 58 24 50 22 40C10 28 14 10 32 4Z", "M32 8V40M24 16C22 26 25 34 28 38M40 16C42 26 39 34 36 38M32 40V60"),
    "def": ("M14 26H50V38H14Z M6 18H16V46H6Z M48 18H58V46H48Z", ""),
]

struct MuscleFig: View {
    let name: String

    var body: some View {
        let a = art[muscle(name).key] ?? art["def"]!
        let k = 52.0 / 64
        let shape = svgPath(a.0, k), lines = svgPath(a.1, k), dark = Color(hex: "#b8330d")
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 11).fill(Color(.tertiarySystemFill))
            RoundedRectangle(cornerRadius: 15).fill(Color.gray.opacity(0.25))
                .frame(width: 44 * k, height: 60 * k).offset(x: 10 * k, y: 2 * k)
            shape.fill(Color(hex: "#ff6b3d"))
            shape.stroke(dark, style: StrokeStyle(lineWidth: 1, lineJoin: .round))
            lines.stroke(dark.opacity(0.7), style: StrokeStyle(lineWidth: 1, lineCap: .round))
        }
        .frame(width: 52, height: 52)
    }
}

/// Tiny SVG path parser: absolute M L H V C Z, space-separated numbers.
func svgPath(_ d: String, _ k: CGFloat) -> Path {
    var p = Path()
    let cmds = d.indices.filter { d[$0].isLetter }
    for (i, at) in cmds.enumerated() {
        let end = i + 1 < cmds.count ? cmds[i + 1] : d.endIndex
        let v = d[d.index(after: at)..<end].split(separator: " ").compactMap { Double($0) }.map { CGFloat($0) * k }
        func pt(_ j: Int) -> CGPoint { CGPoint(x: v[j], y: v[j + 1]) }
        let cur = p.currentPoint ?? .zero
        switch d[at] {
        case "M": p.move(to: pt(0))
        case "L": p.addLine(to: pt(0))
        case "H": p.addLine(to: CGPoint(x: v[0], y: cur.y))
        case "V": p.addLine(to: CGPoint(x: cur.x, y: v[0]))
        case "C": p.addCurve(to: pt(4), control1: pt(0), control2: pt(2))
        default: p.closeSubpath()
        }
    }
    return p
}
