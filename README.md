# Foldsmith

Box templates in any size, for iPhone and iPad: set what goes in, watch the box fold in 3D, print the template or cut it.

- `Foldsmith/Core` drafts the boxes, folds them, photographs them and writes PDF, SVG and DXF. No UIKit, so it builds and tests on Linux: `swift test`
- `Foldsmith/App` is the SwiftUI app
- `tools/strings` holds all texts in seven languages; run `python3 tools/strings/build.py` after changing them
- `tools/gen_xcodeproj.py` writes the Xcode project; run it after adding or removing files
- `tools/foldtool` makes pictures and files from the command line: `swift run -c release foldtool sheet out`
- `release` has the TestFlight guide, store texts and the privacy page

## Photographs of the boxes

`Core/Photo.swift` works out every picture on the processor, without SceneKit or Metal: thickness of the paper, rounded folds, worn creases, soft shadows and light bounced between the walls. Moving pictures are quick and a little soft, a still one is sharp. `App/Darkroom.swift` decides which one is shown.

`tools/film` arranges the opening and the other groups of boxes, and measures that nothing goes through anything else. `tools/art.py` draws them and every box alone into `Foldsmith/Pictures`, so the app never has to draw a picture before it can show one. Run it again after changing how boxes look.

`tools/yule` is the New Year film for TikTok, drawn by Blender (`pip install bpy openexr opencolorio scipy pillow`). `foldtool mesh <work folder>/mesh` writes the real boxes with all steps of folding, `shots.py` puts them under the tree and draws, `film.py` adds blinking lamps, words and sound. The toy car and the chair are sample models by Khronos (CC0).

## Preview on Linux

`tools/preview` draws the app's screens without a Mac. It has its own small module named `SwiftUI`: the real source files in `Foldsmith/App` are compiled against it, laid out by SwiftUI's rules and written as web pages, which Chromium turns into pictures. Inter stands in for SF Pro and Lucide for SF Symbols. It is good for checking layout, texts and languages. It does not replace a build in Xcode; `.github/workflows/screens.yml` makes that one.
