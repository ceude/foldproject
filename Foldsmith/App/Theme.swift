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
            .background(fill.opacity(on ? (c.isPressed ? 0.82 : 1) : 0.35), in: RoundedRectangle(cornerRadius: 14))
            .contentShape(Rectangle())
    }
}

/// The quieter one next to it.
struct Outline: ButtonStyle {
    var color = Theme.ink
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.ruler(20)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 18).frame(maxWidth: .infinity, minHeight: 54)
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(color.opacity(c.isPressed ? 0.5 : 0.28), lineWidth: 1.5) }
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
                let on = i.0 == value
                Button { Haptic.tick(); withAnimation(Theme.spring) { value = i.0 } } label: {
                    Text(i.1).font(.ruler(17, .semi, .subheadline)).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(on ? (onMat ? Theme.mat : Color.white) : (onMat ? Theme.onMat : Theme.ink))
                        .padding(.horizontal, 10).frame(maxWidth: onMat ? nil : .infinity, minHeight: 40)
                        .background { if on { RoundedRectangle(cornerRadius: 9).fill(onMat ? Color.white : Theme.ink) } }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .padding(3)
        .background(onMat ? Theme.matDeep.opacity(0.9) : Theme.wash, in: RoundedRectangle(cornerRadius: 12))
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
