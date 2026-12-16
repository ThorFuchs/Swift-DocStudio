# Changelog

## Unreleased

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
