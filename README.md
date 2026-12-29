# Swift-DocStudio

> [!IMPORTANT]
> **This repository is archived and no longer maintained.** Its parts live on in two packages:
> [Swift-Style-Engine](https://github.com/ThorFuchs/Swift-Style-Engine) has the styles and the font library, and
> [Swift-DocumentKit](https://github.com/ThorFuchs/Swift-DocumentKit) has export, project folders and archives.

Building blocks shared by the document apps ViewMarkdown, TypstDocs and
CodeDocs: fonts, styles, export and project folders. Each product stands alone, so an app
links only what it uses. The package has no dependencies; `ProjectArchive`
links the system zlib.

## Products

| Product | What it does |
| --- | --- |
| `FontLibrary` | A private, content-addressed font library: import, Google Fonts with verified licenses, face analysis, Unicode blocks |
| `FontLibraryUI` | SwiftUI for the font library on Mac and iPad: families, Google Fonts, and a detail view with glyphs, metrics and license |
| `DocumentExport` | Format-agnostic PDF post-processing: page selection, optimization, PNG/JPEG pages, Quartz filters |
| `DocumentStyles` | Document themes: one model for every app, built-in themes, a theme library, and projectors to Typst and CSS |
| `DocumentStylesUI` | SwiftUI theme editor on Mac and iPad: colors in light and dark, fonts, sizes and text styles, with a live preview |
| `ProjectFiles` | Project folders: listing for a sidebar, external changes, file management (new, rename, move, import, Trash) and find and replace across files |
| `ProjectArchive` | ZIP archives: a project folder as ZIP, and a ZIP (such as a typst.app download) as a new project folder |
| `DocumentImport` | Reads Word (DOCX) and LaTeX documents into a neutral document model that each app writes in its own format |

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

`FontLibraryIndex` keeps the faces of a library as `faces.json` next to the
font files, for apps that don't keep them elsewhere.

## FontLibraryUI

The views of the font library, for macOS and iPadOS. An app makes one
`FontLibraryModel` and shares it between its windows:

```swift
import FontLibraryUI

let fonts = FontLibraryModel(application: "TypstDocs", keychainService: "com.thorfuchs.TypstDocs.google-fonts")

FontLibraryView(model: fonts)                       // families → FontFamilyDetailView
GoogleFontsView(model: fonts, query: "Literata")    // e.g. for a missing family
```

`fonts.revision` counts changes, so an app can rebuild what it made from the
fonts, such as a Typst font set. Library faces are registered for the app's
own process at launch, so each face shows in itself.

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

## ProjectFiles

The folder model of a project window, taken from CodeDocs, and the file
operations behind its sidebar. No UI, so it builds and tests on Linux.

```swift
import ProjectFiles

let items = try ProjectFolder.items(in: root)            // folders first, no .git or .DS_Store
let files = ProjectFileOperations(root: root)
let chapter = try files.createFile(named: "intro.typ", in: root)
let renamed = try files.rename(chapter, to: "Intro.typ")  // a case-only rename works too
try files.importItems(droppedURLs, into: root)           // "figure.png" → "figure 2.png" if taken
try files.moveToTrash(renamed)                           // throws where there is no Trash: offer delete(_:)

// Follow an open file or a setting when its folder is renamed.
let main = ProjectPath.moved("ch/main.typ", from: "ch", to: "chapters")  // "chapters/main.typ"
```

Every operation stays inside the project folder and never replaces an item:
a taken name throws `ProjectFileError.alreadyExists`, imports pick a free name
as the Finder does for copies. `FileSnapshot` and `ExternalChange` tell a
window when another app, or `git checkout`, changed an open file.

### Find and replace in a project

```swift
let query = ProjectSearchQuery("old", isCaseSensitive: false, matchesWholeWords: true)
// Open files are searched as their editors show them, saved or not.
let results = try ProjectSearch.search(query, in: root, open: [openPath: editorText])
for file in results.files {
    for match in file.matches { print(file.path, match.line, match.preview) }
}

// Open file: one edit for the text view, so it's a single undo step.
let edit = try query.matcher().edit(in: editorText, with: "new")

// Other files: written to disk, and undone with `inverse`.
let changes = try ProjectTextChanges.replacing(query, with: "new", inFiles: otherPaths, of: root)
try changes.write(in: root)
try changes.inverse.write(in: root)   // skips files that changed since
```

With `isRegularExpression`, the replacement can use `$1` for groups. Files
that aren't UTF-8 text or are larger than 4 MB are left out; a search stops
after 5,000 matches (`isTruncated`).

## DocumentStyles

A theme names fonts, colors for light and dark, backgrounds and scales, and
styles each role of a document with them: paper, body, headings 1 to 6,
paragraph, link, strong, emphasis, block quote, code block, table header,
lists and their markers. The JSON form is how the apps exchange themes; it
reads themes exported from MarkDocs' Theme Studio.

```swift
import DocumentStyles

let library = try ThemeLibrary.forApplication("TypstDocs/Themes")
let theme = library.allThemes()[0]                // the built-in "Petrol"
let resolved = try ResolvedTheme(theme)           // validated, defaults filled in

// Typst: a module with a `theme` function for a show rule.
let module = TypstThemeProjector.module(
    for: resolved, options: TypstThemeOptions(availableFamilies: families))
try module.source.write(to: projectRoot.appendingPathComponent("theme.typ"), atomically: true, encoding: .utf8)
// main.typ starts with TypstThemeProjector.importLines():
//   #import "theme.typ": theme
//   #show: theme

// HTML: a style sheet for the element that holds the document.
let css = CSSThemeProjector.stylesheet(for: resolved, mode: .dark, scope: "main")
```

Built-in themes are never written; `customizedCopy()` makes a personal theme
to edit, and `ThemeLibrary.save(_:)` stores it as its next revision. Pass the
families Typst can use as `availableFamilies`: a family that isn't available
is left out of the module, so Typst doesn't warn about it, and is listed in
`missingFamilies` for the app to offer a download. In Typst, lengths become
points (a CSS pixel is 0.75 pt) and the line length is left to the page.

### Rich content and document styles (format 4)

Format 4 adds the roles every view of a document needs beyond text, with
the same IDs as SwiftUI-MD's semantic style contract: `inline-code`,
`strikethrough`, `thematic-break`, task items and their markers, `table`
with its rows and body cells, `image`, `figure.caption`, `math.inline`,
`math.display`, `diagram`, `footnote`, `footnote.reference`,
`renderer-diagnostic` and `unsupported-content-placeholder`. A theme can
name a math font for the math roles and a `ThemePalette` for the colors of
a diagram's data series; without one, diagrams get the accent followed by
a fixed color-blind-safe set (`ResolvedThemeMode.palette`). A theme is
written in the oldest format that holds it, so themes without these parts
stay readable by older apps.

A document can choose a theme and change it, for example in its front
matter. `DocumentStyleOverrides` names only resources and roles of the
model; there is no way to pass CSS or Typst:

```swift
let overrides = try JSONDecoder().decode(DocumentStyleOverrides.self, from: frontMatterJSON)
let theme = library.theme(named: overrides.theme) ?? appTheme   // finding the theme is up to the app
let resolved = try ResolvedTheme(theme, overrides: overrides)
resolved.styleIdentity   // SHA-256 of the effective theme: key every cache by it
```

Every view gets its values from the same `ResolvedTheme`:
`CSSThemeProjector` (`.math.display`, `.diagram`, `figcaption`,
`--theme-palette-N`, …), `TypstThemeProjector` (inline `raw`, `strike`,
full-width `line`, tables, `math.equation`, `figure` of kind `image`,
`"md-diagram"` and `"md-math"`, footnotes, and a `palette` array in
`theme-colors`), and native renderers through their own projection.

### Editing themes

`StyleTheme` has the edits a theme editor needs: `rename`, `setSummary`,
`setColor(_:mode:hex:)`, `setAlias(_:to:)`, `setFont(_:family:fallback:)`,
`setScale(_:value:unit:)` and `updateStyle(_:_:)`. Each keeps the theme
valid or throws and changes nothing, and only personal themes can be
edited. Editing a color that follows another one gives it that color's
values first.

`DocumentStylesUI` puts them in a SwiftUI editor with a sample page:

```swift
import DocumentStylesUI

ThemeEditorView(theme: library.theme(id)!, families: fontFamilies) { edited in
    try library.save(edited)
}
```

## ProjectArchive

Packs a project folder into a ZIP archive and unpacks one into a new project
folder. Hidden items such as `.git` and `.DS_Store` stay out of archives;
unpacking drops `__MACOSX` and the one folder every entry is in, as in
`Thesis/main.typ`.

```swift
import ProjectArchive

let zip = try ProjectArchive.archive(folder: projectURL)
let contents = try ProjectArchive.unpack(downloaded, to: parent.appendingPathComponent("Thesis"))
contents.rootFolderName  // "Thesis" if the archive had one top folder
contents.filePaths       // ["chapters/intro.typ", "main.typ"]
```

`ZipArchive` reads and writes the archives in memory, stored or with
Deflate, and is safe for archives from anywhere: paths that leave the
archive (`../`, absolute), symbolic links, damaged data and zip bombs are
rejected or skipped (`ZipArchive.Limits`). ZIP64 and encrypted archives
aren't supported. Unpacking builds the folder next to its destination and
moves it into place, so it appears complete or not at all.

## DocumentImport

Reads a Word document (`.docx`) into `ImportedDocument`, a neutral model of
blocks (title, headings, paragraphs, quotes, code, lists, tables, equations,
page breaks) and inline content (styled text, links, images, footnotes,
equations). Each app turns the model into its own format, such as Typst or
Markdown. The reader is written in Swift on top of `ProjectArchive`; nothing
runs outside the app.

```swift
import DocumentImport

let document = try DocxReader.read(contentsOf: url)
document.title   // from the Title paragraph or the document properties
document.blocks  // [.title(...), .heading(level: 1, ...), .paragraph(...), ...]
document.media   // images by relationship ID, with file names
document.notes   // what was left out or simplified, each with a disposition
document.comments // reviewers' comments with author, date and the text they refer to
document.fields  // content controls as form fields, with title, tag and value
```

Headings come from outline levels and heading styles (also localized and
derived ones), lists from Word numbering with their marker style (bullets,
numbers, letters, Roman numerals) and start number, tables keep merged
cells, and equations (OMML) become LaTeX. Comments are kept beside the text,
and `.comment(id:)` marks where each one belongs. A content control that
still shows its prompt becomes `.field(...)` instead of the prompt text.
Headers and footers, text boxes, embedded objects and deleted tracked
changes are left out and reported in `notes`, where `disposition` says
whether a feature was approximated, kept as metadata, left out or isn't
supported.

`LaTeXReader` reads LaTeX into the same model, without running TeX. It
covers what most articles, theses and notes use: sections and chapters, text
styles, lists, tables with `\multicolumn` and `\multirow`, figures,
footnotes, links, labels and references, quotes, verbatim code and
theorem-like environments. Formulas stay LaTeX for the app to convert, with
the definitions of the macros they use; text macros are expanded.

```swift
let document = try LaTeXReader.read(contentsOf: mainTeX)  // \input files are read next to it
```

References become links named after their labels (LaTeX's numbers aren't
known without running TeX), citations keep their keys, and unknown commands
keep their text; all of this is listed in `notes`.
