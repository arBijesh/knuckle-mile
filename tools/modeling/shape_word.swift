// Turns whole words into outlines with the letter shaping of macOS, so that Tamil letters stay joined the right way.
//   swift tools/modeling/shape_word.swift <font.ttf> <weight 100..900> <out.json> <word> [word ...]
// Heights are in ems. Each outline is a closed loop of points; inner loops are the holes.
import CoreText
import Foundation
let a = CommandLine.arguments
let data = NSData(contentsOfFile: a[1])!
let provider = CGDataProvider(data: data)!
let base = CTFontCreateWithGraphicsFont(CGFont(provider)!, 1000, nil, nil)
let heavy = CTFontDescriptorCreateWithAttributes([kCTFontVariationAttribute: [0x77676874 as NSNumber: NSNumber(value: Double(a[2])!)]] as CFDictionary)
let font = CTFontCreateCopyWithAttributes(base, 1000, nil, heavy)
var out: [String: Any] = [:]
for word in a[4...] {
	let line = CTLineCreateWithAttributedString(NSAttributedString(string: word, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]))
	var loops: [[[Double]]] = []
	var glyphs = 0
	for run in CTLineGetGlyphRuns(line) as! [CTRun] {
		let n = CTRunGetGlyphCount(run); glyphs += n
		var g = [CGGlyph](repeating: 0, count: n); var p = [CGPoint](repeating: .zero, count: n)
		CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &g); CTRunGetPositions(run, CFRange(location: 0, length: 0), &p)
		let used = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
		if g.contains(0) || CTFontCopyFamilyName(used) != CTFontCopyFamilyName(font) { print("MISSING letters in", word); exit(1) }
		for i in 0..<n {
			var t = CGAffineTransform(translationX: p[i].x, y: p[i].y)
			guard let path = CTFontCreatePathForGlyph(used, g[i], &t) else { continue }
			var loop: [[Double]] = []; var at = CGPoint.zero
			func add(_ q: CGPoint) { loop.append([Double(q.x) / 1000, Double(q.y) / 1000]); at = q }
			path.normalized(using: .winding).applyWithBlock { e in    // strokes that overlap become one shape
				let q = e.pointee.points
				switch e.pointee.type {
				case .moveToPoint: if loop.count > 2 { loops.append(loop) }; loop = []; add(q[0])
				case .addLineToPoint: add(q[0])
				case .addQuadCurveToPoint:
					let s = at, c = q[0], z = q[1]
					for k in 1...5 { let u = CGFloat(k) / 5, v = 1 - u; add(CGPoint(x: v * v * s.x + 2 * u * v * c.x + u * u * z.x, y: v * v * s.y + 2 * u * v * c.y + u * u * z.y)) }
				case .addCurveToPoint:
					let s = at, c = q[0], d = q[1], z = q[2]
					for k in 1...6 { let u = CGFloat(k) / 6, v = 1 - u; add(CGPoint(x: v * v * v * s.x + 3 * u * v * v * c.x + 3 * u * u * v * d.x + u * u * u * z.x, y: v * v * v * s.y + 3 * u * v * v * c.y + 3 * u * u * v * d.y + u * u * u * z.y)) }
				default: break
				}
			}
			if loop.count > 2 { loops.append(loop) }
		}
	}
	out[word] = loops; print(word, "glyphs", glyphs, "loops", loops.count)
}
try JSONSerialization.data(withJSONObject: out).write(to: URL(fileURLWithPath: a[3]))
