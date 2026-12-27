public struct Mod<C: View>: View, Prim { public typealias Body = Never; let c: C, f: (C, EnvironmentValues) -> [Node]; func nodes(_ e: EnvironmentValues) -> [Node] { f(c, e) } }
public enum PresentationDetent: Hashable, Sendable { case medium, large, height(CGFloat), fraction(CGFloat) }
public enum Visibility: Sendable { case automatic, visible, hidden }
public struct AccessibilityTraits: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let isButton = Self(rawValue: 1), isHeader = Self(rawValue: 2), isSelected = Self(rawValue: 4), isImage = Self(rawValue: 8), updatesFrequently = Self(rawValue: 16) }
public enum AccessibilityChildBehavior: Sendable { case ignore, combine, contain }
public enum AccessibilityAdjustmentDirection: Sendable { case increment, decrement }
public struct AnyTransition: Sendable { public static let opacity = AnyTransition(), identity = AnyTransition(); public static func move(edge: Edge) -> AnyTransition { AnyTransition() }; public func combined(with t: AnyTransition) -> AnyTransition { self } }
public protocol Gesture { associatedtype Value }
public struct DragGesture: Gesture { public struct Value { public var translation = CGSize.zero, location = CGPoint.zero, startLocation = CGPoint.zero, predictedEndTranslation = CGSize.zero }
    public enum Space { case local, global }; public init(minimumDistance: CGFloat = 10, coordinateSpace: Space = .local) {}; public func onChanged(_ f: @escaping (Value) -> Void) -> DragGesture { self }; public func onEnded(_ f: @escaping (Value) -> Void) -> DragGesture { self } }
public struct MagnifyGesture: Gesture { public struct Value { public var magnification: CGFloat = 1 }; public init() {}; public func onChanged(_ f: @escaping (Value) -> Void) -> MagnifyGesture { self }; public func onEnded(_ f: @escaping (Value) -> Void) -> MagnifyGesture { self } }
public enum UIKeyboardType: Sendable { case decimalPad, numberPad, `default` }
public enum SubmitLabel: Sendable { case done }
public enum ToolbarItemPlacement: Sendable { case topBarLeading, topBarTrailing, principal, keyboard, cancellationAction, confirmationAction, primaryAction }
public enum ToolbarPlacement: Sendable { case navigationBar, bottomBar }
public enum TitleDisplayMode: Sendable { case inline, large, automatic }

extension View {
    func mod(_ f: @escaping (Self, EnvironmentValues) -> [Node]) -> Mod<Self> { Mod(c: self, f: f) }
    func env(_ f: @escaping (inout EnvironmentValues) -> Void) -> Mod<Self> { mod { c, e in build(c, e.with(f)) } }
    func each(_ f: @escaping (Node, EnvironmentValues) -> Node) -> Mod<Self> { mod { c, e in build(c, e).map { n in let m = f(n, e); m.priority = n.priority; if m.tag == nil { m.tag = n.tag }; return m } } }
    func around(_ f: @escaping (Around, EnvironmentValues) -> Void) -> Mod<Self> { each { n, e in let a = Around(n, e); f(a, e); return a } }

    // text
    public func font(_ f: Font?) -> some View { env { $0.font = f; $0.weight = nil } }
    public func fontWeight(_ w: Font.Weight?) -> some View { env { $0.weight = w } }
    public func bold() -> some View { env { $0.weight = .bold } }
    public func monospacedDigit() -> some View { env { $0.mono = true } }
    public func kerning(_ k: CGFloat) -> some View { env { $0.kern = k } }
    public func tracking(_ k: CGFloat) -> some View { env { $0.kern = k } }
    public func lineSpacing(_ k: CGFloat) -> some View { env { $0.leading = k } }
    public func lineLimit(_ n: Int?) -> some View { env { $0.lineLimitN = n } }
    public func minimumScaleFactor(_ k: CGFloat) -> some View { env { $0.shrink = k } }
    public func multilineTextAlignment(_ a: TextAlignment) -> some View { env { $0.align = a } }
    public func foregroundStyle<S: ShapeStyle>(_ s: S) -> some View { env { let p = s.paint; if case .current(let k) = p { if case .color(let c) = $0.fg { $0.fg = .color(c.opacity(k)) } } else { $0.fg = p } } }
    public func tint(_ c: Color?) -> some View { env { if let c { $0.tintColor = c } } }

    // layout
    public func padding(_ s: Edge.Set = .all, _ v: CGFloat? = nil) -> some View { let v = v ?? 16; return each { n, e in PadNode(n, EdgeInsets(top: s.contains(.top) ? v : 0, leading: s.contains(.leading) ? v : 0, bottom: s.contains(.bottom) ? v : 0, trailing: s.contains(.trailing) ? v : 0), e) } }
    public func padding(_ v: CGFloat) -> some View { padding(.all, v) }
    public func padding(_ i: EdgeInsets) -> some View { each { n, e in PadNode(n, i, e) } }
    public func frame(width: CGFloat? = nil, height: CGFloat? = nil, alignment: Alignment = .center) -> some View { each { n, e in FrameNode(n, e, w: width, h: height, a: alignment) } }
    public func frame(minWidth: CGFloat? = nil, idealWidth: CGFloat? = nil, maxWidth: CGFloat? = nil, minHeight: CGFloat? = nil, idealHeight: CGFloat? = nil, maxHeight: CGFloat? = nil, alignment: Alignment = .center) -> some View { each { n, e in FrameNode(n, e, minW: minWidth, maxW: maxWidth, minH: minHeight, maxH: maxHeight, a: alignment) } }
    public func fixedSize(horizontal: Bool = true, vertical: Bool = true) -> some View { each { n, e in FixedNode(n, horizontal, vertical, e) } }
    public func layoutPriority(_ p: Double) -> some View { mod { c, e in build(c, e).map { let w = Wrap($0, e); w.priority = p; return w } } }
    public func aspectRatio(_ k: CGFloat? = nil, contentMode: ContentMode) -> some View { each { n, e in AspectNode(n, k ?? 1, contentMode, e) } }
    public func coordinateSpace(_ s: NamedSpace) -> some View { around { a, _ in a.before = { r, _ in Spaces.at[s.n] = r.origin } } }
    public func visualEffect(_ f: @escaping @Sendable (VisualEffect, GeometryProxy) -> VisualEffect) -> some View { around { a, _ in
        a.before = { r, o in let v = f(VisualEffect(), GeometryProxy(size: r.size, safeAreaInsets: EdgeInsets(), box: r)), x = r.minX + r.width * v.a.x, y = r.minY + r.height * v.a.y; o.put("<g transform='translate(\(num(x + v.x)) \(num(y + v.y))) scale(\(num3(v.k))) translate(\(num(-x)) \(num(-y)))'>") }
        a.after = { _, o in o.put("</g>") } } }
    public func geometryGroup() -> some View { around { _, _ in } }
    public func offset(x: CGFloat = 0, y: CGFloat = 0) -> some View { around { a, _ in a.map = { r, _ in r.offsetBy(dx: x, dy: y) } } }
    public func offset(_ s: CGSize) -> some View { offset(x: s.width, y: s.height) }
    public func position(x: CGFloat, y: CGFloat) -> some View { each { n, e in Block(e) { r, o in let z = n.size(P(r.size)); n.draw(CGRect(x: r.minX + x - z.width / 2, y: r.minY + y - z.height / 2, width: z.width, height: z.height), o) } } }
    public func ignoresSafeArea(_ r: SafeAreaRegions = .all, edges: Edge.Set = .all) -> some View { around { a, _ in a.map = { r, o in var q = o.grow(r); if !edges.contains(.top) { q.size.height -= r.minY - q.minY; q.origin.y = r.minY }; if !edges.contains(.bottom) { q.size.height = r.maxY - q.minY }; return q } } }
    public func zIndex(_ z: Double) -> some View { self }
    public func containerRelativeFrame(_ a: Axis.Set) -> some View { self }

    // looks
    public func background<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { let b = content(); return around { a, e in let n = Pile(build(b, e.down("bg")), alignment, e); a.before = { r, o in n.draw(r, o) } } }
    public func background<S: ShapeStyle>(_ s: S, ignoresSafeAreaEdges: Edge.Set = .all) -> some View { around { a, e in a.before = { r, o in var q = o.grow(r); if !ignoresSafeAreaEdges.contains(.bottom) { q.size.height = r.maxY - q.minY }; if !ignoresSafeAreaEdges.contains(.top) { q.size.height -= r.minY - q.minY; q.origin.y = r.minY }; o.fill(Path(q), s.paint, q, e) } } }
    public func background<S: ShapeStyle, T: InsettableShape>(_ s: S, in t: T) -> some View { around { a, e in a.before = { r, o in o.fill(t.path(in: r), s.paint, r, e) } } }
    public func overlay<V: View>(alignment: Alignment = .center, @ViewBuilder content: () -> V) -> some View { let b = content(); return around { a, e in let n = Pile(build(b, e.down("ov")), alignment, e); a.after = { r, o in n.draw(r, o) } } }
    public func opacity(_ k: Double) -> some View { around { a, _ in if k < 1 { a.before = { _, o in o.put("<g opacity='\(num3(k))'>") }; a.after = { _, o in o.put("</g>") } } } }
    public func clipShape<S: Shape>(_ s: S) -> some View { around { a, _ in a.before = { r, o in let i = o.id("c"); o.put("<clipPath id='\(i)'><path d='\(s.path(in: r).d)'/></clipPath><g clip-path='url(#\(i))'>") }; a.after = { _, o in o.put("</g>") } } }
    public func clipped() -> some View { clipShape(Rectangle()) }
    public func shadow(color: Color = Color(white: 0, opacity: 0.33), radius: CGFloat, x: CGFloat = 0, y: CGFloat = 0) -> some View { around { a, _ in a.before = { _, o in o.put("<g style='filter:drop-shadow(\(num(x))px \(num(y))px \(num(radius / 1.4))px rgba(\(Int(color.r * 255)),\(Int(color.g * 255)),\(Int(color.b * 255)),\(num3(color.a))))'>") }; a.after = { _, o in o.put("</g>") } } }
    public func rotationEffect(_ d: Angle, anchor: UnitPoint = .center) -> some View { around { a, _ in a.before = { r, o in o.put("<g transform='rotate(\(num3(d.degrees)) \(num(r.minX + r.width * anchor.x)) \(num(r.minY + r.height * anchor.y)))'>") }; a.after = { _, o in o.put("</g>") } } }
    public func scaleEffect(_ k: CGFloat, anchor: UnitPoint = .center) -> some View { around { a, _ in if k != 1 { a.before = { r, o in let x = r.minX + r.width * anchor.x, y = r.minY + r.height * anchor.y; o.put("<g transform='translate(\(num(x)) \(num(y))) scale(\(num3(k))) translate(\(num(-x)) \(num(-y)))'>") }; a.after = { _, o in o.put("</g>") } } } }
    public func rotation3DEffect(_ d: Angle, axis: (x: CGFloat, y: CGFloat, z: CGFloat), anchor: UnitPoint = .center, perspective: CGFloat = 1) -> some View { around { a, _ in if d.degrees != 0 { let k = cos(d.degrees * .pi / 180); a.before = { r, o in let y = r.minY + r.height * anchor.y; o.put("<g transform='translate(0 \(num(y))) scale(1 \(num3(k))) translate(0 \(num(-y)))'>") }; a.after = { _, o in o.put("</g>") } } } }
    public func accessibilitySortPriority(_ p: Double) -> some View { self }
    public func contentShape<S: Shape>(_ s: S) -> some View { self }
    public func scrollIndicators(_ v: ScrollIndicatorVisibility) -> some View { self }
    public func scrollClipDisabled(_ b: Bool = true) -> some View { env { $0.clips = !b } }
    public func scrollBounceBehavior(_ b: ScrollBounceBehavior, axes: Axis.Set = .vertical) -> some View { self }
    public func scrollDisabled(_ b: Bool) -> some View { self }
    public func scrollDismissesKeyboard(_ m: ScrollDismissesKeyboardMode) -> some View { self }
    public func contentMargins(_ s: Edge.Set, _ v: CGFloat?) -> some View { env { _ in } }
    public func safeAreaInset<V: View>(edge: VerticalEdge, alignment: HorizontalAlignment = .center, spacing: CGFloat? = nil, @ViewBuilder content: () -> V) -> some View { let b = content(); return around { a, e in let n = one(b, e, "inset"); a.after = { r, o in let z = n.size(P(width: r.width, height: nil)); n.draw(CGRect(x: r.minX, y: edge == .bottom ? r.maxY - z.height : r.minY, width: r.width, height: z.height), o) } } }

    // behaviour
    public func buttonStyle<S: ButtonStyle>(_ s: S) -> some View { env { $0.button = { b, e in build(s.makeBody(configuration: ButtonStyleConfiguration(label: b.label)), e) } } }
    public func buttonStyle<S: PrimitiveButtonStyle>(_ s: S) -> some View { env { $0.button = { b, e in build(b.label, e) } } }
    public func disabled(_ b: Bool) -> some View { env { if b { $0.isEnabled = false } } }
    public func allowsHitTesting(_ b: Bool) -> some View { self }
    public func onTapGesture(count: Int = 1, perform f: @escaping () -> Void) -> some View { around { a, _ in var k = 0; a.before = { _, o in k = o.texts.count }; a.after = { r, o in o.taps.append((o.texts[k...].joined(separator: " "), r, f)) } } }
    public func gesture<G: Gesture>(_ g: G) -> some View { self }
    public func simultaneousGesture<G: Gesture>(_ g: G) -> some View { self }
    public func highPriorityGesture<G: Gesture>(_ g: G) -> some View { self }
    public func onAppear(perform f: (() -> Void)? = nil) -> some View { mod { c, e in if let f, Memory.ran.insert(e.path + "!" + String(describing: Self.self).prefix(60)).inserted { Memory.todo.append(f) }; return build(c, e) } }
    public func onDisappear(perform f: (() -> Void)? = nil) -> some View { self }
    public func onChange<V: Equatable>(of v: V, initial: Bool = false, _ f: @escaping (V, V) -> Void) -> some View { mod { c, e in
        let k = e.path + "?" + String(describing: V.self); if let o = Memory.cells[k] as? Cell<V> { if o.v != v { let was = o.v; o.v = v; Memory.todo.append { f(was, v) } } } else { Memory.cells[k] = Cell(v); if initial { Memory.todo.append { f(v, v) } } }; return build(c, e) } }
    public func onChange<V: Equatable>(of v: V, initial: Bool = false, _ f: @escaping () -> Void) -> some View { onChange(of: v, initial: initial) { _, _ in f() } }
    public func onOpenURL(perform f: @escaping (URL) -> Void) -> some View { self }
    public func task(priority: TaskPriority = .userInitiated, _ f: @escaping @Sendable () async -> Void) -> some View { self }
    public func task<T: Equatable>(id: T, priority: TaskPriority = .userInitiated, _ f: @escaping @Sendable () async -> Void) -> some View { self }
    public func dynamicTypeSize(_ s: DynamicTypeSize) -> some View { self }
    public func animation<V: Equatable>(_ a: Animation?, value: V) -> some View { self }
    public func transition(_ t: AnyTransition) -> some View { self }
    public func contentTransition(_ t: ContentTransition) -> some View { self }
    public func id<T: Hashable>(_ i: T) -> some View { mod { c, e in build(c, e.down("\(i)")) } }
    public func matchedGeometryEffect<T: Hashable>(id: T, in n: Namespace.ID) -> some View { self }
    public func environment<V>(_ k: WritableKeyPath<EnvironmentValues, V>, _ v: V) -> some View { env { $0[keyPath: k] = v } }
    public func environment<T: AnyObject & Observable>(_ o: T?) -> some View { env { $0.objects[ObjectIdentifier(T.self)] = o } }
    public func preferredColorScheme(_ c: ColorScheme?) -> some View { self }
    public func keyboardType(_ k: UIKeyboardType) -> some View { self }
    public func submitLabel(_ s: SubmitLabel) -> some View { self }
    public func onSubmit(_ f: @escaping () -> Void) -> some View { self }
    public func autocorrectionDisabled(_ b: Bool = true) -> some View { self }
    public func focused(_ b: FocusState<Bool>.Binding) -> some View { self }
    public func focused<T: Hashable>(_ b: FocusState<T?>.Binding, equals v: T) -> some View { self }
    public func dynamicTypeSize<R: RangeExpression>(_ r: R) -> some View where R.Bound == DynamicTypeSize { self }
    public func statusBarHidden(_ b: Bool = true) -> some View { self }

    // reading aloud
    public func accessibilityLabel<S: StringProtocol>(_ s: S) -> some View { let s = String(s); return around { a, _ in var k = 0, t = 0; a.before = { _, o in k = o.texts.count; t = o.taps.count }; a.after = { _, o in o.texts.removeSubrange(k...); o.texts.append(s); for i in t..<max(t, o.taps.count) { o.taps[i].name = s } } } }
    public func accessibilityLabel(_ t: Text) -> some View { accessibilityLabel(t.t) }
    public func accessibilityValue<S: StringProtocol>(_ s: S) -> some View { self }
    public func accessibilityHint<S: StringProtocol>(_ s: S) -> some View { self }
    public func accessibilityHidden(_ b: Bool) -> some View { self }
    public func accessibilityAddTraits(_ t: AccessibilityTraits) -> some View { self }
    public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> some View { self }
    public func accessibilityAdjustableAction(_ f: @escaping (AccessibilityAdjustmentDirection) -> Void) -> some View { self }
    public func accessibilityIdentifier(_ s: String) -> some View { self }

    // screens
    public func sheet<V: View>(isPresented b: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> V) -> some View { mod { c, e in if b.wrappedValue { e.scene?.over.append((false, e.down("sheet"), { build(content(), $0) }, { b.wrappedValue = false })) }; return build(c, e) } }
    public func sheet<I: Identifiable, V: View>(item b: Binding<I?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (I) -> V) -> some View { mod { c, e in if let i = b.wrappedValue { e.scene?.over.append((false, e.down("sheet"), { build(content(i), $0) }, { b.wrappedValue = nil })) }; return build(c, e) } }
    public func fullScreenCover<V: View>(isPresented b: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> V) -> some View { mod { c, e in if b.wrappedValue { e.scene?.over.append((true, e.down("cover"), { build(content(), $0) }, { b.wrappedValue = false })) }; return build(c, e) } }
    public func alert<A: View>(_ t: Text, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A) -> some View { self }
    public func alert<S: StringProtocol, A: View>(_ t: S, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A) -> some View { self }
    public func alert<S: StringProtocol, A: View, M: View>(_ t: S, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M) -> some View { self }
    public func confirmationDialog<S: StringProtocol, A: View>(_ t: S, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, @ViewBuilder actions: () -> A) -> some View { self }
    public func contextMenu<A: View>(@ViewBuilder menuItems: () -> A) -> some View { self }
    public func presentationDetents(_ d: Set<PresentationDetent>) -> some View { mod { c, e in e.scene?.detents = d; return build(c, e) } }
    public func presentationDragIndicator(_ v: Visibility) -> some View { mod { c, e in e.scene?.grab = v == .visible; return build(c, e) } }
    public func presentationBackground<S: ShapeStyle>(_ s: S) -> some View { mod { c, e in e.scene?.sheetPaint = s.paint; return build(c, e) } }
    public func presentationCornerRadius(_ r: CGFloat?) -> some View { self }
    public func navigationTitle<S: StringProtocol>(_ s: S) -> some View { mod { c, e in e.nav?.title = String(s); return build(c, e) } }
    public func navigationBarTitleDisplayMode(_ m: TitleDisplayMode) -> some View { self }
    public func navigationBarBackButtonHidden(_ b: Bool = true) -> some View { self }
    public func navigationDestination<D: Hashable, V: View>(for d: D.Type, @ViewBuilder destination: @escaping (D) -> V) -> some View { mod { c, e in e.nav?.to = { v, e in (v as? D).map { build(destination($0), e) } ?? [] }; return build(c, e) } }
    public func toolbar<T: ToolbarContent>(@ToolbarContentBuilder content: () -> T) -> some View { let t = content(); return mod { c, e in e.nav?.items = t.items(e.down("bar")); return build(c, e) } }
    public func toolbar(_ v: Visibility, for b: ToolbarPlacement...) -> some View { mod { c, e in if v == .hidden { e.nav?.hidden = true }; return build(c, e) } }
    public func toolbarBackground(_ v: Visibility, for b: ToolbarPlacement...) -> some View { self }
    public func toolbarColorScheme(_ v: ColorScheme?, for b: ToolbarPlacement...) -> some View { mod { c, e in e.nav?.dark = v == .dark; return build(c, e) } }
}
public enum ContentMode: Sendable { case fit, fill }
public struct SafeAreaRegions: OptionSet, Sendable { public let rawValue: Int; public init(rawValue: Int) { self.rawValue = rawValue }; public static let all = Self(rawValue: 1), container = Self(rawValue: 2), keyboard = Self(rawValue: 4) }
public enum ScrollIndicatorVisibility: Sendable { case hidden, visible, automatic }
public enum ScrollBounceBehavior: Sendable { case basedOnSize, always, automatic }
public enum ScrollDismissesKeyboardMode: Sendable { case immediately, interactively, never }
public struct ContentTransition: Sendable { public static func numericText(countsDown: Bool = false) -> ContentTransition { .init() } ; public static let opacity = ContentTransition() }
@MainActor final class FixedNode: Wrap { let x: Bool, y: Bool; init(_ n: Node, _ x: Bool, _ y: Bool, _ e: EnvironmentValues) { self.x = x; self.y = y; super.init(n, e) }; override func size(_ p: P) -> CGSize { n.size(P(width: x ? nil : p.width, height: y ? nil : p.height)) } }
@MainActor final class AspectNode: Wrap { let k: CGFloat, m: ContentMode; init(_ n: Node, _ k: CGFloat, _ m: ContentMode, _ e: EnvironmentValues) { self.k = k; self.m = m; super.init(n, e) }
    override func size(_ p: P) -> CGSize { let w = p.width ?? (p.height.map { $0 * k } ?? 100), h = p.height ?? w / k; return w / h > k ? CGSize(width: h * k, height: h) : CGSize(width: w, height: w / k) } }

// MARK: toolbars and navigation

@MainActor @preconcurrency public protocol ToolbarContent { func items(_ e: EnvironmentValues) -> [BarItem] }
public struct BarItem { let place: ToolbarItemPlacement; let nodes: (EnvironmentValues) -> [Any] }
public struct ToolbarItem<C: View>: ToolbarContent { let p: ToolbarItemPlacement, c: C; public init(placement: ToolbarItemPlacement = .primaryAction, @ViewBuilder content: () -> C) { p = placement; c = content() }
    public func items(_ e: EnvironmentValues) -> [BarItem] { let c = c; return [BarItem(place: p) { _ in build(c, e) }] } }
public struct ToolbarItemGroup<C: View>: ToolbarContent { let p: ToolbarItemPlacement, c: C; public init(placement: ToolbarItemPlacement = .primaryAction, @ViewBuilder content: () -> C) { p = placement; c = content() }
    public func items(_ e: EnvironmentValues) -> [BarItem] { let c = c; return [BarItem(place: p) { _ in build(c, e) }] } }
public struct BarList: ToolbarContent { let k: [any ToolbarContent]; public func items(_ e: EnvironmentValues) -> [BarItem] { k.enumerated().flatMap { $1.items(e.down("\($0)")) } } }
@resultBuilder @MainActor public enum ToolbarContentBuilder { public static func buildBlock<T: ToolbarContent>(_ t: T) -> T { t }; public static func buildBlock<each T: ToolbarContent>(_ t: repeat each T) -> BarList { var k: [any ToolbarContent] = []; repeat k.append(each t); return BarList(k: k) }
    public static func buildIf<T: ToolbarContent>(_ t: T?) -> BarList { BarList(k: t.map { [$0] } ?? []) } }
@MainActor final class NavContext { var title = "", items: [BarItem] = [], hidden = false, dark = false, to: ((AnyHashable, EnvironmentValues) -> [Node])? }
public struct NavigationStack<C: View>: View, Prim { public typealias Body = Never; let last: () -> AnyHashable?, pop: () -> Void, c: C
    public init(@ViewBuilder root: () -> C) { last = { nil }; pop = {}; c = root() }
    public init<T: Hashable>(path: Binding<[T]>, @ViewBuilder root: () -> C) { last = { path.wrappedValue.last.map { AnyHashable($0) } }; pop = { path.wrappedValue.removeLast() }; c = root() }
    func nodes(_ e: EnvironmentValues) -> [Node] {
        let ctx = NavContext(), over = e.scene?.over.count ?? 0
        var n = build(c, e.down("root").with { $0.nav = ctx }), back = false
        if let l = last(), let to = ctx.to { e.scene?.over.removeSubrange(over...); let page = NavContext(); page.to = to; n = to(l, e.down("page").with { $0.nav = page }); ctx.title = page.title; ctx.items = page.items; ctx.hidden = page.hidden; ctx.dark = page.dark; back = true }
        let body = Pile(n, .top, e), pop = pop
        return [ctx.hidden ? body : NavNode(body, ctx, back ? pop : nil, e)]
    } }
@MainActor final class NavNode: Wrap { let c: NavContext, pop: (() -> Void)?; init(_ n: Node, _ c: NavContext, _ pop: (() -> Void)?, _ e: EnvironmentValues) { self.c = c; self.pop = pop; super.init(n, e) }
    override func draw(_ r: CGRect, _ o: Out) {
        let was = o.safe, bar: CGFloat = 50; o.safe = CGRect(x: was.minX, y: was.minY + bar, width: was.width, height: was.height - bar)
        n.draw(CGRect(x: r.minX, y: r.minY + bar, width: r.width, height: r.height - bar), o); o.safe = was
        let ink = c.dark ? Color.white : Color.black, y = r.minY + 3, e = e.with { $0.fg = .color(ink); $0.tintColor = ink; $0.font = .system(size: 17, weight: .medium); $0.button = nil }
        func glass(_ q: CGRect) { let p = Path(roundedRect: q, cornerRadius: 22); o.fill(p, .color(Color(white: c.dark ? 1 : 1, opacity: c.dark ? 0.16 : 0.9)), q, e); o.stroke(p, .color(Color(white: c.dark ? 1 : 0, opacity: c.dark ? 0.22 : 0.06)), StrokeStyle(lineWidth: 0.7), q, e) }
        if let pop { let q = CGRect(x: r.minX + 16, y: y, width: 44, height: 44); glass(q); let i = build(Image(systemName: "chevron.left"), e)[0]; i.draw(fit(i, q, .center), o); o.taps.append(("Back", q, pop)) }
        var left = r.minX + 16 + (pop == nil ? 0 : 52), right = r.maxX - 16
        for i in c.items { let k = i.nodes(e).compactMap { $0 as? Node }; if k.isEmpty { continue }
            let s = StackNode(k, .horizontal, 18, .center, .center, e), z = s.size(P(width: nil, height: 44)), w = max(44, z.width + 22)
            switch i.place { case .principal: s.draw(CGRect(x: r.midX - z.width / 2, y: y + 22 - z.height / 2, width: z.width, height: z.height), o)
            case .topBarLeading, .cancellationAction: let q = CGRect(x: left, y: y, width: w, height: 44); glass(q); s.draw(fit(s, q, .center), o); left += w + 8
            case .keyboard: break
            default: let q = CGRect(x: right - w, y: y, width: w, height: 44); glass(q); s.draw(fit(s, q, .center), o); right -= w + 8 } }
        if !c.title.isEmpty { let t = build(Text(c.title).font(.headline).lineLimit(1), e)[0]; t.draw(fit(t, CGRect(x: r.minX + 80, y: y, width: r.width - 160, height: 44), .center), o) }
    } }

// MARK: a phone

@MainActor final class SceneContext { var over: [(cover: Bool, e: EnvironmentValues, make: (EnvironmentValues) -> [Node], close: () -> Void)] = []; var detents: Set<PresentationDetent> = [.large], grab = false, sheetPaint: Paint? }
@MainActor public struct Phone {
    public var w: CGFloat, h: CGFloat, top: CGFloat, bottom: CGFloat, corner: CGFloat, wide: Bool
    public static let max = Phone(w: 440, h: 956, top: 62, bottom: 34, corner: 0, wide: false)
    public static let phone = Phone(w: 393, h: 852, top: 59, bottom: 34, corner: 0, wide: false), se = Phone(w: 375, h: 667, top: 20, bottom: 0, corner: 0, wide: false), pad = Phone(w: 1032, h: 1376, top: 24, bottom: 20, corner: 0, wide: true)
    /// Draws a screen until nothing changes any more.
    public func shoot<V: View>(_ v: V, scroll: CGFloat = 0, dark: Bool = true) -> (svg: String, out: Out) {
        var last: (String, Out)?
        for _ in 0..<6 {
            let r = pass(v, scroll, dark); last = r
            let todo = Memory.todo; Memory.todo = []; if todo.isEmpty { break }; todo.forEach { $0() }
        }
        return last!
    }
    private func pass<V: View>(_ v: V, _ scroll: CGFloat, _ dark: Bool) -> (String, Out) {
        Out.seed += 1; let o = Out(), scene = SceneContext(), all = CGRect(x: 0, y: 0, width: w, height: h)
        o.full = all; o.safe = CGRect(x: 0, y: top, width: w, height: h - top - bottom)
        var e = EnvironmentValues(); e.scene = scene; e.scrolled = scroll; e.horizontalSizeClass = wide ? .regular : .compact
        let root = one(v, e); root.draw(o.safe, o)
        var light = dark
        while !scene.over.isEmpty {
            let s = scene.over.removeFirst(); scene.over = []; scene.detents = [.large]; scene.grab = false; scene.sheetPaint = nil; o.taps = []; o.texts = []
            let n = s.make(s.e.with { $0.scene = scene; $0.nav = nil; $0.button = nil; $0.fg = .color(.black); $0.font = nil; $0.scrolled = scroll }), body = n.count == 1 ? n[0] : StackNode(n, .vertical, 8, .center, .center, e)
            if s.cover { o.full = all; o.safe = CGRect(x: 0, y: top, width: w, height: h - top - bottom); o.fill(Path(all), .color(.white), all, e); body.draw(fit(body, o.safe, .center), o); light = true; continue }
            o.fill(Path(all), .color(Color(white: 0, opacity: 0.35)), all, e)
            var tall = h - top - 10; if let d = scene.detents.first, scene.detents.count == 1 { switch d { case .medium: tall = h * 0.52; case .height(let x): tall = min(tall, x + bottom); case .fraction(let k): tall = h * k; case .large: break } }
            let sw = wide ? min(w, 712) : w, r = wide ? CGRect(x: (w - sw) / 2, y: (h - min(tall, 900)) / 2, width: sw, height: min(tall, 900)) : CGRect(x: 0, y: h - tall, width: w, height: tall)
            let i = o.id("s"); o.put("<clipPath id='\(i)'><path d='\(UnevenRoundedRectangle(topLeadingRadius: 30, bottomLeadingRadius: wide ? 30 : 0, bottomTrailingRadius: wide ? 30 : 0, topTrailingRadius: 30).path(in: r).d)'/></clipPath><g clip-path='url(#\(i))'>")
            o.fill(Path(r), scene.sheetPaint ?? .color(.white), r, e); o.full = r; o.safe = CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height - (wide ? 0 : bottom)); body.draw(fit(body, o.safe, .center), o)
            if scene.grab { let g = CGRect(x: r.midX - 18, y: r.minY + 6, width: 36, height: 5); o.fill(Path(roundedRect: g, cornerRadius: 2.5), .color(Color(white: 0.5, opacity: 0.5)), g, e) }
            o.put("</g>")
        }
        if top > 40 { // the clock and the bar at the foot, so the free space can be judged
            let c = Paint.color(light ? .white : .black); o.text("9:41", Font(name: nil, size: 17, w: .semibold), c, e, x: 52, base: 38)
            let b = CGRect(x: w - 60, y: 25, width: 25, height: 12.5); o.stroke(Path(roundedRect: b, cornerRadius: 4), .color((light ? Color.white : .black).opacity(0.5)), StrokeStyle(lineWidth: 1), b, e); o.fill(Path(roundedRect: b.insetBy(dx: 2, dy: 2), cornerRadius: 2.4), c, b, e)
            for i in 0..<4 { let t = CGFloat(5 + i * 2), q = CGRect(x: w - 92 + CGFloat(i) * 5, y: 37 - t, width: 3.4, height: t); o.fill(Path(roundedRect: q, cornerRadius: 1), c, q, e) }
        }
        if bottom > 0 && !wide { let q = CGRect(x: w / 2 - 70, y: h - 13, width: 140, height: 5); o.fill(Path(roundedRect: q, cornerRadius: 2.5), .color(Color(white: scene.sheetPaint == nil ? 0.1 : 1, opacity: 0.9)), q, e) }
        return ("<svg xmlns='http://www.w3.org/2000/svg' width='\(num(w))' height='\(num(h))' viewBox='0 0 \(num(w)) \(num(h))' style='display:block'>\(o.s.joined(separator: "\n"))</svg>", o)
    }
}
