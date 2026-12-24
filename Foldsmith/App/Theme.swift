import SwiftUI

/// A cutting mat, white paper on it, and the two inks of the packaging trade: magenta for cuts, cyan for creases.
enum Theme {
    static let mat = Color(rgb: RGB(0x1E5F56))
    static let matDeep = Color(rgb: RGB(0x174C45))
    static let matLine = Color(rgb: RGB(0x3C8377))
    static let onMat = Color(rgb: RGB(0xD7EEE6))
    static let ink = Color(rgb: RGB(0x15201E))
    static let soft = Color(rgb: RGB(0x5A6865))
    static let line = Color(rgb: RGB(0xDAE2DF))
    static let wash = Color(rgb: RGB(0xEFF4F2))
    static let cut = Color(rgb: RGB(0xE6007E))
    static let crease = Color(rgb: RGB(0x009FE3))

    static let spring = Animation.spring(response: 0.4, dampingFraction: 0.86)
    /// Side margin of every page.
    static let side: CGFloat = 20
}

extension Color { init(rgb c: RGB) { self.init(red: c.r, green: c.g, blue: c.b) } }

extension Font {
    enum Cut: String { case medium = "Medium", semi = "SemiBold" }
    /// Headings and measures.
    static func ruler(_ size: CGFloat, _ cut: Cut = .semi, _ style: Font.TextStyle = .title2) -> Font { .custom("BarlowSemiCondensed-" + cut.rawValue, size: size, relativeTo: style) }
}

/// The black button at the foot of a page.
struct Solid: ButtonStyle {
    var fill = Theme.ink, text = Color.white
    @Environment(\.isEnabled) private var on
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.ruler(20)).foregroundStyle(text).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 18).frame(maxWidth: .infinity, minHeight: 54)
            .background(fill.opacity(strength(c.isPressed)), in: RoundedRectangle(cornerRadius: 14))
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
        return c.label.font(.ruler(20)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 18).frame(maxWidth: .infinity, minHeight: 54)
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(color.opacity(edge), lineWidth: 1.5) }
            .contentShape(Rectangle())
    }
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
        return Text(t).font(.ruler(17, .semi, .subheadline)).lineLimit(1).minimumScaleFactor(0.7)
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
    var side: CGFloat = 12
    var tall: CGFloat = 36
    var body: some View {
        let ink: Color = on ? Color.white : Theme.ink, plate: Color = on ? Theme.ink : Theme.wash
        Text(text).font(.ruler(17, .medium, .subheadline)).foregroundStyle(ink).lineLimit(1)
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
    var body: some View { Text(text).font(.ruler(20, .semi, .headline)).foregroundStyle(Theme.ink).frame(maxWidth: .infinity, alignment: .leading).accessibilityAddTraits(.isHeader) }
}
