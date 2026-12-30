import SwiftUI

struct HomeView: View {
    @Environment(Library.self) private var library
    @Environment(Shop.self) private var shop
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var curtain = Curtain()
    @State private var path: [Project] = []
    @State private var settings = false
    @State private var pay = false
    /// The shelves somebody has opened, or closed where they are open from the start.
    @State private var moved: Set<Shelf> = HomeView.first
    @State private var touched: Set<Shelf> = []
    /// The boxes somebody has kept lie open, or have done so before.
    @State private var kept = false
    @State private var seen = false
    /// The boxes have left the top of the screen, and the question that stands below them reaches the clock.
    @State private var past = false
    @State private var posts = Posts()

    var body: some View {
        NavigationStack(path: $path) {
            GeometryReader { g in
                let e = g.safeAreaInsets, screen = CGSize(width: g.size.width, height: g.size.height + e.top + e.bottom)
                // where the edge of a sheet comes to lie when it is opened: its tab stands right below the clock
                let high: CGFloat = e.top + 6 + Card.tab
                ScrollView {
                    VStack(spacing: 0) {
                        table(screen, e.top)
                        Lifted(by: curtain.up ? 0 : Double(screen.height)) { sheets(g.size.width) }
                    }
                    .offset(y: -HomeView.down)
                }
                .scrollIndicators(.hidden)
                .scrollDisabled(!curtain.up)
                .ignoresSafeArea(edges: .top)
                // what shows when the page is pulled further than it goes
                .background { beyond.ignoresSafeArea() }
                .onChange(of: high, initial: true) { _, h in posts.high = h }
                .onAppear { rehearse() }
            }
            // keeps the clock readable while the sheets pass under it
            .overlay(alignment: .top) { Color.clear.frame(height: 0).background(Theme.mat).opacity(past ? 1 : 0) }
            .overlay { if !curtain.up { Color.clear.contentShape(Rectangle()).onTapGesture { curtain.skip() }.ignoresSafeArea().accessibilityHidden(true) } }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Project.self) { StudioView($0) }
        }
        .tint(Theme.ink)
        .sheet(isPresented: $settings) { SettingsView() }
        .sheet(isPresented: $pay) { PaywallView() }
        .onAppear { curtain.begin(calm: calm) }
    }

    /// Shows a lower part of the page, for the pictures: -down 900
    private static var down: CGFloat {
        #if DEBUG
        return CGFloat(UserDefaults.standard.double(forKey: "down"))
        #else
        return 0
        #endif
    }
    /// Opens a shelf from the start, for the pictures: -shelf gift
    private static var first: Set<Shelf> {
        #if DEBUG
        return Set((UserDefaults.standard.string(forKey: "shelf") ?? "").split(separator: ",").compactMap { Shelf(rawValue: String($0)) })
        #else
        return []
        #endif
    }
    /// Taps on shelves by itself, one after the other, for a film of it: -tap gift,gift,paper -pace 3
    private func rehearse() {
        #if DEBUG
        let taps = (UserDefaults.standard.string(forKey: "tap") ?? "").split(separator: ",").map(String.init)
        if taps.isEmpty { return }
        let pace = UserDefaults.standard.double(forKey: "pace")
        Task { @MainActor in
            while !curtain.up { try? await Task.sleep(for: .milliseconds(100)) }
            for t in taps {
                try? await Task.sleep(for: .seconds(pace > 0 ? pace : 3)); mark("tap \(t)")
                if let s = Shelf(rawValue: t) { move(s, opens: !moved.contains(s)) } else { turnKept() }
            }
        }
        #endif
    }
    private func open(_ p: Project) { Haptic.tick(); path.append(p) }
    private func open(_ f: Fit) { open(Project(spec: f.spec, art: Catalog.art(f.style))) }
    private func drop(_ b: Project) { withAnimation(Theme.spring) { library.boxes.removeAll { $0.id == b.id } } }
    private var beyond: some View {
        // the opening is still coming up over it: until it is over nothing but the table may show through
        let foot: Color = shop.unlocked && curtain.over ? Card.of(Shelf.allCases.last ?? .paper).color : Theme.mat
        return VStack(spacing: 0) { Theme.mat; foot }
    }

    /// The table with the boxes on it, the name of the app above and the question in front.
    private func table(_ screen: CGSize, _ bar: CGFloat) -> some View {
        let wide = screen.width > 560, tall: CGFloat = wide ? 736 : 626 * screen.width / 390
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                NameView(shown: curtain.named).dynamicTypeSize(...DynamicTypeSize.xLarge)
                Spacer(minLength: 12)
                Button { settings = true } label: {
                    Sliders().stroke(Color.white, style: StrokeStyle(lineWidth: 1.8, lineCap: .round)).frame(width: 25, height: 25).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(Press()).accessibilityLabel(loc("settings.title")).opacity(curtain.up ? 1 : 0)
            }
            .padding(.leading, Theme.side).padding(.trailing, 12).padding(.top, bar + 2)
            Spacer(minLength: 0)
            Lifted(by: curtain.up ? 0 : 26) { FitRow { (f: Fit) in open(f) }.padding(.bottom, Card.tab + 24) }
                .opacity(curtain.up ? 1 : 0)
        }
        .frame(maxWidth: .infinity).frame(height: tall)
        .background(alignment: .top) { TableView(curtain: curtain, screen: screen) }
        .background {
            GeometryReader { q in Color.clear.onChange(of: q.frame(in: .global).maxY < bar + 150) { _, gone in withAnimation(.easeOut(duration: 0.2)) { past = gone } } }
        }
    }

    private func sheets(_ wide: CGFloat) -> some View {
        VStack(spacing: 0) {
            if !library.boxes.isEmpty {
                Post(posts: posts, shelf: nil).frame(height: 1).padding(.bottom, -1).accessibilityHidden(true)
                mine(wide)
            }
            ForEach(Shelf.allCases, id: \.self) { s in
                Post(posts: posts, shelf: s).frame(height: 1).padding(.bottom, -1).accessibilityHidden(true)
                shelf(s, wide)
            }
            if !shop.unlocked { offer }
        }
    }

    private func shelf(_ s: Shelf, _ wide: CGFloat) -> some View {
        let shown = ShelfView.wide(wide) != moved.contains(s), n: Int = ShelfView.boxes(s).count
        let turn: () -> Void = { move(s, opens: !shown) }
        return CardSheet(title: loc("shelf." + s.rawValue), card: Card.of(s), count: n, open: shown, toggle: turn) {
            ShelfView(shelf: s, width: wide, mirrored: (Shelf.allCases.firstIndex(of: s) ?? 0) % 2 == 1, open: shown, whole: shown || touched.contains(s), toggle: turn) { open(Catalog.fresh($0)) }
        }
    }
    /// Opens or closes a shelf. One that opens comes to the top of the screen, or most of it would open out of sight.
    private func move(_ s: Shelf, opens: Bool) {
        Haptic.tick(); touched.insert(s)
        withAnimation(calm ? nil : Theme.slide) {
            if moved.contains(s) { moved.remove(s) } else { moved.insert(s) }
        }
        if opens { Task { @MainActor in posts.raise(s, calm: calm) } }
    }

    private func mine(_ wide: CGFloat) -> some View {
        CardSheet(title: loc("home.mine"), card: Card.mine, count: library.boxes.count, open: kept, toggle: turnKept) {
            OwnShelf(boxes: library.boxes, width: wide, open: kept, whole: kept || seen, toggle: turnKept, pick: open, drop: drop)
        }
    }
    private func turnKept() {
        let opens = !kept
        Haptic.tick(); seen = true
        withAnimation(calm ? nil : Theme.slide) { kept = opens }
        if opens { Task { @MainActor in posts.raise(nil, calm: calm) } }
    }

    private var offer: some View {
        let label: String = shop.price.map { loc("pay.buy", $0) } ?? loc("home.unlock", "\(Catalog.all.count)")
        return VStack(alignment: .leading, spacing: 0) {
            Text(loc("pay.title", "\(Catalog.all.count)")).font(.funnel(31, .title)).foregroundStyle(.white).fixedSize(horizontal: false, vertical: true).frame(maxWidth: 340, alignment: .leading).accessibilityAddTraits(.isHeader)
            Text(loc("pay.once")).font(.body).foregroundStyle(Theme.onMat).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
            Button { pay = true } label: { Text(label) }.buttonStyle(Solid(fill: Theme.sun, text: Theme.ink)).frame(maxWidth: 460).padding(.top, 22)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.side).padding(.top, 26).padding(.bottom, 34)
        .background(Theme.mat, ignoresSafeAreaEdges: [])
        .overlay(alignment: .top) { CardEdge().offset(y: -10) }
    }
}

/// Moves everything in it as one piece. Left alone, SwiftUI moves each text on its own, and the words arrive before the card they are printed on.
struct Lifted<C: View>: View, Animatable {
    var by: Double
    @ViewBuilder var content: C
    var animatableData: Double { get { by } set { by = newValue } }
    var body: some View { content.geometryGroup().offset(y: CGFloat(by)) }
}

/// Two sliders, for the settings.
private struct Sliders: Shape {
    func path(in r: CGRect) -> Path {
        let k: CGFloat = r.width / 24, round: CGFloat = 2.6 * k
        var p = Path()
        for l in [(4.0, 13.0, 8.0), (19.0, 20.0, 8.0), (4.0, 5.0, 16.0), (11.0, 20.0, 16.0)] {
            p.move(to: CGPoint(x: r.minX + l.0 * k, y: r.minY + l.2 * k)); p.addLine(to: CGPoint(x: r.minX + l.1 * k, y: r.minY + l.2 * k))
        }
        for c in [CGPoint(x: 16, y: 8), CGPoint(x: 8, y: 16)] {
            p.addEllipse(in: CGRect(x: r.minX + c.x * k - round, y: r.minY + c.y * k - round, width: round * 2, height: round * 2))
        }
        return p
    }
}

/// "What goes in?" is how most people think of a box, so it comes before the shapes.
struct FitRow: View {
    var pick: (Fit) -> Void
    static let first = ["poker", "soap", "candle", "jewellery", "macarons", "tshirt", "book", "cake20", "mug", "earrings", "shoes", "a6", "wine", "giftcard", "cookies", "teabags", "babyshoes", "cupcake", "seeds", "records", "sleeved60"]
    private static let fits: [Fit] = first.compactMap { (n: String) -> Fit? in Fits.all.first { $0.name == n } }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(loc("home.fits")).font(.funnel(25, .title)).foregroundStyle(.white).padding(.horizontal, Theme.side).accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Self.fits, id: \.self) { f in
                        Button { pick(f) } label: {
                            Text(loc("fit." + f.name)).font(.funnel(16, .subheadline)).foregroundStyle(Theme.onMat).lineLimit(1)
                                .padding(.horizontal, 17).frame(minHeight: 44)
                                .background(Theme.matDeep, in: RoundedRectangle(cornerRadius: 9))
                        }
                        .buttonStyle(Press())
                    }
                }
                .padding(.horizontal, Theme.side)
            }
            .scrollIndicators(.hidden)
        }
    }
}

/// The colour of a sheet, what is written on it, and how far from the left its tab sits.
struct Card: Sendable {
    var paper: RGB, ink: RGB, at: CGFloat
    var color: Color { Color(rgb: paper) }
    /// How tall the tabs are.
    static let tab: CGFloat = 50
    static let mine = Card(paper: RGB(0xC3D9D1), ink: RGB(0x14342D), at: 22)
    static func of(_ s: Shelf) -> Card {
        switch s {
        case .gift: Card(paper: RGB(0xEAB4A8), ink: RGB(0x4A1C1C), at: 22)
        case .shape: Card(paper: RGB(0xE9D09C), ink: RGB(0x43300F), at: 130)
        case .shop: Card(paper: RGB(0xA9BFA6), ink: RGB(0x1C3324), at: 70)
        case .food: Card(paper: RGB(0xF19878), ink: RGB(0x4A1A0C), at: 120)
        case .party: Card(paper: RGB(0xF2BF3F), ink: RGB(0x43300A), at: 170)
        case .paper: Card(paper: RGB(0x93BFDC), ink: RGB(0x12304A), at: 50)
        case .home: Card(paper: RGB(0xC4B4E4), ink: RGB(0x2A1D4C), at: 100)
        case .letters: Card(paper: RGB(0x9CCFC0), ink: RGB(0x10362D), at: 40)
        case .numbers: Card(paper: RGB(0xF0A6B4), ink: RGB(0x4B1424), at: 140)
        }
    }
}

/// A sheet of coloured card that lies on the one before. Its tab carries the title.
struct CardSheet<C: View>: View {
    var title: String
    var card: Card
    /// How many boxes there are on it.
    var count: Int? = nil
    /// Whether all of it can be seen. Closed, the next sheet lies on its lower part.
    var open = true
    var toggle: (() -> Void)? = nil
    @ViewBuilder var content: C
    private var name: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Text(title).font(.funnel(25, .title)).lineLimit(1).minimumScaleFactor(0.6)
            if let count { Text(verbatim: "\(count)").font(.funnel(25, .title)).lineLimit(1).opacity(0.62).layoutPriority(1) }
            if toggle != nil { Image(systemName: "chevron.down").font(.system(size: 15, weight: .bold)).rotationEffect(.degrees(open ? 180 : 0)) }
        }
        .padding(.horizontal, 32).padding(.top, 4).frame(height: Card.tab)
        .background { Flap().fill(card.color).shadow(color: Color.black.opacity(0.2), radius: 5, y: -2) }
        .contentShape(Rectangle())
    }
    @ViewBuilder private var tab: some View {
        if let toggle {
            Button(action: toggle) { name }.buttonStyle(.plain)
                .accessibilityLabel(title).accessibilityValue(open ? loc("home.less") : loc("home.all", "\(count ?? 0)"))
        } else { name.accessibilityElement(children: .combine) }
    }
    var body: some View {
        VStack(spacing: -1) {
            HStack(spacing: 0) {
                // the tab keeps its place as long as the words fit
                Spacer(minLength: 12).frame(maxWidth: card.at)
                tab.accessibilityAddTraits(.isHeader).layoutPriority(1)
                Spacer(minLength: 12)
            }
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            content
                .frame(maxWidth: .infinity).padding(.bottom, open ? Card.tab + 26 : 0)
                .background(card.color, ignoresSafeAreaEdges: [])
        }
        .foregroundStyle(Color(rgb: card.ink))
        .background(alignment: .top) { CardEdge().padding(.top, Card.tab - 10) }
        .padding(.top, -Card.tab)
        // it slides in one piece; its name would otherwise be drawn anew on the way and be missing for a moment
        .geometryGroup()
    }
}

/// One part of the catalogue: a large box with smaller ones beside it, and the rest in rows below.
/// While it is closed, as on a phone from the start, the first of them stand close together as in a shop window, without their names, and the next sheet lies on the rest. When it opens each goes to its place.
struct ShelfView: View {
    var shelf: Shelf
    var width: CGFloat
    /// The large box stands on the right.
    var mirrored: Bool
    var open: Bool
    /// The rows that are covered are only made when they are first needed.
    var whole: Bool
    var toggle: () -> Void
    var pick: (StyleID) -> Void

    static func boxes(_ s: Shelf) -> [StyleID] { Catalog.all.filter { $0.shelf == s }.map(\.id) }
    static func wide(_ w: CGFloat) -> Bool { w > 700 }
    /// How many stand in two rows next to the large one. Four are shown two by two.
    static func beside(_ n: Int, _ w: CGFloat) -> Int {
        let most: Int = w > 900 ? 8 : wide(w) ? 6 : 2
        if n == 4 && !wide(w) { return 0 }
        // one or two are not left alone in a row of their own
        return wide(w) && n - 1 - most < 3 ? n - 1 : min(most, n - 1)
    }
    /// The rows below, as even as they can be, the longer ones first.
    static func rows(_ n: Int, _ w: CGFloat) -> [Int] {
        if n == 4 && !wide(w) { return [2, 2] }
        let left: Int = n - 1 - beside(n, w), most: Int = w > 900 ? 6 : wide(w) ? 5 : 3
        guard left > 0 else { return [] }
        let lines: Int = (left + most - 1) / most
        return (0..<lines).map { (i: Int) -> Int in left / lines + (i < left % lines ? 1 : 0) }
    }
    /// Letters and numbers stand in their order in even rows, and so close together that they need no names.
    private var signs: Bool { shelf == .letters || shelf == .numbers }
    private var abreast: Int { shelf == .numbers ? 5 : width > 900 ? 9 : Self.wide(width) ? 7 : 4 }
    private func beside(_ n: Int) -> Int { signs ? 0 : Self.beside(n, width) }
    private func rows(_ n: Int) -> [Int] { signs ? stride(from: 0, to: n, by: abreast).map { min(abreast, n - $0) } : Self.rows(n, width) }
    /// How much is left of a closed sheet. The tab of the next one takes the lower part; nothing lies on the last.
    private var peek: CGFloat { (shelf == Shelf.allCases.last ? 18 : Card.tab) + (Self.wide(width) ? 174 : 120) }
    /// Where a box stands in the window: half of them at the back, the others in the gaps in front.
    struct Spot: Sendable { var x: CGFloat, foot: CGFloat, room: CGSize }
    static let window = "window"
    private func spot(_ i: StyleID) -> Spot? {
        let all: [StyleID] = Self.boxes(shelf), n: Int = min(Self.most(width), all.count)
        guard !open, let k = all.firstIndex(of: i), k < n else { return nil }
        return Self.spot(k, (0..<n).map { signs ? Seat(k: $0, row: $0 % 2, x: CGFloat($0)) : seat($0, all.count) }, width, mirrored && !signs)
    }
    /// So many can be seen in the window.
    static func most(_ w: CGFloat) -> Int { wide(w) ? 10 : 6 }
    /// `all`: where the boxes of the window stand when the sheet is open. They keep that order, so that none has to pass another on its way.
    static func spot(_ k: Int, _ all: [Seat], _ width: CGFloat, _ mirrored: Bool) -> Spot {
        let wide = Self.wide(width), n: Int = all.count, seats: [Seat] = all.sorted { ($0.row, $0.k) < ($1.row, $1.k) }
        let half: Int = (n + 1) / 2, front: Bool = seats[half...].contains { $0.k == k }
        let line: [Seat] = Array(front ? seats[half...] : seats[..<half]).sorted { $0.x < $1.x }
        let j: Int = line.firstIndex { $0.k == k } ?? 0, first: Int = mirrored ? n - 2 * line.count + (front ? 0 : 1) : front ? 1 : 0
        let big: CGFloat = wide ? 1.45 : 1, left: CGFloat = 54 * big, step: CGFloat = (width - 2 * left - 4) / CGFloat(max(3, n - 1))
        return Spot(x: left + step * CGFloat(first + 2 * j), foot: (front ? 108 : 87) * big, room: CGSize(width: (front ? 90 : 96) * big, height: (front ? 68 : 74) * big))
    }
    /// The place of a box on the open sheet: its row, and how far to the right. Of two in one column the lower one counts as further out.
    struct Seat { var k: Int, row: Int, x: CGFloat }
    private func seat(_ k: Int, _ n: Int) -> Seat {
        let side: Int = beside(n), s = split(side)
        if side > 0, k == 0 { return Seat(k: k, row: 0, x: mirrored ? width - s.big / 2 : s.big / 2) }
        if k <= side, side > 0 {
            let r: Int = (k - 1) / s.columns, c: Int = (k - 1) % s.columns, x: CGFloat = (mirrored ? 0 : s.big) + s.cell * (CGFloat(c) + 0.5)
            return Seat(k: k, row: r, x: x + (mirrored ? -1 : 1) * CGFloat(r))
        }
        var r = 0, i: Int = k - (side > 0 ? side + 1 : 0)
        let rows: [Int] = rows(n)
        while r < rows.count - 1, i >= rows[r] { i -= rows[r]; r += 1 }
        return Seat(k: k, row: 2 + r, x: cell(rows, r) * (CGFloat(i) + 0.5))
    }
    /// How the large box and the columns of small ones share the width.
    private func split(_ others: Int) -> (columns: Int, big: CGFloat, cell: CGFloat) {
        let columns: Int = max(1, (others + 1) / 2), big: CGFloat = width * (columns == 1 ? 0.57 : 0.34)
        return (columns, big, (width - big) / CGFloat(columns))
    }
    private func cell(_ rows: [Int], _ r: Int) -> CGFloat { width / CGFloat(signs ? abreast : Self.wide(width) ? max(5, rows[0]) : rows[r]) }

    var body: some View {
        let all: [StyleID] = Self.boxes(shelf), side: Int = beside(all.count), rows: [Int] = rows(all.count)
        let from: Int = side > 0 ? side + 1 : 0
        VStack(spacing: 0) {
            Drape(open: open, peek: peek) {
                VStack(spacing: 0) {
                    if side > 0 { lead(all[0], Array(all[1...side])) }
                    // the window needs the first six
                    ForEach(whole ? Array(rows.indices) : Array(rows.indices.prefix(side > 0 ? 1 : 2)), id: \.self) { r in row(all, rows, r, from) }
                }
            }
            .coordinateSpace(.named(Self.window))
            .allowsHitTesting(open).accessibilityHidden(!open)
            .overlay { if !open { Color.clear.contentShape(Rectangle()).onTapGesture(perform: toggle).accessibilityHidden(true) } }
        }
    }
    private func lead(_ first: StyleID, _ others: [StyleID]) -> some View {
        let (columns, big, cell) = split(others.count)
        // on a phone it stands as high as the small ones, so that it looks out as well while the sheet is covered
        let tall = Self.wide(width), room = CGSize(width: big * 0.84, height: tall ? 262 : 216)
        let hero = box(first, tall ? room : CGSize(width: room.width, height: Self.tallest([first], room)), .large, big, side: !mirrored)
        let small = VStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { (r: Int) in
                HStack(alignment: .top, spacing: 0) {
                    ForEach(0..<columns, id: \.self) { (c: Int) in
                        let i: Int = r * columns + c
                        if i < others.count { box(others[i], CGSize(width: cell * 0.7, height: tall ? 104 : 88), .small, cell, side: mirrored && c == 0) }
                        else { Color.clear.frame(width: cell, height: 1) }
                    }
                }
            }
        }
        return HStack(alignment: tall ? .center : .top, spacing: 0) { if mirrored { small; hero.zIndex(-1) } else { hero; small } }
    }
    private func row(_ all: [StyleID], _ rows: [Int], _ r: Int, _ start: Int) -> some View {
        let from: Int = start + rows[..<r].reduce(0, +), these: [StyleID] = Array(all[from..<(from + rows[r])])
        let wide = Self.wide(width), cell: CGFloat = cell(rows, r), two = rows[r] == 2 && !wide && !signs
        let room = CGSize(width: min(cell * 0.78, 190), height: two ? 128 : 100), tall: CGFloat = signs ? Self.lowest(all, room) : Self.tallest(these, room)
        return HStack(alignment: .top, spacing: 0) {
            ForEach(these, id: \.self) { i in box(i, CGSize(width: room.width, height: tall), two ? .middle : .small, cell, side: i == these.first) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func box(_ i: StyleID, _ room: CGSize, _ size: ShelfBox.Size, _ cell: CGFloat, side: Bool) -> some View {
        Button { pick(i) } label: { ShelfBox(style: i, room: room, size: size, side: side, named: open, spot: spot(i)) }.buttonStyle(Press()).frame(width: cell)
            // as high as it needs to be: a name is never made smaller to save a line
            .fixedSize(horizontal: false, vertical: true)
    }
    /// How high all of them can be alike.
    private static func lowest(_ all: [StyleID], _ room: CGSize) -> CGFloat {
        all.map { (i: StyleID) -> CGFloat in let p = Plate.of(i.rawValue); return p.high * room.width / p.wide }.min() ?? room.height
    }
    private static func tallest(_ these: [StyleID], _ room: CGSize) -> CGFloat {
        these.map { (i: StyleID) -> CGFloat in let p = Plate.of(i.rawValue); return p.high * p.fit(room) }.max() ?? room.height
    }
}

/// A box on its sheet, and its name below.
struct ShelfBox: View {
    enum Size { case large, middle, small }
    var style: StyleID
    var room: CGSize
    var size: Size
    /// It stands at the edge of the screen.
    var side: Bool
    /// Its name can be read.
    var named: Bool
    /// Its place in the window while the sheet is closed.
    var spot: ShelfView.Spot?
    @Environment(Shop.self) private var shop
    var body: some View {
        let name: CGFloat = size == .large ? 23 : size == .middle ? 18 : 16, left: CGFloat = side ? Theme.side + 2 : 12, free = !shop.unlocked && Catalog.info(style).free
        VStack(alignment: .leading, spacing: 0) {
            picture.frame(maxWidth: .infinity).padding(.top, size == .large ? 26 : 22)
            VStack(alignment: .leading, spacing: 1) {
                if style.sign == nil { Text(style.title).font(.funnel(name, size == .small ? .subheadline : .headline)).lineLimit(size == .small ? 2 : 1).minimumScaleFactor(0.7).multilineTextAlignment(.leading) }
                if free { Text(loc("home.free")).font(.subheadline.weight(.medium)).opacity(0.82) }
            }
            .padding(.leading, left).padding(.trailing, 6).padding(.top, size == .large ? 18 : 12).padding(.bottom, 6)
            .opacity(named ? 1 : 0).animation(named ? .easeOut(duration: 0.22).delay(0.24) : .easeOut(duration: 0.1), value: named)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine).accessibilityLabel(free ? style.title + ", " + loc("home.free") : style.title)
        .accessibilityHint(shop.can(style) ? "" : loc("home.locked"))
    }
}

extension ShelfBox {
    private var picture: some View {
        let p = Plate.of(style.rawValue), k: CGFloat = p.fit(room), to: ShelfView.Spot? = spot
        let less: CGFloat = to.map { min($0.room.width / (p.wide * k), $0.room.height / (p.high * k)) } ?? 1
        // the rows of signs are low: without this the next ones would look out beside the tab that lies on them
        return PlateView(name: style.rawValue).frame(width: room.width, height: room.height).opacity(style.sign == nil || named || to != nil ? 1 : 0)
            .visualEffect { c, g in
                let f: CGRect = g.frame(in: .named(ShelfView.window)), by: CGFloat = to.map { $0.x - f.midX } ?? 0, up: CGFloat = to.map { $0.foot - f.maxY } ?? 0
                return c.scaleEffect(less, anchor: .bottom).offset(x: by, y: up)
            }
    }
}

/// What somebody has kept, the newest first. Closed, the last few stand in the window, however many there are.
struct OwnShelf: View {
    var boxes: [Project]
    var width: CGFloat
    var open: Bool
    /// All of them have been needed before.
    var whole: Bool
    var toggle: () -> Void
    var pick: (Project) -> Void
    var drop: (Project) -> Void
    private var columns: Int { max(2, Int(width / 190)) }
    private func seat(_ k: Int) -> ShelfView.Seat {
        let c: Int = k % columns, r: Int = k / columns, out: CGFloat = c * 2 < columns ? -1 : 1
        return ShelfView.Seat(k: k, row: r, x: width / CGFloat(columns) * (CGFloat(c) + 0.5) + out * CGFloat(r))
    }
    var body: some View {
        let n: Int = min(ShelfView.most(width), boxes.count), front: Int = (n + columns - 1) / columns, lines: Int = whole ? (boxes.count + columns - 1) / columns : front
        Drape(open: open, peek: Card.tab + (ShelfView.wide(width) ? 174 : 120)) {
            VStack(alignment: .leading, spacing: 0) {
                // The boxes in the window are always there: their rows are lower than the closed window, where a lazy stack would leave them out.
                rows(0..<front, n)
                // Each has a picture of its own to be taken: of the others, only those that come into sight are.
                if lines > front { LazyVStack(alignment: .leading, spacing: 0) { rows(front..<lines, n) } }
            }
            .padding(.top, 14)
        }
        .coordinateSpace(.named(ShelfView.window))
        .allowsHitTesting(open).accessibilityHidden(!open)
        .overlay { if !open { Color.clear.contentShape(Rectangle()).onTapGesture(perform: toggle).accessibilityHidden(true) } }
    }
    private func rows(_ r: Range<Int>, _ n: Int) -> some View {
        ForEach(r, id: \.self) { r in
            HStack(alignment: .top, spacing: 0) {
                ForEach(boxes[min(boxes.count, r * columns)..<min(boxes.count, (r + 1) * columns)]) { b in box(b, n) }
            }
        }
    }
    private func box(_ b: Project, _ n: Int) -> some View {
        let k: Int = boxes.firstIndex { $0.id == b.id } ?? 0, spot: ShelfView.Spot? = open || k >= n ? nil : ShelfView.spot(k, (0..<n).map(seat), width, false)
        return Button { pick(b) } label: { OwnBox(project: b, named: open, spot: spot) }.buttonStyle(Press())
            .contextMenu { Button(loc("home.delete"), role: .destructive) { drop(b) } }
            .frame(width: width / CGFloat(columns))
    }
}

/// A box somebody has kept, as they made it.
struct OwnBox: View {
    var project: Project
    var named: Bool
    var spot: ShelfView.Spot?
    @Environment(Library.self) private var library
    var body: some View {
        let info = Catalog.info(project.spec.style), stand = Stand(project.spec, project.art, fold: info.shown(project.spec))
        VStack(alignment: .leading, spacing: 1) {
            StillPhoto(stands: [stand], camera: Camera(yaw: info.yaw, pitch: 24 + info.tilt), top: 10, side: 40, bottom: 16, margin: 0.09, fade: 34)
                // room for the shadow on both sides
                .frame(width: 244, height: 164)
                .visualEffect { [spot] c, g in
                    // the box itself fills 134 by 113 points of the picture at most, and stands 28 above its lower edge
                    let less: CGFloat = spot.map { min($0.room.width / 134, $0.room.height / 113) } ?? 1, f: CGRect = g.frame(in: .named(ShelfView.window))
                    return c.scaleEffect(less, anchor: .bottom).offset(x: spot.map { $0.x - f.midX } ?? 0, y: spot.map { $0.foot - f.maxY + 28 * less } ?? 0)
                }
                .padding(.horizontal, -40)
            words.opacity(named ? 1 : 0).animation(named ? .easeOut(duration: 0.22).delay(0.24) : .easeOut(duration: 0.1), value: named)
        }
        .frame(width: 164).padding(.bottom, 14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
    private var words: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(project.spec.style.title).font(.funnel(18, .headline)).lineLimit(1).minimumScaleFactor(0.7).padding(.leading, 14)
            Text(library.unit.full(Rigs.outside(project.spec))).font(.subheadline).lineLimit(1).minimumScaleFactor(0.6).padding(.leading, 14).opacity(0.82)
        }
    }
}

extension Fit { var spec: BoxSpec {
    var s = Catalog.info(style).start
    s.w = w; s.h = h; if d > 0 { s.d = d }
    if style == .gift { s.lid = min(h * 0.6, 40) }
    return Limits.fix(s)
} }
