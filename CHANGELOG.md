# Changelog

## Unreleased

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
