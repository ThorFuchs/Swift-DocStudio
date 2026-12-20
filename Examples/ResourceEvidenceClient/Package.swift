// swift-tools-version: 6.2
import PackageDescription

// An isolated client of the resource evidence test model (issue #13). It
// imports only DocumentStyles from this repository by path: no font files,
// network access, UI or engine code.
let package = Package(
    name: "ResourceEvidenceClient",
    platforms: [.macOS(.v15)],
    dependencies: [.package(path: "../..")],
    targets: [
        .executableTarget(
            name: "ResourceEvidenceClient",
            dependencies: [.product(name: "DocumentStyles", package: "swift-docstudio")]
        )
    ],
    swiftLanguageModes: [.v6]
)
