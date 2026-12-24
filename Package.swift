// swift-tools-version:5.9
import PackageDescription

// The box geometry (Foldsmith/Core) as a package, so it builds and is tested without a Mac: `swift test`.
// The app itself is Foldsmith.xcodeproj, which compiles the same files directly.
var targets: [Target] = [
    .target(name: "FoldCore", path: "Foldsmith/Core"),
    // the opening of the app and its other pictures: arranged here, drawn by foldtool, carried by the app as files
    .target(name: "Film", dependencies: ["FoldCore"], path: "tools/film"),
    .executableTarget(name: "foldtool", dependencies: ["FoldCore", "Film"], path: "tools/foldtool"),
    .testTarget(name: "FoldCoreTests", dependencies: ["FoldCore", "Film"], path: "Tests/FoldCoreTests"),
]
#if os(Linux)
// Draws the app's own screens without a Mac, with a small stand-in for SwiftUI. See README.md.
targets += [
    .target(name: "SwiftUI", path: "tools/preview/SwiftUI"),
    .executableTarget(name: "preview", dependencies: ["SwiftUI"], path: "tools/preview/app"),
]
#endif
let package = Package(name: "FoldCore", targets: targets)
