# Changelog

## Unreleased

### Added

- `DocumentStyles`: a resource evidence test model behind
  `@_spi(ResourceEvidence)`, not a public contract (#13).
  `ResourceEvidence` records the face each font use actually got (exact,
  named preview substitute or unverifiable) and digests it with the style
  identity, mode and versions into an output key. Stored themes and
  `styleIdentity` are unchanged. `Examples/ResourceEvidenceClient` uses it
  from outside the package.
- `DocumentImport`: Word comments are read into `ImportedDocument.comments`
  (`ImportedComment`: author, initials, date, the text they refer to and
  their content); `ImportedInline.comment(id:)` marks where each one belongs.
- Content controls become form fields: `ImportedDocument.fields`
  (`ImportedField`: kind, title, tag, prompt, value, checkbox state, list
  choices). A control that still shows its prompt is read as
  `ImportedInline.field(_:)` instead of the prompt text.
- Lists keep their marker style and start number:
  `ImportedBlock.list(ordered:items:marker:)` with `ImportedListMarker`.
  Plain bullets and numbers from 1 stay `.automatic`; numbering styles a
  list can't show become decimal and are reported.
- `ImportNote.disposition`: approximated, kept as metadata, left out or
  unsupported.

### Source compatibility

- `ImportedInline` has the new cases `comment(id:)` and `field(_:)`:
  exhaustive switches over it need them or a `default`. Patterns that match
  `.list(ordered:items:)` need the third value `marker`.

## 0.8.1

### Fixed

- CSS: the image role styles block images only (alone in a paragraph or in a figure; no child combinator right after the scope, so hosts may wrap blocks). Inline images and formula images (`img.math`) keep their line box; vertical margins opened the line.
- Default sizes follow the body size and its unit: headings h1 to h5, figure captions, footnotes, task markers and inline code are scaled from the body (34/25/21/14/16/15 px at a 17 px body), and h6 takes the body size. Themes with a rem body, such as the reader presets, now scale throughout. Themes with a 17 px body resolve as before; other px bodies get proportional defaults.

## 0.8.0

- `DocumentStyles` format 4: the roles of the semantic profile v2
  (`inline-code`, `strikethrough`, `thematic-break`, task items and
  markers, table container, rows and body cells, `image`,
  `figure.caption`, `math.inline`, `math.display`, `diagram`, footnotes,
  diagnostics), `ThemePalette` resources with `paletteRef` on the diagram
  role, the `line-through` decoration and `measure` on figures. Themes are
  written in the oldest format that holds them; edits raise the format
  only as far as needed. `DocumentStyleRole` has new cases: exhaustive
  switches over it need a `default`.
- `DocumentStyleOverrides`: a document's theme choice and changes to its
  colors, fonts, scales and roles; `StyleTheme.applying(_:)` and
  `ResolvedTheme(_:overrides:)`.
- `ResolvedTheme.styleIdentity`, a digest of the effective theme for cache
  keys, and `ResolvedThemeMode.palette`.
- `CSSThemeProjector` and `TypstThemeProjector` style the new roles.
- `BuiltinThemes.readerPresets`: MarkDocs' Reader presets System,
  Editorial, Technical and Compact as themes; `BuiltinThemes.theme(_:)` and
  `ThemeLibrary.theme(named:)` find them.
- `ResolvedFont.systemFamily` (`system-ui`): the platform's interface font,
  written as `system-ui` in CSS and replaced by the generic fallbacks in
  Typst.
- Profile defaults that match SwiftUI-MD's native renderer: inline code in
  the code font at 0.88 of the body size on the code color, task markers
  in body ink on paper, tables without space above.

## 0.7.0

- `DocumentStyles`: theme edits on `StyleTheme` (`rename`, `setSummary`,
  `setColor`, `setAlias`, `setFont`, `setScale`, `updateStyle`), each
  keeping the theme valid or changing nothing, and `editableRoles`.
- New product `DocumentStylesUI`: `ThemeEditorView`, a SwiftUI theme editor
  for colors in light and dark, fonts, sizes and text styles, and
  `ThemePreview`, a sample page in a theme.

## 0.6.0

- `DocumentImport`: Word import. `DocxReader` reads a `.docx` into
  `ImportedDocument`, a neutral model of blocks and inline content: headings
  from outline levels and styles, lists from numbering, tables with merged
  cells, links, bookmarks, images, footnotes and endnotes, and equations
  converted from OMML to LaTeX. What it leaves out is listed in `notes`.
- `DocumentImport`: LaTeX import. `LaTeXReader` reads LaTeX without running
  TeX into the same model: sectioning (with chapters), text styles and
  switches, lists, `tabular` with `\multicolumn` and `\multirow`, figures
  with `\includegraphics`, footnotes, links, labels and references,
  citations as their keys, quotes, verbatim code, theorem-like environments,
  German `babel` shorthands and accents. Formulas stay LaTeX, with the
  definitions of the macros they use; text macros (`\newcommand`, `\def`)
  are expanded, and `\input`/`\include` read files next to the main file.

## 0.5.0

- `ProjectFiles`: project-wide find and replace. `ProjectSearchQuery` (case,
  whole words, regular expressions with `$1` in replacements),
  `ProjectSearch` (matches grouped by file with line and preview; open files'
  unsaved texts win over the disk) and `ProjectTextChanges` (writes
  replacements to files that are not open and undoes them, leaving alone
  files that changed since). `ProjectSearchMatcher.edit(in:with:)` gives one
  edit for an editor, so replacing in an open file is a single undo step.
- `ProjectArchive`: ZIP archives of project folders. `ProjectArchive`
  packs a folder (without hidden items) and unpacks an archive, such as a
  typst.app download, into a new folder, dropping `__MACOSX` and a single
  top folder. `ZipArchive` reads and writes stored and Deflate entries in
  memory with path, CRC and size checks against unsafe archives. Links the
  system zlib.

## 0.4.0

- `FontLibraryUI`: SwiftUI views of a font library for macOS and iPadOS:
  `FontLibraryView` (families, import, removal), `GoogleFontsView` and
  `FontFamilyDetailView` (specimen, faces, glyphs by Unicode block, metrics,
  languages, license; ported from MarkDocs' Font Studio), with the shared
  `FontLibraryModel`.
- `FontLibrary`: `FontLibraryIndex` (the faces of a library as JSON next to
  the font files, with import, removal and Google Fonts install) and
  `GoogleFontsBrowser` (catalog search, style names), moved from TypstDocs.

- `DocumentStyles`: document themes shared by the apps. A neutral theme
  model (fonts, colors for light and dark, backgrounds, scales and the style
  of each role) that reads MarkDocs' Theme Studio JSON, validation, the six
  built-in themes, a file-based `ThemeLibrary`, and projectors to a Typst
  module (`TypstThemeProjector`) and to CSS (`CSSThemeProjector`).

## 0.3.0

- `ProjectFiles`: the project folder model from CodeDocs and TypstDocs
  (`ProjectFolder`, `ProjectItem`, `FileSnapshot`, `ExternalChange`),
  `ProjectPath`, and `ProjectFileOperations` to create, rename, move, import,
  trash and delete files inside a project folder.

## 0.2.0

- `DocumentExport`: page selection, PDF rewrite and optimization, PNG and
  JPEG pages, Quartz filters and per-page file names, taken from Swift-MD's
  `SwiftMDExport` without its Markdown archive inventory.

## 0.1.0

- `FontLibrary`: font store, import, Google Fonts catalog, download and
  install with verified licenses, face analysis and Unicode blocks, taken from
  ViewMarkdown's Font Studio and freed of SwiftData and AppKit.
