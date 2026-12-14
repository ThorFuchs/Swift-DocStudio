# Swift-DocStudio

Building blocks shared by the document apps ViewMarkdown and TypstDocs:
fonts and export first, styles to follow. Each product stands alone, so an app
links only what it uses. The package has no dependencies.

## Products

| Product | What it does |
| --- | --- |
| `FontLibrary` | A private, content-addressed font library: import, Google Fonts with verified licenses, face analysis, Unicode blocks |
| `DocumentExport` | Format-agnostic PDF post-processing: page selection, optimization, PNG/JPEG pages, Quartz filters |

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

## DocumentExport

The export helpers work on PDF bytes that the app already made, with Typst,
WebKit or anything else. They never touch a live view.

```swift
import DocumentExport

let pdf = try session.compile().pdf
let output = try PDFOutputWriter.make(
    pdf, expectedPageCount: pageCount, selection: .ranges("1-3, 5"), optimization: .screen)
let pages = try PDFPageRasterizer.render(pdf, options: PDFRasterOptions(dpi: 144, encoding: .png))
let names = ExportFileNames.pages(
    base: "report", numbers: pages.map(\.number), pageCount: pageCount, pathExtension: "png")
```

- `ExportPageSelection` reads ranges such as `1-3, 5` and never clamps a
  page that is not there.
- `PDFOutputWriter` keeps the exact bytes for a whole, unoptimized document.
  Every rewrite is checked for page count, geometry, rotation and text.
- `PDFPageRasterizer` plans the pixel budget from the real crop boxes before
  it draws (72, 144, 300 or 600 DPI; 600 for one page only).
- `QuartzPDFOutput` applies the system's installed Quartz filters (macOS).
- `ExportFileNames` names one file per page so they sort in page order.

Page selection and file names work everywhere, including Linux. PDF writing
needs PDFKit, rasterizing Core Graphics and ImageIO.

## Requirements

Swift 6.2 or later; macOS 15, iOS 18 or visionOS 2. Linux for the parts above.

## License

Apache 2.0. `UnicodeBlocks-18.0.0.txt` is the Unicode Character Database's
`Blocks.txt`, under the [Unicode License](https://www.unicode.org/terms_of_use.html),
with its header intact.
