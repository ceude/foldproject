@MainActor @preconcurrency public protocol View { associatedtype Body: View; @ViewBuilder @MainActor @preconcurrency var body: Body { get } }
extension Never: View { public typealias Body = Never; public var body: Never { fatalError() } }
@MainActor protocol Prim { func nodes(_ e: EnvironmentValues) -> [Node] }
extension View where Body == Never { public var body: Never { fatalError() } }

@MainActor func build<V: View>(_ v: V, _ e: EnvironmentValues) -> [Node] {
    if let p = v as? Prim { return p.nodes(e) }
    let d = e.down(String(describing: V.self).prefix(while: { $0 != "<" }).description)
    link(v, d)
    return build(v.body, d)
}
@MainActor func link(_ v: Any, _ e: EnvironmentValues) { for c in Mirror(reflecting: v).children { (c.value as? Linked)?.link(e, e.path + "." + (c.label ?? "")) } }
@MainActor func one<V: View>(_ v: V, _ e: EnvironmentValues, _ s: String = "") -> Node { let n = build(v, s.isEmpty ? e : e.down(s)); return n.count == 1 ? n[0] : StackNode(n, .vertical, 8, .center, .center, e) }

// MARK: state

@MainActor protocol Linked { func link(_ e: EnvironmentValues, _ key: String) }
public protocol DynamicProperty {}
@MainActor public enum Memory { public static var cells: [String: AnyObject] = [:]; public static var ran: Set<String> = []; public static var todo: [() -> Void] = []; public static func forget() { cells = [:]; ran = []; todo = [] } }
final class Cell<V>: @unchecked Sendable { var v: V; init(_ v: V) { self.v = v } }
final class Ref<V>: @unchecked Sendable { var cell: Cell<V>; init(_ c: Cell<V>) { cell = c } }
@propertyWrapper public struct State<V>: DynamicProperty, Linked {
    let r: Ref<V>
    public init(wrappedValue: V) { r = Ref(Cell(wrappedValue)) }
    public init(initialValue: V) { r = Ref(Cell(initialValue)) }
    public var wrappedValue: V { get { r.cell.v } nonmutating set { r.cell.v = newValue } }
    public var projectedValue: Binding<V> { let r = r; return Binding(get: { r.cell.v }, set: { r.cell.v = $0 }) }
    func link(_ e: EnvironmentValues, _ key: String) { if let c = Memory.cells[key] as? Cell<V> { r.cell = c } else { Memory.cells[key] = r.cell } }
}
extension State where V: ExpressibleByNilLiteral { public init() { self.init(wrappedValue: nil) } }
@propertyWrapper public struct GestureState<V>: DynamicProperty { public var wrappedValue: V; public init(wrappedValue: V) { self.wrappedValue = wrappedValue } }
@propertyWrapper public struct FocusState<V: Hashable>: DynamicProperty {
    let c: Cell<V>; public init() where V == Bool { c = Cell(false) }; public init<T>() where V == T? { c = Cell(nil) }
    public var wrappedValue: V { get { c.v } nonmutating set { c.v = newValue } }
    @propertyWrapper public struct Binding { let c: Cell<V>; public var wrappedValue: V { get { c.v } nonmutating set { c.v = newValue } }; public var projectedValue: Binding { self } }; public var projectedValue: Binding { Binding(c: c) } }
@propertyWrapper public struct Namespace: DynamicProperty { public struct ID: Hashable, Sendable {}; public init() {}; public var wrappedValue: ID { ID() } }
@propertyWrapper @dynamicMemberLookup public struct Binding<V> {
    let g: () -> V, s: (V) -> Void
    public init(get: @escaping () -> V, set: @escaping (V) -> Void) { g = get; s = set }
    public var wrappedValue: V { get { g() } nonmutating set { s(newValue) } }
    public var projectedValue: Binding<V> { self }
    public static func constant(_ v: V) -> Binding { Binding(get: { v }, set: { _ in }) }
    public subscript<T>(dynamicMember k: WritableKeyPath<V, T>) -> Binding<T> { let g = g, s = s; return Binding<T>(get: { g()[keyPath: k] }, set: { var v = g(); v[keyPath: k] = $0; s(v) }) }
}
@propertyWrapper @dynamicMemberLookup public struct Bindable<V> { public var wrappedValue: V; public init(wrappedValue: V) { self.wrappedValue = wrappedValue }; public init(_ v: V) { wrappedValue = v }
    public var projectedValue: Bindable<V> { self }
    public subscript<T>(dynamicMember k: ReferenceWritableKeyPath<V, T>) -> Binding<T> { let o = wrappedValue; return Binding<T>(get: { o[keyPath: k] }, set: { o[keyPath: k] = $0 }) } }
@propertyWrapper public struct Environment<V>: DynamicProperty, Linked {
    let r = Cell<EnvironmentValues?>(nil), f: (EnvironmentValues) -> V
    public init(_ k: KeyPath<EnvironmentValues, V>) { f = { $0[keyPath: k] } }
    public init(_ t: V.Type) where V: AnyObject, V: Observable { f = { guard let o = $0.objects[ObjectIdentifier(t)] as? V else { fatalError("no \(t) in the environment") }; return o } }
    public var wrappedValue: V { f(r.v ?? EnvironmentValues()) }
    func link(_ e: EnvironmentValues, _ key: String) { r.v = e }
}
public struct DismissAction: Sendable { public func callAsFunction() {} }
public struct OpenURLAction: Sendable { public func callAsFunction(_ u: URL) {} }
public protocol EnvironmentKey { associatedtype Value; static var defaultValue: Value { get } }
public struct EnvironmentValues {
    var path = "", fg: Paint = .color(.black), font: Font?, weight: Font.Weight?, mono = false, tintColor = Color(red: 0, green: 0.48, blue: 1), lineLimitN: Int?, align = TextAlignment.leading, shrink: CGFloat = 1, kern: CGFloat = 0, leading: CGFloat = 0, upper = false
    var objects: [ObjectIdentifier: AnyObject] = [:], axis: Axis?, button: ((AnyButton, EnvironmentValues) -> [Node])?, scrolled: CGFloat = 0, clips = true, nav: NavContext?, scene: SceneContext?, keys: [ObjectIdentifier: Any] = [:]
    public var isEnabled = true, colorScheme = ColorScheme.light, dynamicTypeSize = DynamicTypeSize.large, accessibilityReduceMotion = true, horizontalSizeClass: UserInterfaceSizeClass? = .compact, verticalSizeClass: UserInterfaceSizeClass? = .regular
    public var dismiss: DismissAction { DismissAction() }; public var openURL: OpenURLAction { OpenURLAction() }
    public var displayScale: CGFloat = 3
    public init() {}
    public subscript<K: EnvironmentKey>(k: K.Type) -> K.Value { get { keys[ObjectIdentifier(k)] as? K.Value ?? K.defaultValue } set { keys[ObjectIdentifier(k)] = newValue } }
    func down(_ s: String) -> EnvironmentValues { var e = self; e.path += "/" + s; return e }
    func with(_ f: (inout EnvironmentValues) -> Void) -> EnvironmentValues { var e = self; f(&e); return e }
    var theFont: Font { var f = font ?? .body; if let weight { if let n = f.name, let i = n.firstIndex(of: "-") { f.name = n[..<i] + "-" + (weight == .bold ? "Bold" : weight == .semibold ? "SemiBold" : weight == .medium ? "Medium" : "Regular") } else { f.w = weight } }; if mono { f.mono = true }; return f }
}

// MARK: builders

@resultBuilder @MainActor public enum ViewBuilder {
    public static func buildBlock() -> EmptyView { EmptyView() }
    public static func buildBlock<C: View>(_ c: C) -> C { c }
    public static func buildBlock<each C: View>(_ c: repeat each C) -> TupleView<(repeat each C)> { var k: [any View] = []; repeat k.append(each c); return TupleView((repeat each c), k) }
    public static func buildIf<C: View>(_ c: C?) -> C? { c }
    public static func buildEither<A: View, B: View>(first a: A) -> _ConditionalContent<A, B> { .init(a: a, b: nil) }
    public static func buildEither<A: View, B: View>(second b: B) -> _ConditionalContent<A, B> { .init(a: nil, b: b) }
    public static func buildExpression<C: View>(_ c: C) -> C { c }
    public static func buildLimitedAvailability<C: View>(_ c: C) -> AnyView { AnyView(c) }
}
public struct TupleView<T>: View, Prim { public typealias Body = Never; public let value: T; let k: [any View]; init(_ v: T, _ k: [any View]) { value = v; self.k = k }
    func nodes(_ e: EnvironmentValues) -> [Node] { k.enumerated().flatMap { i, v in build(v, e.down("\(i)")) } } }
public struct _ConditionalContent<A: View, B: View>: View, Prim { public typealias Body = Never; let a: A?, b: B?
    func nodes(_ e: EnvironmentValues) -> [Node] { if let a { return build(a, e.down("a")) }; if let b { return build(b, e.down("b")) }; return [] } }
extension Optional: View where Wrapped: View { public typealias Body = Never; public var body: Never { fatalError() } }
extension Optional: Prim where Wrapped: View { func nodes(_ e: EnvironmentValues) -> [Node] { map { build($0, e.down("?")) } ?? [] } }
public struct EmptyView: View, Prim { public typealias Body = Never; public init() {}; func nodes(_ e: EnvironmentValues) -> [Node] { [] } }
public struct AnyView: View, Prim { public typealias Body = Never; let v: any View; public init<V: View>(_ v: V) { self.v = v }; func nodes(_ e: EnvironmentValues) -> [Node] { build(v, e) } }
public struct Group<C: View>: View, Prim { public typealias Body = Never; let c: C; public init(@ViewBuilder content: () -> C) { c = content() }; func nodes(_ e: EnvironmentValues) -> [Node] { build(c, e) } }
public struct ForEach<D: RandomAccessCollection, ID: Hashable, C: View>: View, Prim { public typealias Body = Never; let d: D, id: (D.Element) -> ID, c: (D.Element) -> C
    public init(_ d: D, id: KeyPath<D.Element, ID>, @ViewBuilder content: @escaping (D.Element) -> C) { self.d = d; self.id = { $0[keyPath: id] }; c = content }
    public init(_ d: D, @ViewBuilder content: @escaping (D.Element) -> C) where D.Element: Identifiable, ID == D.Element.ID { self.d = d; id = { $0.id }; c = content }
    public init(_ d: Range<Int>, @ViewBuilder content: @escaping (Int) -> C) where D == Range<Int>, ID == Int { self.d = d; id = { $0 }; c = content }
    func nodes(_ e: EnvironmentValues) -> [Node] { d.flatMap { build(c($0), e.down("\(id($0))")) } } }

// MARK: containers

public struct HStack<C: View>: View, Prim { public typealias Body = Never; let a: VerticalAlignment, s: CGFloat?, c: C
    public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) { a = alignment; s = spacing; c = content() }
    func nodes(_ e: EnvironmentValues) -> [Node] { [StackNode(build(c, e.down("h").with { $0.axis = .horizontal }), .horizontal, s ?? 8, .center, a, e)] } }
public struct VStack<C: View>: View, Prim { public typealias Body = Never; let a: HorizontalAlignment, s: CGFloat?, c: C
    public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) { a = alignment; s = spacing; c = content() }
    func nodes(_ e: EnvironmentValues) -> [Node] { [StackNode(build(c, e.down("v").with { $0.axis = .vertical }), .vertical, s ?? 8, a, .center, e)] } }
public struct LazyHStack<C: View>: View { let a: VerticalAlignment, s: CGFloat?, c: C; public init(alignment: VerticalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) { a = alignment; s = spacing; c = content() }; public var body: some View { HStack(alignment: a, spacing: s) { c } } }
public struct LazyVStack<C: View>: View { let a: HorizontalAlignment, s: CGFloat?, c: C; public init(alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) { a = alignment; s = spacing; c = content() }; public var body: some View { VStack(alignment: a, spacing: s) { c }.frame(maxWidth: .infinity) } }
public struct ZStack<C: View>: View, Prim { public typealias Body = Never; let a: Alignment, c: C
    public init(alignment: Alignment = .center, @ViewBuilder content: () -> C) { a = alignment; c = content() }
    func nodes(_ e: EnvironmentValues) -> [Node] { [Pile(build(c, e.down("z").with { $0.axis = nil }), a, e)] } }
public struct GridItem: Sendable { public enum Size: Sendable { case fixed(CGFloat), flexible(minimum: CGFloat = 10, maximum: CGFloat = .infinity), adaptive(minimum: CGFloat, maximum: CGFloat = .infinity) }
    public var size: Size, spacing: CGFloat?, alignment: Alignment?; public init(_ s: Size = .flexible(), spacing: CGFloat? = nil, alignment: Alignment? = nil) { size = s; self.spacing = spacing; self.alignment = alignment } }
public struct LazyVGrid<C: View>: View, Prim { public typealias Body = Never; let g: [GridItem], a: HorizontalAlignment, s: CGFloat?, c: C
    public init(columns: [GridItem], alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> C) { g = columns; a = alignment; s = spacing; c = content() }
    func nodes(_ e: EnvironmentValues) -> [Node] { [GridNode(build(c, e.down("g").with { $0.axis = nil }), g, s ?? 8, a, e)] } }
public struct ScrollView<C: View>: View, Prim { public typealias Body = Never; let ax: Axis.Set, c: C
    public init(_ axes: Axis.Set = .vertical, showsIndicators: Bool = true, @ViewBuilder content: () -> C) { ax = axes; c = content() }
    func nodes(_ e: EnvironmentValues) -> [Node] { let n = build(c, e.down("s").with { $0.axis = nil; if ax == .vertical { $0.scrolled = 0 } }); return [ScrollNode(n.count == 1 ? n[0] : StackNode(n, ax == .horizontal ? .horizontal : .vertical, 8, .center, .center, e), ax, e.path, e)] } }
public struct ScrollViewProxy { public func scrollTo<T: Hashable>(_ i: T, anchor: UnitPoint? = nil) {} }
public struct ScrollViewReader<C: View>: View { let c: (ScrollViewProxy) -> C; public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> C) { c = content }; public var body: some View { c(ScrollViewProxy()) } }
public struct GeometryProxy: Sendable { public var size: CGSize, safeAreaInsets: EdgeInsets; let box: CGRect; public enum Space: Sendable, Hashable { case global, local, named(String) }
    public func frame(in s: Space) -> CGRect { switch s { case .global: box; case .local: CGRect(origin: .zero, size: size); case .named(let n): box.offsetBy(dx: -(Spaces.at[n]?.x ?? 0), dy: -(Spaces.at[n]?.y ?? 0)) } } }
/// Where the named spaces begin. Whoever names one is drawn before what is in it.
enum Spaces { nonisolated(unsafe) static var at: [String: CGPoint] = [:] }
public struct NamedSpace { let n: String; public static func named(_ n: String) -> NamedSpace { NamedSpace(n: n) } }
public struct VisualEffect: Sendable { var k: CGFloat = 1, a = UnitPoint.center, x: CGFloat = 0, y: CGFloat = 0
    public func scaleEffect(_ k: CGFloat, anchor: UnitPoint = .center) -> VisualEffect { var v = self; v.k = k; v.a = anchor; return v }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> VisualEffect { var v = self; v.x += x; v.y += y; return v } }
public struct GeometryReader<C: View>: View, Prim { public typealias Body = Never; let c: (GeometryProxy) -> C; public init(@ViewBuilder content: @escaping (GeometryProxy) -> C) { c = content }
    func nodes(_ e: EnvironmentValues) -> [Node] { let e2 = e.down("geo"); return [Reader(e) { [c] p in Pile(build(c(p), e2), .topLeading, e2) }] } }
public struct Spacer: View, Prim { public typealias Body = Never; let m: CGFloat?; public init(minLength: CGFloat? = nil) { m = minLength }; func nodes(_ e: EnvironmentValues) -> [Node] { [SpaceNode(m ?? 8, e)] } }
public struct Divider: View, Prim { public typealias Body = Never; public init() {}; func nodes(_ e: EnvironmentValues) -> [Node] { [FrameNode(Block(e) { r, o in o.fill(Path(r), .color(Color(white: 0, opacity: 0.15)), r, e) }, e, h: 0.33, a: .center)] } }
public struct TimelineView<S, C: View>: View { public struct Context { public let date: Date }; let c: (Context) -> C; public init(_ s: S, @ViewBuilder content: @escaping (Context) -> C) { c = content }; public var body: some View { c(Context(date: Date())) } }
public struct AnimationTimelineSchedule: Sendable { public static func timingCurve(_ a: Double, _ b: Double, _ c: Double, _ d: Double, duration: Double = 0.35) -> Animation { .easeInOut(duration: duration) }; public init(minimumInterval: Double? = nil, paused: Bool = false) {} }
extension TimelineView where S == AnimationTimelineSchedule { public init(_ s: AnimationTimelineSchedule, @ViewBuilder content: @escaping (Context) -> C, only: Void = ()) { c = content } }
extension AnimationTimelineSchedule { public static var animation: Self { .init() }; public static func animation(minimumInterval: Double? = nil, paused: Bool = false) -> Self { .init() } }

// MARK: content

public struct Text: View, Prim { public typealias Body = Never; let t: String; var set: [(inout EnvironmentValues) -> Void] = []
    public init<S: StringProtocol>(_ s: S) { t = String(s) }; public init(verbatim s: String) { t = s }
    func env(_ e: EnvironmentValues) -> EnvironmentValues { e.with { for f in set { f(&$0) } } }
    func add(_ f: @escaping (inout EnvironmentValues) -> Void) -> Text { var x = self; x.set.append(f); return x }
    public func font(_ f: Font?) -> Text { add { $0.font = f } }; public func fontWeight(_ w: Font.Weight?) -> Text { add { $0.weight = w } }; public func bold() -> Text { fontWeight(.bold) }
    public func foregroundStyle<S: ShapeStyle>(_ s: S) -> Text { add { let p = s.paint; if case .current(let k) = p { if case .color(let c) = $0.fg { $0.fg = .color(c.opacity(k)) } } else { $0.fg = p } } }
    public func kerning(_ k: CGFloat) -> Text { add { $0.kern = k } }; public func monospacedDigit() -> Text { add { $0.mono = true } }
    func nodes(_ e: EnvironmentValues) -> [Node] { t.isEmpty ? [Block(e, .zero) { _, _ in }] : [TextNode(t, env(e))] } }
public struct Image: View, Prim { public typealias Body = Never; public enum Scale: Sendable { case small, medium, large }; let n: String; public init(systemName: String) { n = systemName }; public init(file: String) { n = "/" + file }; public init(_ s: String) { n = "/" + s }
    public enum Interpolation: Sendable { case none, low, medium, high }; public func resizable() -> Image { self }; public func interpolation(_ i: Interpolation) -> Image { self }
    public static var names: [String: String] = [:]
    func nodes(_ e: EnvironmentValues) -> [Node] {
        if n.hasPrefix("/") { let f = n.dropFirst(); return [Block(e) { r, o in o.put("<image href='file://\(f)' x='\(num(r.minX))' y='\(num(r.minY))' width='\(num(r.width))' height='\(num(r.height))' preserveAspectRatio='none'/>") }] }
        let f = e.theFont, z = (f.size * 1.18).rounded(), fill = n.hasSuffix(".fill")
        guard let l = Image.names[n], let raw = try? String(contentsOfFile: "\(Type.symbols)/\(l).svg", encoding: .utf8), let a = raw.range(of: ">", range: raw.range(of: "<svg")!.lowerBound..<raw.endIndex), let b = raw.range(of: "</svg>") else { print("no picture for symbol \(n)"); return [Block(e, CGSize(width: z, height: z)) { r, o in o.fill(Path(r), .color(.red), r, e) }] }
        let inner = raw[a.upperBound..<b.lowerBound].replacingOccurrences(of: "\n", with: " "), w = (e.weight ?? f.w).rawValue >= 600 ? 2.5 : 2.0
        return [Block(e, CGSize(width: z, height: z)) { r, o in let (c, op) = o.paint(e.fg, r, e); o.put("<g transform='translate(\(num(r.minX)) \(num(r.minY))) scale(\(num3(z / 24)))' fill='\(fill ? c : "none")' stroke='\(c)' stroke-width='\(w)' stroke-linecap='round' stroke-linejoin='round' opacity='\(num3(op))'>\(inner)</g>") }] } }
public struct Label<T: View, I: View>: View { let t: T, i: I; public init(@ViewBuilder title: () -> T, @ViewBuilder icon: () -> I) { t = title(); i = icon() }; public var body: some View { HStack(spacing: 8) { i; t } } }
extension Label where T == Text, I == Image { public init<S: StringProtocol>(_ s: S, systemImage: String) { t = Text(s); i = Image(systemName: systemImage) } }
extension Color: View, Prim { public typealias Body = Never; public var body: Never { fatalError() }; func nodes(_ e: EnvironmentValues) -> [Node] { [Block(e) { r, o in let q = o.grow(r); o.fill(Path(q), .color(self), q, e) }] } }
extension LinearGradient: View, Prim { public typealias Body = Never; public var body: Never { fatalError() }; func nodes(_ e: EnvironmentValues) -> [Node] { [Block(e) { r, o in o.fill(Path(r), self.paint, r, e) }] } }

public struct AnyButton { let label: AnyView; let act: () -> Void }
public struct ButtonRole: Sendable, Equatable { let n: Int; public static let destructive = ButtonRole(n: 0), cancel = ButtonRole(n: 1) }
public struct Button<L: View>: View, Prim { public typealias Body = Never; let a: () -> Void, l: L
    public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> L) { a = { MainActor.assumeIsolated { action() } }; l = label() }
    public init(role: ButtonRole?, action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> L) { a = { MainActor.assumeIsolated { action() } }; l = label() }
    func nodes(_ e: EnvironmentValues) -> [Node] {
        let e2 = e.down("b"), inner = e.button?(AnyButton(label: AnyView(l), act: a), e2) ?? build(l, e2.with { $0.fg = .color(e.tintColor) })
        let n = Around(inner.count == 1 ? inner[0] : StackNode(inner, .horizontal, 8, .center, .center, e), e); var k = 0
        n.before = { _, o in k = o.texts.count }; let a = a, on = e.isEnabled
        n.after = { r, o in o.taps.append((o.texts[k...].joined(separator: " "), r, { if on { a() } })) }
        return [n] } }
extension Button where L == Text { public init<S: StringProtocol>(_ s: S, action: @escaping @MainActor () -> Void) { self.init(action: action) { Text(s) } }; public init<S: StringProtocol>(_ s: S, role: ButtonRole?, action: @escaping @MainActor () -> Void) { self.init(action: action) { Text(s) } } }
@MainActor @preconcurrency public protocol ButtonStyle { associatedtype Body: View; typealias Configuration = ButtonStyleConfiguration; @ViewBuilder func makeBody(configuration: Configuration) -> Body }
public struct ButtonStyleConfiguration { public typealias Label = AnyView; public let label: AnyView; public let isPressed = false }
@MainActor @preconcurrency public protocol PrimitiveButtonStyle {}
public struct PlainButtonStyle: PrimitiveButtonStyle {}; extension PrimitiveButtonStyle where Self == PlainButtonStyle { public static var plain: PlainButtonStyle { PlainButtonStyle() } }
public struct ShareLink<L: View>: View { let l: L; public init(item: URL, @ViewBuilder label: () -> L) { l = label() }; public var body: some View { Button(action: {}) { l } } }
public struct Link<L: View>: View { let l: L; public init(destination: URL, @ViewBuilder label: () -> L) { l = label() }; public var body: some View { Button(action: {}) { l } } }
public struct Toggle<L: View>: View { let v: Binding<Bool>, l: L; public init(isOn: Binding<Bool>, @ViewBuilder label: () -> L) { v = isOn; l = label() }
    public var body: some View { let on = v.wrappedValue; return HStack(spacing: 12) { l; Spacer(minLength: 0); Button(action: { v.wrappedValue.toggle() }) { Knob(on: on) } } } }
struct Knob: View, Prim { typealias Body = Never; let on: Bool; func nodes(_ e: EnvironmentValues) -> [Node] { [Block(e, CGSize(width: 51, height: 31)) { r, o in o.fill(Path(roundedRect: r, cornerRadius: 15.5), on ? .tint : .color(Color(white: 0.9)), r, e); let k = CGRect(x: on ? r.maxX - 29 : r.minX + 2, y: r.minY + 2, width: 27, height: 27); o.put("<g style='filter:drop-shadow(0 1.5px 2px rgba(0,0,0,.2))'>"); o.fill(Path(ellipseIn: k), .color(.white), k, e); o.put("</g>"); o.texts.append("toggle") }] } }
public struct Slider: View, Prim { public typealias Body = Never; let k: () -> Double
    public init<V: BinaryFloatingPoint>(value: Binding<V>, in r: ClosedRange<V> = 0...1, onEditingChanged: @escaping (Bool) -> Void = { _ in }) where V.Stride: BinaryFloatingPoint { k = { Double((value.wrappedValue - r.lowerBound) / (r.upperBound - r.lowerBound)) } }
    public init<V: BinaryFloatingPoint>(value: Binding<V>, in r: ClosedRange<V>, step: V.Stride, onEditingChanged: @escaping (Bool) -> Void = { _ in }) where V.Stride: BinaryFloatingPoint { k = { Double((value.wrappedValue - r.lowerBound) / (r.upperBound - r.lowerBound)) } }
    func nodes(_ e: EnvironmentValues) -> [Node] { [FrameNode(Block(e) { r, o in let t = min(1, max(0, k())), x = r.minX + 14 + (r.width - 28) * t; @MainActor func bar(_ a: CGFloat, _ b: CGFloat, _ p: Paint) { let q = CGRect(x: a, y: r.midY - 2, width: max(0, b - a), height: 4); o.fill(Path(roundedRect: q, cornerRadius: 2), p, q, e) }
        bar(r.minX, r.maxX, .color(Color(white: 0.89))); bar(r.minX, x, .tint); let c = CGRect(x: x - 14, y: r.midY - 14, width: 28, height: 28); o.put("<g style='filter:drop-shadow(0 2px 3px rgba(0,0,0,.18))'>"); o.fill(Path(ellipseIn: c), .color(.white), c, e); o.put("</g>") }, e, h: 31, a: .center)] } }
public struct TextField<L: View>: View { let t: Binding<String>, p: String }
extension TextField where L == Text { public init<S: StringProtocol>(_ s: S, text: Binding<String>) { t = text; p = String(s) } }
extension TextField { public var body: some View { let s = t.wrappedValue; return Text(s.isEmpty ? p : s).opacity(s.isEmpty ? 0.35 : 1).lineLimit(1) } }
public struct ProgressView: View { public init() {}; public var body: some View { Circle().stroke(.secondary, lineWidth: 2).frame(width: 20, height: 20) } }

// MARK: shapes

public protocol Animatable { associatedtype A = Double }
public protocol Shape: View, Sendable { nonisolated func path(in r: CGRect) -> Path }
public protocol InsettableShape: Shape {}
extension Shape { public var body: some View { Drawn(s: self, p: .current(1), st: nil) }
    public func fill<S: ShapeStyle>(_ s: S = .primary, style: FillStyle = FillStyle()) -> some View { Drawn(s: self, p: s.paint, st: nil, eo: style.eo) }
    public func stroke<S: ShapeStyle>(_ s: S, lineWidth: CGFloat = 1) -> some View { Drawn(s: self, p: s.paint, st: StrokeStyle(lineWidth: lineWidth)) }
    public func stroke<S: ShapeStyle>(_ s: S, style: StrokeStyle) -> some View { Drawn(s: self, p: s.paint, st: style) } }
extension InsettableShape { public func strokeBorder<S: ShapeStyle>(_ s: S, lineWidth: CGFloat = 1) -> some View { Drawn(s: self, p: s.paint, st: StrokeStyle(lineWidth: lineWidth), inner: lineWidth / 2) }
    public func strokeBorder<S: ShapeStyle>(_ s: S, style: StrokeStyle) -> some View { Drawn(s: self, p: s.paint, st: style, inner: style.lineWidth / 2) } }
struct Drawn<S: Shape>: View, Prim { typealias Body = Never; let s: S, p: Paint, st: StrokeStyle?; var eo = false, inner: CGFloat = 0
    func nodes(_ e: EnvironmentValues) -> [Node] { let c = s is Circle; let n = Block(e) { r, o in let q = r.insetBy(dx: inner, dy: inner), a = s.path(in: CGRect(origin: .zero, size: q.size)).moved(q.origin); if let st { o.stroke(a, p, st, q, e) } else { o.fill(a, p, q, e, eo: eo) } }; _ = c; return [n] } }
public struct Rectangle: InsettableShape { public init() {}; public func path(in r: CGRect) -> Path { Path(r) } }
public struct Circle: InsettableShape { public init() {}; public func path(in r: CGRect) -> Path { let d = min(r.width, r.height); return Path(ellipseIn: CGRect(x: r.midX - d / 2, y: r.midY - d / 2, width: d, height: d)) } }
public struct Ellipse: InsettableShape { public init() {}; public func path(in r: CGRect) -> Path { Path(ellipseIn: r) } }
public struct Capsule: InsettableShape { public init(style: RoundedCornerStyle = .continuous) {}; public func path(in r: CGRect) -> Path { Path(roundedRect: r, cornerRadius: min(r.width, r.height) / 2) } }
public struct RoundedRectangle: InsettableShape { let k: CGFloat; public init(cornerRadius: CGFloat, style: RoundedCornerStyle = .continuous) { k = cornerRadius }; public func path(in r: CGRect) -> Path { Path(roundedRect: r, cornerRadius: k) } }
public struct UnevenRoundedRectangle: InsettableShape { let k: [CGFloat]; public init(topLeadingRadius a: CGFloat = 0, bottomLeadingRadius b: CGFloat = 0, bottomTrailingRadius c: CGFloat = 0, topTrailingRadius d: CGFloat = 0, style: RoundedCornerStyle = .continuous) { k = [a, d, c, b] }; public func path(in r: CGRect) -> Path { var p = Path(); p.corners(r, k, ry: nil); return p } }
extension Shape where Self == Rectangle { public static var rect: Rectangle { Rectangle() } }
extension Shape where Self == Circle { public static var circle: Circle { Circle() } }
extension Shape where Self == Capsule { public static var capsule: Capsule { Capsule() } }

// MARK: canvas

public struct GraphicsContext {
    public struct Shading { let p: Paint, a: CGPoint?, b: CGPoint?; public static func color(_ c: Color) -> Shading { .init(p: .color(c), a: nil, b: nil) }
        public static func linearGradient(_ g: Gradient, startPoint: CGPoint, endPoint: CGPoint) -> Shading { .init(p: .linear(g.stops, .topLeading, .bottomTrailing), a: startPoint, b: endPoint) } }
    public struct Filter { let b: CGFloat; public static func blur(radius: CGFloat) -> Filter { Filter(b: radius) } }
    let o: Out, e: EnvironmentValues; var at: CGPoint, clips: [String] = [], blur: CGFloat = 0, move = CGPoint.zero, k: CGFloat = 1, turn = ""
    public var opacity = 1.0
    @MainActor func wrap(_ f: (EnvironmentValues) -> Void) {
        for c in clips { o.put("<g clip-path='url(#\(c))'>") }
        let i = blur > 0 ? o.id("f") : ""; if blur > 0 { o.put("<filter id='\(i)' x='-40%' y='-40%' width='180%' height='180%'><feGaussianBlur stdDeviation='\(num(blur))'/></filter>") }
        o.put("<g transform='translate(\(num(at.x)) \(num(at.y)))\(turn)'\(opacity < 1 ? " opacity='\(num3(opacity))'" : "")\(blur > 0 ? " filter='url(#\(i))'" : "")>"); f(e); o.put("</g>" + String(repeating: "</g>", count: clips.count)) }
    @MainActor func ready(_ s: Shading) -> Paint { guard let a = s.a, let b = s.b, case .linear(let st, _, _) = s.p else { return s.p }; return .linear(st, UnitPoint(x: a.x, y: a.y), UnitPoint(x: b.x, y: b.y)) }
    static let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
    public func fill(_ p: Path, with s: Shading, style: FillStyle = FillStyle()) { MainActor.assumeIsolated { wrap { o.fill(p, ready(s), Self.unit, $0, eo: style.eo) } } }
    public func stroke(_ p: Path, with s: Shading, style: StrokeStyle) { MainActor.assumeIsolated { wrap { o.stroke(p, ready(s), style, Self.unit, $0) } } }
    public func stroke(_ p: Path, with s: Shading, lineWidth: CGFloat = 1) { stroke(p, with: s, style: StrokeStyle(lineWidth: lineWidth)) }
    public mutating func clip(to p: Path, style: FillStyle = FillStyle()) { let me = self; clips.append(MainActor.assumeIsolated { let i = me.o.id("k"); me.o.put("<clipPath id='\(i)'><path transform='translate(\(num(me.at.x)) \(num(me.at.y)))\(me.turn)' d='\(p.d)'\(style.eo ? " clip-rule='evenodd'" : "")/></clipPath>"); return i }) }
    public mutating func addFilter(_ f: Filter) { blur = f.b }
    public mutating func translateBy(x: CGFloat, y: CGFloat) { turn += " translate(\(num(x)) \(num(y)))" }
    public mutating func scaleBy(x: CGFloat, y: CGFloat) { turn += " scale(\(num3(x)) \(num3(y)))" }
    public mutating func rotate(by a: Angle) { turn += " rotate(\(num3(a.degrees)))" }
    public func drawLayer(_ f: (inout GraphicsContext) throws -> Void) rethrows { var c = self; try f(&c) }
    public func draw(_ t: Text, at p: CGPoint, anchor: UnitPoint = .center) { MainActor.assumeIsolated { let n = TextNode(t.t, t.env(e)), z = n.size(P(width: nil, height: nil)); let k = o.texts.count; wrap { _ in n.draw(CGRect(x: p.x - z.width * anchor.x, y: p.y - z.height * anchor.y, width: z.width, height: z.height), o) }; o.texts.removeSubrange(k...) } }
}
public struct Canvas<S: View>: View, Prim { public typealias Body = Never; let r: (inout GraphicsContext, CGSize) -> Void
    func nodes(_ e: EnvironmentValues) -> [Node] { [Block(e) { q, o in var c = GraphicsContext(o: o, e: e, at: q.origin); r(&c, q.size) }] } }
extension Canvas where S == EmptyView { public init(opaque: Bool = false, rendersAsynchronously: Bool = false, renderer: @escaping (inout GraphicsContext, CGSize) -> Void) { r = renderer } }
