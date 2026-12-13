# Swift-DocStudio

Building blocks shared by the document apps ViewMarkdown and TypstDocs:
fonts first, styles and export to follow. Each product stands alone, so an app
links only what it uses. The package has no dependencies.

## Products

| Product | What it does |
| --- | --- |
| `FontLibrary` | A private, content-addressed font library: import, Google Fonts with verified licenses, face analysis, Unicode blocks |

## FontLibrary

The library keeps font files in a folder of its own, each named by its
SHA-256. Faces are plain values (`FontFace`); where an app keeps them, such as
in SwiftData, is up to the app. Importing never installs a font system-wide.

```swift
import FontLibrary

let store = try FontAssetStore.forApplication("TypstDocs/Fonts")
let faces = try store.importFile(at: url, knownFaceIDs: Set(known.map(\.id))) { newFaces in
    // Save the new faces. If this throws, the stored file is removed again.
}
```

For Typst, hand the font bytes to the compiler:

```swift
let project = TypstProject(main: "main.typ", files: files, fonts: store.fontData(for: faces))
```

Google Fonts needs a Developer API key, kept with `GoogleFontsKeychain`. A face
is downloaded only after its family's license was found in google/fonts and
checked; `GoogleFontsInstaller` stores the license and a receipt next to the
font.

`FontDetailAnalyzer` reads coverage and metrics of a library face or a system
font, and `FontUnicodeBlocks` names the Unicode 18 blocks.

On Linux everything builds and the storage, Google Fonts and Unicode parts
work; reading fonts needs Core Text, so it is Apple platforms only.

## Requirements

Swift 6.2 or later; macOS 15, iOS 18 or visionOS 2. Linux for the parts above.

## License

Apache 2.0. `UnicodeBlocks-18.0.0.txt` is the Unicode Character Database's
`Blocks.txt`, under the [Unicode License](https://www.unicode.org/terms_of_use.html),
with its header intact.
