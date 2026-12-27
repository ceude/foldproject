// A stand-in for SwiftUI on Linux. It knows only what this app uses, checks the types as Xcode would,
// lays the views out by SwiftUI's rules and draws them as SVG. For looking at the screens without a Mac.
@_exported import Foundation
@_exported import Observation

public enum Axis: Sendable { case horizontal, vertical
    public struct Set: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }
        public static let horizontal = Set(rawValue: 1), vertical = Set(rawValue: 2) } }
public enum Edge: Sendable { case top, leading, bottom, trailing
    public struct Set: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }
        public static let top = Set(rawValue: 1), leading = Set(rawValue: 2), bottom = Set(rawValue: 4), trailing = Set(rawValue: 8)
        public static let horizontal: Set = [.leading, .trailing], vertical: Set = [.top, .bottom], all: Set = [.horizontal, .vertical] } }
public enum VerticalEdge: Sendable { case top, bottom }
public struct EdgeInsets: Sendable { public var top, leading, bottom, trailing: CGFloat
    public init(top: CGFloat, leading: CGFloat, bottom: CGFloat, trailing: CGFloat) { self.top = top; self.leading = leading; self.bottom = bottom; self.trailing = trailing }
    public init() { self.init(top: 0, leading: 0, bottom: 0, trailing: 0) } }
public enum HorizontalAlignment: Sendable { case leading, center, trailing; var k: CGFloat { switch self { case .leading: 0; case .center: 0.5; case .trailing: 1 } } }
public enum VerticalAlignment: Sendable { case top, center, bottom, firstTextBaseline, lastTextBaseline; var k: CGFloat { switch self { case .top: 0; case .bottom: 1; default: 0.5 } } }
public struct Alignment: Sendable { public var horizontal: HorizontalAlignment, vertical: VerticalAlignment
    public init(horizontal: HorizontalAlignment, vertical: VerticalAlignment) { self.horizontal = horizontal; self.vertical = vertical }
    public static let center = Alignment(horizontal: .center, vertical: .center), top = Alignment(horizontal: .center, vertical: .top), bottom = Alignment(horizontal: .center, vertical: .bottom)
    public static let leading = Alignment(horizontal: .leading, vertical: .center), trailing = Alignment(horizontal: .trailing, vertical: .center)
    public static let topLeading = Alignment(horizontal: .leading, vertical: .top), topTrailing = Alignment(horizontal: .trailing, vertical: .top)
    public static let bottomLeading = Alignment(horizontal: .leading, vertical: .bottom), bottomTrailing = Alignment(horizontal: .trailing, vertical: .bottom) }
public enum TextAlignment: Sendable { case leading, center, trailing }
public struct UnitPoint: Sendable { public var x, y: CGFloat; public init(x: CGFloat, y: CGFloat) { self.x = x; self.y = y }
    public static let top = UnitPoint(x: 0.5, y: 0), bottom = UnitPoint(x: 0.5, y: 1), leading = UnitPoint(x: 0, y: 0.5), trailing = UnitPoint(x: 1, y: 0.5), center = UnitPoint(x: 0.5, y: 0.5)
    public static let topLeading = UnitPoint(x: 0, y: 0), topTrailing = UnitPoint(x: 1, y: 0), bottomLeading = UnitPoint(x: 0, y: 1), bottomTrailing = UnitPoint(x: 1, y: 1) }
public struct Angle: Sendable { public var degrees: Double; public static func degrees(_ d: Double) -> Angle { Angle(degrees: d) }; public static func radians(_ r: Double) -> Angle { Angle(degrees: r * 180 / .pi) }
    public init(degrees: Double) { self.degrees = degrees }; public static let zero = Angle(degrees: 0) }
public enum ColorScheme: Sendable { case light, dark }
public enum UserInterfaceSizeClass: Sendable { case compact, regular }
public enum DynamicTypeSize: Int, Comparable, Sendable { case large, xLarge, xxLarge, xxxLarge, accessibility1, accessibility2, accessibility3
    public static func < (a: Self, b: Self) -> Bool { a.rawValue < b.rawValue }; public var isAccessibilitySize: Bool { self >= .accessibility1 } }
public struct ProposedViewSize: Sendable { public var width: CGFloat?, height: CGFloat?; public init(width: CGFloat?, height: CGFloat?) { self.width = width; self.height = height }; public init(_ s: CGSize) { self.init(width: s.width, height: s.height) } }

// MARK: styles

public protocol ShapeStyle: Sendable { var paint: Paint { get } }
public enum Paint: Sendable { case color(Color), linear([Gradient.Stop], UnitPoint, UnitPoint), radial([Gradient.Stop], UnitPoint, CGFloat), current(Double), tint }
public struct Color: ShapeStyle, Hashable, Sendable {
    public var r: Double, g: Double, b: Double, a: Double
    public init(red: Double, green: Double, blue: Double, opacity: Double = 1) { r = red; g = green; b = blue; a = opacity }
    public init(white: Double, opacity: Double = 1) { self.init(red: white, green: white, blue: white, opacity: opacity) }
    public func opacity(_ o: Double) -> Color { var c = self; c.a *= o; return c }
    public static let white = Color(white: 1), black = Color(white: 0), clear = Color(white: 0, opacity: 0), primary = Color(white: 0), secondary = Color(white: 0, opacity: 0.6), red = Color(red: 1, green: 0.23, blue: 0.19)
    public var paint: Paint { .color(self) }
    var css: String { "rgb(\(Int((r * 255).rounded())),\(Int((g * 255).rounded())),\(Int((b * 255).rounded())))" }
}
public struct Gradient: Sendable { public struct Stop: Sendable { public var color: Color, location: CGFloat; public init(color: Color, location: CGFloat) { self.color = color; self.location = location } }
    public var stops: [Stop]; public init(colors: [Color]) { stops = colors.enumerated().map { Stop(color: $1, location: CGFloat($0) / CGFloat(max(1, colors.count - 1))) } }; public init(stops: [Stop]) { self.stops = stops } }
public struct LinearGradient: ShapeStyle { let s: [Gradient.Stop], a: UnitPoint, b: UnitPoint
    public init(colors: [Color], startPoint: UnitPoint, endPoint: UnitPoint) { s = Gradient(colors: colors).stops; a = startPoint; b = endPoint }
    public init(stops: [Gradient.Stop], startPoint: UnitPoint, endPoint: UnitPoint) { s = stops; a = startPoint; b = endPoint }
    public var paint: Paint { .linear(s, a, b) } }
public struct RadialGradient: ShapeStyle { let s: [Gradient.Stop], c: UnitPoint, r: CGFloat
    public init(colors: [Color], center: UnitPoint, startRadius: CGFloat, endRadius: CGFloat) { s = Gradient(colors: colors).stops; c = center; r = endRadius }
    public var paint: Paint { .radial(s, c, r) } }
public struct HierarchicalShapeStyle: ShapeStyle { let o: Double; public var paint: Paint { .current(o) } }
public struct TintShapeStyle: ShapeStyle { public init() {}; public var paint: Paint { .tint } }
extension ShapeStyle where Self == HierarchicalShapeStyle { public static var primary: Self { .init(o: 1) }; public static var secondary: Self { .init(o: 0.6) }; public static var tertiary: Self { .init(o: 0.35) } }
extension ShapeStyle where Self == Color { public static var white: Color { Color(white: 1) }; public static var black: Color { Color(white: 0) }; public static var clear: Color { Color(white: 0, opacity: 0) } }
extension ShapeStyle where Self == TintShapeStyle { public static var tint: Self { .init() } }

public struct StrokeStyle: Sendable { public var lineWidth: CGFloat, lineCap: CGLineCap, lineJoin: CGLineJoin, dash: [CGFloat], dashPhase: CGFloat
    public init(lineWidth: CGFloat = 1, lineCap: CGLineCap = .butt, lineJoin: CGLineJoin = .miter, miterLimit: CGFloat = 10, dash: [CGFloat] = [], dashPhase: CGFloat = 0) { self.lineWidth = lineWidth; self.lineCap = lineCap; self.lineJoin = lineJoin; self.dash = dash; self.dashPhase = dashPhase } }
public enum CGLineCap: String, Sendable { case butt, round, square }
public enum CGLineJoin: String, Sendable { case miter, round, bevel }
public struct FillStyle: Sendable { var eo: Bool; public init(eoFill: Bool = false, antialiased: Bool = true) { eo = eoFill } }

public struct Font: Sendable, Hashable {
    public enum Weight: Int, Sendable { case ultraLight = 200, thin = 100, light = 300, regular = 400, medium = 500, semibold = 600, bold = 700, heavy = 800, black = 900 }
    public enum Design: Sendable { case `default`, rounded, serif, monospaced }
    public enum TextStyle: Sendable { case largeTitle, title, title2, title3, headline, subheadline, body, callout, footnote, caption, caption2 }
    var name: String?, size: CGFloat, w: Weight, mono: Bool
    init(name: String?, size: CGFloat, w: Weight, mono: Bool = false) { self.name = name; self.size = size; self.w = w; self.mono = mono }
    public static func custom(_ n: String, size: CGFloat, relativeTo: TextStyle = .body) -> Font { Font(name: n, size: size, w: .regular) }
    public static func custom(_ n: String, fixedSize: CGFloat) -> Font { Font(name: n, size: fixedSize, w: .regular) }
    public static func system(size: CGFloat, weight: Weight = .regular, design: Design = .default) -> Font { Font(name: nil, size: size, w: weight) }
    public static func system(_ s: TextStyle, design: Design? = nil, weight: Weight? = nil) -> Font { var f = style(s); if let weight { f.w = weight }; return f }
    static func style(_ s: TextStyle) -> Font {
        let (z, w): (CGFloat, Weight) = switch s { case .largeTitle: (34, .regular); case .title: (28, .regular); case .title2: (22, .regular); case .title3: (20, .regular); case .headline: (17, .semibold); case .subheadline: (15, .regular); case .body: (17, .regular); case .callout: (16, .regular); case .footnote: (13, .regular); case .caption: (12, .regular); case .caption2: (11, .regular) }
        return Font(name: nil, size: z, w: w)
    }
    public static let largeTitle = style(.largeTitle), title = style(.title), title2 = style(.title2), title3 = style(.title3), headline = style(.headline), subheadline = style(.subheadline), body = style(.body), callout = style(.callout), footnote = style(.footnote), caption = style(.caption), caption2 = style(.caption2)
    public func weight(_ w: Weight) -> Font { var f = self; f.w = w; return f }
    public func bold() -> Font { weight(.bold) }
    public func monospacedDigit() -> Font { var f = self; f.mono = true; return f }
}

public struct Animation: Sendable { public static func timingCurve(_ a: Double, _ b: Double, _ c: Double, _ d: Double, duration: Double = 0.35) -> Animation { .easeInOut(duration: duration) };
    public static func spring(_ s: Spring) -> Animation { .init() }; public static func spring(response: Double = 0.5, dampingFraction: Double = 0.8, blendDuration: Double = 0) -> Animation { Animation() }
    public static func easeInOut(duration: Double) -> Animation { Animation() }; public static func easeOut(duration: Double) -> Animation { Animation() }; public static func linear(duration: Double) -> Animation { Animation() }
    public static let `default` = Animation(), snappy = Animation(), smooth = Animation(), easeInOut = Animation(), easeOut = Animation()
    public func delay(_ d: Double) -> Animation { self } }
@discardableResult public func withAnimation<R>(_ a: Animation? = .default, _ f: () throws -> R) rethrows -> R { try f() }

// MARK: paths

public struct Path: Shape, Equatable {
    public func path(in r: CGRect) -> Path { self }
    enum E: Sendable, Equatable { case m(CGPoint), l(CGPoint), c(CGPoint, CGPoint, CGPoint), q(CGPoint, CGPoint), z }
    var e: [E] = []
    public init() {}
    public init(_ f: (inout Path) -> Void) { f(&self) }
    public init(_ r: CGRect) { addRect(r) }
    public init(ellipseIn r: CGRect) { addEllipse(in: r) }
    public init(roundedRect r: CGRect, cornerRadius k: CGFloat, style: RoundedCornerStyle = .continuous) { addRoundedRect(in: r, cornerSize: CGSize(width: k, height: k)) }
    public mutating func move(to p: CGPoint) { e.append(.m(p)) }
    public mutating func addLine(to p: CGPoint) { e.append(.l(p)) }
    public mutating func addLines(_ p: [CGPoint]) { guard let a = p.first else { return }; e.append(.m(a)); e += p.dropFirst().map { .l($0) } }
    public mutating func addCurve(to p: CGPoint, control1: CGPoint, control2: CGPoint) { e.append(.c(control1, control2, p)) }
    public mutating func addQuadCurve(to p: CGPoint, control: CGPoint) { e.append(.q(control, p)) }
    public mutating func closeSubpath() { e.append(.z) }
    public mutating func addPath(_ p: Path) { e += p.e }
    public mutating func addRect(_ r: CGRect) { addLines([CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY), CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY)]); closeSubpath() }
    public mutating func addEllipse(in r: CGRect) { corners(r, [r.width / 2, r.width / 2, r.width / 2, r.width / 2], ry: r.height / 2) }
    public mutating func addRoundedRect(in r: CGRect, cornerSize s: CGSize, style: RoundedCornerStyle = .continuous) { let k = min(s.width, min(r.width, r.height) / 2); corners(r, [k, k, k, k], ry: nil) }
    public mutating func addArc(center: CGPoint, radius: CGFloat, startAngle: Angle, endAngle: Angle, clockwise: Bool) {
        var a = startAngle.degrees, b = endAngle.degrees; if !clockwise { while b < a { b += 360 } } else { while b > a { b -= 360 } }
        if abs(b - a) < 1e-9 { return }; a *= .pi / 180; b *= .pi / 180
        for i in 0...40 { let t = a + (b - a) * Double(i) / 40, p = CGPoint(x: center.x + radius * cos(t), y: center.y + radius * sin(t)); if i == 0 && e.isEmpty { move(to: p) } else { addLine(to: p) } } }
    /// tl, tr, br, bl
    mutating func corners(_ r: CGRect, _ k: [CGFloat], ry: CGFloat?) {
        let c: CGFloat = 0.5523; func y(_ i: Int) -> CGFloat { ry ?? k[i] }
        move(to: CGPoint(x: r.minX + k[0], y: r.minY)); addLine(to: CGPoint(x: r.maxX - k[1], y: r.minY))
        addCurve(to: CGPoint(x: r.maxX, y: r.minY + y(1)), control1: CGPoint(x: r.maxX - k[1] * (1 - c), y: r.minY), control2: CGPoint(x: r.maxX, y: r.minY + y(1) * (1 - c)))
        addLine(to: CGPoint(x: r.maxX, y: r.maxY - y(2)))
        addCurve(to: CGPoint(x: r.maxX - k[2], y: r.maxY), control1: CGPoint(x: r.maxX, y: r.maxY - y(2) * (1 - c)), control2: CGPoint(x: r.maxX - k[2] * (1 - c), y: r.maxY))
        addLine(to: CGPoint(x: r.minX + k[3], y: r.maxY))
        addCurve(to: CGPoint(x: r.minX, y: r.maxY - y(3)), control1: CGPoint(x: r.minX + k[3] * (1 - c), y: r.maxY), control2: CGPoint(x: r.minX, y: r.maxY - y(3) * (1 - c)))
        addLine(to: CGPoint(x: r.minX, y: r.minY + y(0)))
        addCurve(to: CGPoint(x: r.minX + k[0], y: r.minY), control1: CGPoint(x: r.minX, y: r.minY + y(0) * (1 - c)), control2: CGPoint(x: r.minX + k[0] * (1 - c), y: r.minY)); closeSubpath()
    }
    func moved(_ o: CGPoint) -> Path { func f(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + o.x, y: p.y + o.y) }; var q = Path(); q.e = e.map { switch $0 { case .m(let a): .m(f(a)); case .l(let a): .l(f(a)); case .c(let a, let b, let c): .c(f(a), f(b), f(c)); case .q(let a, let b): .q(f(a), f(b)); case .z: .z } }; return q }
    var d: String {
        func p(_ v: CGPoint) -> String { "\(num(v.x)) \(num(v.y))" }
        return e.map { switch $0 { case .m(let a): "M" + p(a); case .l(let a): "L" + p(a); case .c(let a, let b, let c): "C\(p(a)) \(p(b)) \(p(c))"; case .q(let a, let b): "Q\(p(a)) \(p(b))"; case .z: "Z" } }.joined()
    }
}
func num(_ v: CGFloat) -> String { let r = (Double(v) * 100).rounded() / 100; return r == r.rounded() && abs(r) < 1e9 ? "\(Int(r))" : (r.isFinite ? "\(r)" : "0") }
public enum RoundedCornerStyle: Sendable { case circular, continuous }

public struct Spring: Sendable { public init(response: Double, dampingRatio: Double) {} }
