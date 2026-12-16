import Foundation

/// Packs a project folder into a ZIP archive and unpacks one into a new
/// project folder, such as a project downloaded from typst.app.
///
/// ```swift
/// let zip = try ProjectArchive.archive(folder: projectURL)
/// let project = try ProjectArchive.unpack(zip, to: documents.appendingPathComponent("Thesis"))
/// ```
public enum ProjectArchive {
    /// The contents of an archive, ready to become a project folder.
    public struct Contents: Sendable, Hashable {
        /// Files and folders with paths relative to the project root.
        public var entries: [ZipArchive.Entry]
        /// The name of the one folder every entry was in, which was removed
        /// from the paths, such as `Thesis` for `Thesis/main.typ`; `nil`
        /// if the entries were at the top of the archive.
        public var rootFolderName: String?

        /// The paths of the files, sorted.
        public var filePaths: [String] { entries.filter { !$0.isDirectory }.map(\.path).sorted() }
    }

    /// Whether a project path is left out of archives: anything whose name
    /// starts with `.`, such as `.git` or `.DS_Store`.
    public static func isHidden(_ path: String) -> Bool {
        path.split(separator: "/").contains { $0.hasPrefix(".") }
    }

    // MARK: Packing

    /// The files and folders of `folder` as archive entries, sorted by
    /// path. Hidden items (see ``isHidden(_:)``) and those `include`
    /// rejects are left out; symbolic links are never followed.
    public static func entries(
        of folder: URL, include: (_ path: String, _ isDirectory: Bool) -> Bool = { _, _ in true }
    ) throws -> [ZipArchive.Entry] {
        let keys: [URLResourceKey] = [
            .isDirectoryKey, .isSymbolicLinkKey, .isRegularFileKey, .contentModificationDateKey,
        ]
        let root = folder.standardizedFileURL.resolvingSymlinksInPath()
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: keys) else {
            throw CocoaError(.fileReadNoSuchFile, userInfo: [NSURLErrorKey: folder])
        }
        var entries: [ZipArchive.Entry] = []
        while let url = enumerator.nextObject() as? URL {
            let values = try url.resourceValues(forKeys: Set(keys))
            guard let path = relativePath(of: url, in: root) else { continue }
            let isDirectory = values.isDirectory == true && values.isSymbolicLink != true
            if isHidden(path) || !include(path, isDirectory) {
                if isDirectory { enumerator.skipDescendants() }
                continue
            }
            if values.isSymbolicLink == true { continue }
            if isDirectory {
                entries.append(.directory(path, modified: values.contentModificationDate))
            } else if values.isRegularFile == true {
                entries.append(.file(path, try Data(contentsOf: url), modified: values.contentModificationDate))
            }
        }
        // Folders with files inside need no entry of their own.
        let parents = Set(
            entries.flatMap { entry in
                let components = entry.path.split(separator: "/")
                return (1..<max(components.count, 1)).map { components.prefix($0).joined(separator: "/") }
            })
        return entries.filter { !$0.isDirectory || !parents.contains($0.path) }.sorted { $0.path < $1.path }
    }

    /// `folder` as a ZIP archive, with paths relative to the folder.
    public static func archive(
        folder: URL, include: (_ path: String, _ isDirectory: Bool) -> Bool = { _, _ in true }
    ) throws -> Data {
        try ZipArchive.write(entries(of: folder, include: include))
    }

    // MARK: Unpacking

    /// Reads an archive as a project: drops macOS metadata (`__MACOSX`,
    /// `.DS_Store`) and other hidden items, and removes the folder every
    /// entry is in, if there is one.
    public static func contents(of data: Data, limits: ZipArchive.Limits = .default) throws -> Contents {
        let entries = try ZipArchive.read(data, limits: limits).filter { entry in
            !entry.path.split(separator: "/").contains { $0 == "__MACOSX" || $0.hasPrefix(".") }
        }
        var paths = Set<String>()
        var files = Set<String>()
        for entry in entries {
            // A path that is both a file and a folder, or twice a file,
            // can't be unpacked faithfully.
            if !entry.isDirectory, !files.insert(entry.path).inserted {
                throw ZipArchive.Error.corrupt("\(entry.path) appears twice")
            }
            paths.insert(entry.path)
        }
        for file in files where paths.contains(where: { $0.hasPrefix(file + "/") }) {
            throw ZipArchive.Error.corrupt("\(file) is both a file and a folder")
        }

        let tops = Set(entries.map { String($0.path.split(separator: "/")[0]) })
        if tops.count == 1, let top = tops.first,
            entries.contains(where: { $0.path.hasPrefix(top + "/") }),
            !entries.contains(where: { !$0.isDirectory && $0.path == top })
        {
            let stripped = entries.compactMap { entry -> ZipArchive.Entry? in
                guard entry.path != top else { return nil }
                var copy = entry
                copy.path = String(entry.path.dropFirst(top.count + 1))
                return copy
            }
            return Contents(entries: stripped, rootFolderName: top)
        }
        return Contents(entries: entries, rootFolderName: nil)
    }

    /// Writes `contents` as a new folder at `destination`, which must not
    /// exist yet. The folder appears complete or not at all: it is built
    /// next to `destination` and then moved into place.
    @discardableResult
    public static func write(_ contents: Contents, to destination: URL) throws -> URL {
        let manager = FileManager.default
        guard !manager.fileExists(atPath: destination.path) else {
            throw CocoaError(.fileWriteFileExists, userInfo: [NSURLErrorKey: destination])
        }
        let parent = destination.deletingLastPathComponent()
        let staging = parent.appendingPathComponent(".\(destination.lastPathComponent).unpacking-\(UUID().uuidString)")
        try manager.createDirectory(at: staging, withIntermediateDirectories: true)
        do {
            for entry in contents.entries {
                guard let path = try ZipArchive.normalize(entry.path) else { continue }
                let url = path.split(separator: "/").reduce(staging) { $0.appendingPathComponent(String($1)) }
                if entry.isDirectory {
                    try manager.createDirectory(at: url, withIntermediateDirectories: true)
                } else {
                    try manager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try entry.data.write(to: url)
                }
                if let modified = entry.modified {
                    try? manager.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
                }
            }
            try manager.moveItem(at: staging, to: destination)
        } catch {
            try? manager.removeItem(at: staging)
            throw error
        }
        return destination
    }

    /// Unpacks an archive into a new project folder at `destination`.
    @discardableResult
    public static func unpack(_ data: Data, to destination: URL, limits: ZipArchive.Limits = .default) throws
        -> Contents
    {
        let contents = try contents(of: data, limits: limits)
        try write(contents, to: destination)
        return contents
    }

    private static func relativePath(of url: URL, in root: URL) -> String? {
        // Don't resolve the file itself: a symbolic link must keep its own
        // path. The enumerator may report /private/var for a root of /var.
        let file = url.standardizedFileURL.path
        let base = root.path.hasSuffix("/") ? root.path : root.path + "/"
        let alternate = base.hasPrefix("/private/") ? String(base.dropFirst("/private".count)) : "/private" + base
        for prefix in [base, alternate] where file.hasPrefix(prefix) && file.count > prefix.count {
            return String(file.dropFirst(prefix.count))
        }
        return nil
    }
}
