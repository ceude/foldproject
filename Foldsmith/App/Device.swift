import SwiftUI
import UIKit

// Everything that needs UIKit. The preview on Linux has its own version of this file.

/// Text in the user's language, with arguments filled in.
func loc(_ key: String, _ args: String...) -> String { fill(Bundle.main.localizedString(forKey: key, value: nil, table: nil), args) }

@MainActor enum Haptic {
    private static let light = UISelectionFeedbackGenerator(), note = UINotificationFeedbackGenerator()
    static func tick() { light.selectionChanged() }
    static func done() { note.notificationOccurred(.success) }
}

@MainActor enum Device {
    static var version: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "" }
    /// Keeps the screen on while both hands are busy.
    static func awake(_ on: Bool) { UIApplication.shared.isIdleTimerDisabled = on }

    /// Prints the pages as they are. AirPrint offers the sizes the printer has; the one chosen in the app comes first.
    static func print(_ url: URL, _ name: String, _ sheet: Sheet) {
        let info = UIPrintInfo(dictionary: nil)
        info.jobName = "Foldsmith " + name
        info.outputType = .general
        let c = UIPrintInteractionController.shared
        c.printInfo = info
        c.printingItem = url
        let choose = PaperChoice(sheet)
        c.delegate = choose
        PaperChoice.now = choose
        guard var top = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController }).first else { return }
        while let next = top.presentedViewController { top = next }
        if UIDevice.current.userInterfaceIdiom == .pad, let v = top.view { c.present(from: CGRect(x: v.bounds.midX, y: v.bounds.maxY - 90, width: 1, height: 1), in: v, animated: true) }
        else { c.present(animated: true) }
    }
}

private final class PaperChoice: NSObject, UIPrintInteractionControllerDelegate {
    /// The controller does not keep its delegate.
    @MainActor static var now: PaperChoice?
    private let size: CGSize
    init(_ s: Sheet) { size = CGSize(width: s.size.x * 72 / 25.4, height: s.size.y * 72 / 25.4) }
    func printInteractionController(_ c: UIPrintInteractionController, choosePaper list: [UIPrintPaper]) -> UIPrintPaper { UIPrintPaper.bestPaper(forPageSize: size, withPapersFrom: list) }
}

/// Pictures for the preview on Linux are made at once; here they may take their time.
enum Preview { static let on = false }

extension Image {
    init(raster r: Raster) {
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
        guard let data = CGDataProvider(data: Data(r.px) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let i = CGImage(width: r.w, height: r.h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: r.w * 4, space: space, bitmapInfo: info, provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { self.init(uiImage: UIImage()); return }
        self.init(decorative: i, scale: 1)
    }
}

/// The system's share page: save to Files, AirDrop to the computer, open in the cutting app.
struct ShareSheet: UIViewControllerRepresentable {
    var file: SharedFile
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: [file.url], applicationActivities: nil) }
    func updateUIViewController(_ c: UIActivityViewController, context: Context) {}
}
