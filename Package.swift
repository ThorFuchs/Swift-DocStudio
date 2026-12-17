// swift-tools-version: 6.2
import PackageDescription

// Building blocks shared by the document apps: ViewMarkdown, TypstDocs and
// CodeDocs.
// Each product stands alone, so an app links only what it uses.
let package = Package(
    name: "Swift-DocStudio",
    platforms: [.macOS(.v15), .iOS(.v18), .visionOS(.v2)],
    products: [
        .library(name: "FontLibrary", targets: ["FontLibrary"]),
        .library(name: "FontLibraryUI", targets: ["FontLibraryUI"]),
        .library(name: "DocumentExport", targets: ["DocumentExport"]),
        .library(name: "ProjectFiles", targets: ["ProjectFiles"]),
        .library(name: "DocumentStyles", targets: ["DocumentStyles"]),
        .library(name: "DocumentStylesUI", targets: ["DocumentStylesUI"]),
        .library(name: "ProjectArchive", targets: ["ProjectArchive"]),
        .library(name: "DocumentImport", targets: ["DocumentImport"]),
    ],
    targets: [
        .target(
            name: "FontLibrary",
            resources: [.copy("Resources/UnicodeBlocks-18.0.0.txt")]
        ),
        .testTarget(name: "FontLibraryTests", dependencies: ["FontLibrary"]),
        .target(name: "FontLibraryUI", dependencies: ["FontLibrary"]),
        .target(name: "DocumentExport"),
        .testTarget(name: "DocumentExportTests", dependencies: ["DocumentExport"]),
        .target(name: "ProjectFiles"),
        .testTarget(name: "ProjectFilesTests", dependencies: ["ProjectFiles"]),
        .target(name: "DocumentStyles"),
        .testTarget(name: "DocumentStylesTests", dependencies: ["DocumentStyles"]),
        .target(name: "DocumentStylesUI", dependencies: ["DocumentStyles"]),
        // zlib ships with every Apple platform and Linux distribution.
        .systemLibrary(name: "CZlib", providers: [.apt(["zlib1g-dev"])]),
        .target(name: "ProjectArchive", dependencies: ["CZlib"]),
        .testTarget(name: "ProjectArchiveTests", dependencies: ["ProjectArchive"]),
        .target(name: "DocumentImport", dependencies: ["ProjectArchive"]),
        .testTarget(
            name: "DocumentImportTests",
            dependencies: ["DocumentImport", "ProjectArchive"],
            resources: [.copy("Fixtures")]
        ),
    ],
    swiftLanguageModes: [.v6]
)
