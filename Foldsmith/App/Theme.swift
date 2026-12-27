import SwiftUI

/// A cutting mat, white paper on it, and the two inks of the packaging trade: magenta for cuts, cyan for creases.
enum Theme {
    static let table = RGB(0x1B5A50)
    static let mat = Color(rgb: table)
    static let matDeep = Color(rgb: RGB(0x13463E))
    static let matLine = Color(rgb: RGB(0x3C8377))
    static let onMat = Color(rgb: RGB(0xD7EEE6))
    static let ink = Color(rgb: RGB(0x15201E))
    static let soft = Color(rgb: RGB(0x5A6865))
    static let line = Color(rgb: RGB(0xDAE2DF))
    static let wash = Color(rgb: RGB(0xEFF4F2))
    static let cut = Color(rgb: RGB(0xE6007E))
    static let sun = Color(rgb: RGB(0xFFD84A))
    static let crease = Color(rgb: RGB(0x009FE3))

    static let spring = Animation.spring(response: 0.4, dampingFraction: 0.86)
    /// Sheets of card that slide over each other.
    static let slider = Spring(response: 0.52, dampingRatio: 0.94)
    static let slide = Animation.spring(slider)
    /// Side margin of every page.
    static let side: CGFloat = 20
}

extension Color { init(rgb c: RGB) { self.init(red: c.r, green: c.g, blue: c.b) } }

extension Font {
    enum Cut: String { case regular = "Regular", medium = "Medium" }
    /// Headings, the names of the boxes, measures and buttons. Everything longer is in the system's own type.
    static func funnel(_ size: CGFloat, _ style: Font.TextStyle = .title2, _ cut: Cut = .medium) -> Font { .custom("FunnelDisplay-" + cut.rawValue, size: size, relativeTo: style) }
}

/// The black button at the foot of a page.
struct Solid: ButtonStyle {
    var fill = Theme.ink, text = Color.white
    @Environment(\.isEnabled) private var on
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.funnel(19)).foregroundStyle(text).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 18).frame(maxWidth: .infinity, minHeight: 56)
            .background(fill.opacity(strength(c.isPressed)), in: RoundedRectangle(cornerRadius: 12))
            .contentShape(Rectangle())
    }
    private func strength(_ down: Bool) -> Double {
        if !on { return 0.35 }
        return down ? 0.82 : 1
    }
}

/// The quieter one next to it.
struct Outline: ButtonStyle {
    var color = Theme.ink
    func makeBody(configuration c: Configuration) -> some View {
        let edge: Double = c.isPressed ? 0.5 : 0.28
        return c.label.font(.funnel(19)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 18).frame(maxWidth: .infinity, minHeight: 56)
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(color.opacity(edge), lineWidth: 1.5) }
            .contentShape(Rectangle())
    }
}

/// A tab die-cut out of a sheet of card, with a sloping shoulder on both sides.
struct Flap: Shape {
    func path(in r: CGRect) -> Path {
        let a: CGFloat = r.minX, b: CGFloat = r.maxX, y: CGFloat = r.minY
        var p = Path()
        p.move(to: CGPoint(x: a, y: r.maxY)); p.addLine(to: CGPoint(x: a + 13, y: y + 6))
        p.addQuadCurve(to: CGPoint(x: a + 21, y: y), control: CGPoint(x: a + 15, y: y))
        p.addLine(to: CGPoint(x: b - 21, y: y))
        p.addQuadCurve(to: CGPoint(x: b - 13, y: y + 6), control: CGPoint(x: b - 15, y: y))
        p.addLine(to: CGPoint(x: b, y: r.maxY)); p.closeSubpath()
        return p
    }
}

/// What a sheet of card throws on the one it lies on, just above its edge.
struct CardEdge: View {
    var body: some View { LinearGradient(colors: [Color.black.opacity(0), Color.black.opacity(0.13)], startPoint: .top, endPoint: .bottom).frame(height: 10).accessibilityHidden(true) }
}

/// Gives way a little when touched.
struct Press: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View { c.label.opacity(c.isPressed ? 0.6 : 1).contentShape(Rectangle()) }
}

/// One of a few words. The chosen one is inked.
struct Choice<T: Hashable>: View {
    var items: [(T, String)]
    @Binding var value: T
    var onMat = false
    var body: some View {
        HStack(spacing: 2) {
            ForEach(items, id: \.0) { i in
                Button { pick(i.0) } label: { word(i.1, i.0 == value) }
                    .buttonStyle(.plain).chosen(i.0 == value)
            }
        }
        .padding(3)
        .background(groove, in: RoundedRectangle(cornerRadius: 12))
    }
    private var groove: Color { onMat ? Theme.matDeep.opacity(0.9) : Theme.wash }
    private var plate: Color { onMat ? Color.white : Theme.ink }
    private func letters(_ on: Bool) -> Color {
        if on { return onMat ? Theme.mat : Color.white }
        return onMat ? Theme.onMat : Theme.ink
    }
    private func pick(_ v: T) { Haptic.tick(); withAnimation(Theme.spring) { value = v } }
    private func word(_ t: String, _ on: Bool) -> some View {
        let wide: CGFloat? = onMat ? nil : CGFloat.infinity
        return Text(t).font(.funnel(16, .subheadline)).lineLimit(1).minimumScaleFactor(0.7)
            .foregroundStyle(letters(on))
            .padding(.horizontal, 10).frame(maxWidth: wide, minHeight: 40)
            .background { if on { RoundedRectangle(cornerRadius: 9).fill(plate) } }
            .contentShape(Rectangle())
    }
}

/// A word to tap in a row of words: things that go in, sizes of paper.
struct Chip: View {
    var text: String
    var on: Bool
    var side: CGFloat = 16
    var tall: CGFloat = 44
    var body: some View {
        let ink: Color = on ? Color.white : Theme.ink, plate: Color = on ? Theme.ink : Theme.wash
        Text(text).font(.funnel(16, .subheadline)).foregroundStyle(ink).lineLimit(1)
            .padding(.horizontal, side).frame(minHeight: tall)
            .background(plate, in: RoundedRectangle(cornerRadius: 9))
            .frame(minHeight: 44)
    }
}

extension View {
    /// Tells VoiceOver which one of several is chosen.
    func chosen(_ on: Bool) -> some View {
        let traits: AccessibilityTraits = on ? .isSelected : []
        return accessibilityAddTraits(traits)
    }
}

/// The lines of the mat: thin every step, stronger every fifth.
struct MatLines: Shape {
    var step: CGFloat = 26
    var every = 1
    func path(in r: CGRect) -> Path {
        var p = Path()
        guard step > 1 else { return p }
        let gap = step * CGFloat(every)
        var x = r.minX
        while x <= r.maxX { p.move(to: CGPoint(x: x, y: r.minY)); p.addLine(to: CGPoint(x: x, y: r.maxY)); x += gap }
        var y = r.minY
        while y <= r.maxY { p.move(to: CGPoint(x: r.minX, y: y)); p.addLine(to: CGPoint(x: r.maxX, y: y)); y += gap }
        return p
    }
}

struct Mat3: View { // the empty mat behind a box
    var step: CGFloat = 26
    var body: some View {
        ZStack {
            Theme.mat
            MatLines(step: step).stroke(Theme.matLine.opacity(0.42), lineWidth: 0.5)
            MatLines(step: step, every: 5).stroke(Theme.matLine.opacity(0.85), lineWidth: 0.8)
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// A heading on white paper.
struct Head: View {
    var text: String
    init(_ t: String) { text = t }
    var body: some View { Text(text).font(.funnel(19, .headline)).foregroundStyle(Theme.ink).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader) }
}
