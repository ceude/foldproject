import Foundation

/// Puts the arguments into a text: %1$@, %2$@ in any order, or plain %@ one after the other.
func fill(_ text: String, _ args: [String]) -> String {
    var s = text
    for (i, a) in args.enumerated() { s = s.replacingOccurrences(of: "%\(i + 1)$@", with: a) }
    for a in args { if let r = s.range(of: "%@") { s.replaceSubrange(r, with: a) } }
    return s
}
