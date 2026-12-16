import CZlib
import Foundation

/// Reads and writes ZIP archives in memory.
///
/// Entries are stored or compressed with Deflate, the two methods every ZIP
/// tool writes. ZIP64, encryption, multi-disk archives and other compression
/// methods are rejected with ``ZipArchive/Error``. Reading checks every
/// path, size and CRC, so an archive from anywhere can be read safely: see
/// ``ZipArchive/Limits``.
///
/// ```swift
/// let data = try ZipArchive.write([.file("main.typ", Data("= Hello".utf8))])
/// let entries = try ZipArchive.read(data)
/// ```
public enum ZipArchive {
    /// One file or folder in an archive.
    public struct Entry: Sendable, Hashable {
        /// The path inside the archive, such as `chapters/intro.typ`, with
        /// `/` between components and no trailing `/`.
        public var path: String
        /// Whether the entry is a folder.
        public var isDirectory: Bool
        /// The file contents; empty for a folder.
        public var data: Data
        /// When the entry was last modified, to the nearest two seconds.
        public var modified: Date?

        /// Creates an entry.
        public init(path: String, isDirectory: Bool = false, data: Data = Data(), modified: Date? = nil) {
            self.path = path
            self.isDirectory = isDirectory
            self.data = data
            self.modified = modified
        }

        /// A file entry.
        public static func file(_ path: String, _ data: Data, modified: Date? = nil) -> Entry {
            Entry(path: path, data: data, modified: modified)
        }

        /// A folder entry.
        public static func directory(_ path: String, modified: Date? = nil) -> Entry {
            Entry(path: path, isDirectory: true, modified: modified)
        }
    }

    /// Bounds applied while reading, against archives that unpack to far
    /// more than they look like (zip bombs).
    public struct Limits: Sendable, Hashable {
        /// Maximum number of entries.
        public var maximumEntries: Int
        /// Maximum unpacked bytes of all entries together.
        public var maximumBytes: Int
        /// Maximum ratio of unpacked to packed bytes of one entry, checked
        /// for entries over 1 MiB.
        public var maximumRatio: Int

        /// 10 000 entries, 1 GiB and a ratio of 200: generous for any
        /// document project.
        public static let `default` = Limits(maximumEntries: 10_000, maximumBytes: 1 << 30, maximumRatio: 200)

        /// Creates limits.
        public init(maximumEntries: Int, maximumBytes: Int, maximumRatio: Int) {
            self.maximumEntries = maximumEntries
            self.maximumBytes = maximumBytes
            self.maximumRatio = maximumRatio
        }
    }

    /// Why an archive couldn't be read or written.
    public enum Error: Swift.Error, Sendable, Equatable, CustomStringConvertible {
        /// The data isn't a ZIP archive, or it is damaged.
        case corrupt(String)
        /// The archive uses a feature this reader doesn't support, such as
        /// ZIP64, encryption or another compression method.
        case unsupported(String)
        /// An entry has a path that is absolute or leaves the archive, such
        /// as `../secret`.
        case unsafePath(String)
        /// The archive is larger than ``Limits`` allow.
        case tooLarge(String)
        /// An entry's contents don't match its checksum.
        case checksumMismatch(String)

        public var description: String {
            switch self {
            case .corrupt(let detail): "The archive is damaged: \(detail)"
            case .unsupported(let detail): "The archive uses an unsupported feature: \(detail)"
            case .unsafePath(let path): "The archive contains an unsafe path: \(path)"
            case .tooLarge(let detail): "The archive is too large: \(detail)"
            case .checksumMismatch(let path): "The archive entry \(path) is damaged."
            }
        }
    }

    // MARK: Writing

    /// Writes `entries` as a ZIP archive. Files are compressed with Deflate
    /// unless that doesn't make them smaller.
    ///
    /// Paths are written as given, in UTF-8; folders get a trailing `/`.
    public static func write(_ entries: [Entry]) throws -> Data {
        guard entries.count < 0xFFFF else { throw Error.unsupported("more than 65 534 entries need ZIP64") }
        var output = Data()
        var central = Data()
        for entry in entries {
            let name = Data((entry.isDirectory ? entry.path + "/" : entry.path).utf8)
            guard name.count <= 0xFFFF else { throw Error.unsupported("path longer than 65 535 bytes") }
            let crc = entry.isDirectory ? 0 : crc32(of: entry.data)
            var method: UInt16 = 0
            var payload = entry.data
            if !entry.isDirectory, !entry.data.isEmpty, let compressed = try deflate(entry.data),
                compressed.count < entry.data.count
            {
                method = 8
                payload = compressed
            }
            guard output.count < 0xFFFF_FFFF, payload.count < 0xFFFF_FFFF, entry.data.count < 0xFFFF_FFFF else {
                throw Error.unsupported("archives over 4 GiB need ZIP64")
            }
            let (time, date) = dosDateTime(entry.modified ?? Date())
            let offset = UInt32(output.count)

            output.append(le32: 0x0403_4b50)
            output.append(le16: 20)  // version needed: 2.0
            output.append(le16: utf8Flag)
            output.append(le16: method)
            output.append(le16: time)
            output.append(le16: date)
            output.append(le32: crc)
            output.append(le32: UInt32(payload.count))
            output.append(le32: UInt32(entry.data.count))
            output.append(le16: UInt16(name.count))
            output.append(le16: 0)
            output.append(name)
            output.append(payload)

            central.append(le32: 0x0201_4b50)
            central.append(le16: 3 << 8 | 20)  // made by: Unix, 2.0
            central.append(le16: 20)
            central.append(le16: utf8Flag)
            central.append(le16: method)
            central.append(le16: time)
            central.append(le16: date)
            central.append(le32: crc)
            central.append(le32: UInt32(payload.count))
            central.append(le32: UInt32(entry.data.count))
            central.append(le16: UInt16(name.count))
            central.append(le16: 0)  // extra
            central.append(le16: 0)  // comment
            central.append(le16: 0)  // disk
            central.append(le16: 0)  // internal attributes
            let mode: UInt32 = entry.isDirectory ? 0o040755 : 0o100644
            central.append(le32: mode << 16 | (entry.isDirectory ? 0x10 : 0))
            central.append(le32: offset)
            central.append(name)
        }
        guard output.count < 0xFFFF_FFFF, central.count < 0xFFFF_FFFF else {
            throw Error.unsupported("archives over 4 GiB need ZIP64")
        }
        let centralOffset = UInt32(output.count)
        output.append(central)
        output.append(le32: 0x0605_4b50)
        output.append(le16: 0)
        output.append(le16: 0)
        output.append(le16: UInt16(entries.count))
        output.append(le16: UInt16(entries.count))
        output.append(le32: UInt32(central.count))
        output.append(le32: centralOffset)
        output.append(le16: 0)
        return output
    }

    // MARK: Reading

    /// Reads every entry of a ZIP archive.
    ///
    /// Paths are normalized: `\` becomes `/`, a leading `./` and empty
    /// components are dropped, and folders lose their trailing `/`. Paths
    /// that are absolute or contain `..` throw ``Error/unsafePath(_:)``;
    /// symbolic links are skipped.
    public static func read(_ data: Data, limits: Limits = .default) throws -> [Entry] {
        let bytes = [UInt8](data)
        let end = try endOfCentralDirectory(in: bytes)
        let count = Int(bytes.le16(at: end + 10))
        let centralSize = Int(bytes.le32(at: end + 12))
        let centralOffset = Int(bytes.le32(at: end + 16))
        if bytes.le16(at: end + 4) != 0 || bytes.le16(at: end + 6) != 0 {
            throw Error.unsupported("multi-disk archive")
        }
        if count == 0xFFFF || centralOffset == 0xFFFF_FFFF || centralSize == 0xFFFF_FFFF {
            throw Error.unsupported("ZIP64")
        }
        guard count <= limits.maximumEntries else {
            throw Error.tooLarge("\(count) entries, at most \(limits.maximumEntries) allowed")
        }
        guard centralOffset + centralSize <= end else { throw Error.corrupt("central directory out of range") }

        var entries: [Entry] = []
        var totalBytes = 0
        var cursor = centralOffset
        for _ in 0..<count {
            guard cursor + 46 <= end, bytes.le32(at: cursor) == 0x0201_4b50 else {
                throw Error.corrupt("bad central directory entry")
            }
            let madeBy = bytes.le16(at: cursor + 4) >> 8
            let flags = bytes.le16(at: cursor + 8)
            let method = bytes.le16(at: cursor + 10)
            let time = bytes.le16(at: cursor + 12)
            let date = bytes.le16(at: cursor + 14)
            let crc = bytes.le32(at: cursor + 16)
            let packedSize = Int(bytes.le32(at: cursor + 20))
            let size = Int(bytes.le32(at: cursor + 24))
            let nameLength = Int(bytes.le16(at: cursor + 28))
            let extraLength = Int(bytes.le16(at: cursor + 30))
            let commentLength = Int(bytes.le16(at: cursor + 32))
            let externalAttributes = bytes.le32(at: cursor + 38)
            let localOffset = Int(bytes.le32(at: cursor + 42))
            guard cursor + 46 + nameLength <= end else { throw Error.corrupt("entry name out of range") }
            let rawName = Array(bytes[(cursor + 46)..<(cursor + 46 + nameLength)])
            cursor += 46 + nameLength + extraLength + commentLength

            let name = decodeName(rawName)
            if packedSize == 0xFFFF_FFFF || size == 0xFFFF_FFFF || localOffset == 0xFFFF_FFFF {
                throw Error.unsupported("ZIP64 entry \(name)")
            }
            if flags & 1 != 0 { throw Error.unsupported("encrypted entry \(name)") }
            // Unix symbolic links: never follow or recreate them.
            if madeBy == 3, (externalAttributes >> 16) & 0o170000 == 0o120000 { continue }

            let isDirectory = name.hasSuffix("/") || name.hasSuffix("\\")
            guard let path = try normalize(name) else { continue }

            if isDirectory {
                entries.append(.directory(path, modified: dosDate(time: time, date: date)))
                continue
            }
            totalBytes += size
            guard totalBytes <= limits.maximumBytes else {
                throw Error.tooLarge("more than \(limits.maximumBytes) bytes unpacked")
            }
            if size > 1 << 20, size > packedSize.multipliedReportingOverflow(by: limits.maximumRatio).partialValue {
                throw Error.tooLarge("\(name) unpacks to over \(limits.maximumRatio) times its size")
            }

            guard localOffset + 30 <= centralOffset, bytes.le32(at: localOffset) == 0x0403_4b50 else {
                throw Error.corrupt("bad local header for \(name)")
            }
            let start = localOffset + 30 + Int(bytes.le16(at: localOffset + 26)) + Int(bytes.le16(at: localOffset + 28))
            guard start + packedSize <= centralOffset else { throw Error.corrupt("\(name) out of range") }
            let packed = data.subdata(in: (data.startIndex + start)..<(data.startIndex + start + packedSize))

            let contents: Data
            switch method {
            case 0:
                guard packedSize == size else { throw Error.corrupt("stored size mismatch for \(name)") }
                contents = packed
            case 8:
                contents = try inflate(packed, size: size, name: name)
            default:
                throw Error.unsupported("compression method \(method) for \(name)")
            }
            guard crc32(of: contents) == crc else { throw Error.checksumMismatch(name) }
            entries.append(.file(path, contents, modified: dosDate(time: time, date: date)))
        }
        return entries
    }

    /// Normalizes an entry name to a relative path, or `nil` for the root.
    static func normalize(_ name: String) throws -> String? {
        let unified = name.replacingOccurrences(of: "\\", with: "/")
        if unified.hasPrefix("/")
            || unified.contains(":") && unified.first?.isLetter == true
                && unified.dropFirst().first == ":"
        {
            throw Error.unsafePath(name)
        }
        var components: [Substring] = []
        for component in unified.split(separator: "/", omittingEmptySubsequences: true) {
            if component == "." { continue }
            if component == ".." { throw Error.unsafePath(name) }
            components.append(component)
        }
        return components.isEmpty ? nil : components.joined(separator: "/")
    }

    // MARK: Helpers

    static let utf8Flag: UInt16 = 1 << 11

    private static func endOfCentralDirectory(in bytes: [UInt8]) throws -> Int {
        guard bytes.count >= 22 else { throw Error.corrupt("too short") }
        let lowest = max(0, bytes.count - 22 - 0xFFFF)
        var index = bytes.count - 22
        while index >= lowest {
            if bytes.le32(at: index) == 0x0605_4b50, index + 22 + Int(bytes.le16(at: index + 20)) == bytes.count {
                return index
            }
            index -= 1
        }
        throw Error.corrupt("no end of central directory")
    }

    private static func decodeName(_ raw: [UInt8]) -> String {
        // UTF-8 whether or not the entry is flagged as such: macOS and
        // Info-ZIP write UTF-8 names without the flag.
        if let name = String(validating: raw, as: UTF8.self) { return name }
        // Old Windows tools write code page 437; Latin-1 keeps ASCII intact
        // and maps every byte to some character.
        return String(raw.map { Character(Unicode.Scalar($0)) })
    }

    static func crc32(of data: Data) -> UInt32 {
        data.withUnsafeBytes { buffer -> UInt32 in
            var crc: uLong = CZlib.crc32(0, nil, 0)
            var remaining = buffer.count
            var pointer = buffer.bindMemory(to: Bytef.self).baseAddress
            while remaining > 0 {
                let chunk = min(remaining, Int(UInt32.max >> 1))
                crc = CZlib.crc32(crc, pointer, uInt(chunk))
                pointer = pointer?.advanced(by: chunk)
                remaining -= chunk
            }
            return UInt32(truncatingIfNeeded: crc)
        }
    }

    /// Raw Deflate (no zlib header), as ZIP stores it.
    static func deflate(_ data: Data) throws -> Data? {
        var stream = z_stream()
        guard
            deflateInit2_(
                &stream, Z_DEFAULT_COMPRESSION, Z_DEFLATED, -MAX_WBITS, 8, Z_DEFAULT_STRATEGY,
                ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK
        else { throw Error.unsupported("zlib unavailable") }
        defer { deflateEnd(&stream) }
        let capacity = Int(deflateBound(&stream, uLong(data.count)))
        var output = Data(count: capacity)
        var input = data
        let status = input.withUnsafeMutableBytes { inBuffer in
            output.withUnsafeMutableBytes { outBuffer -> Int32 in
                stream.next_in = inBuffer.bindMemory(to: Bytef.self).baseAddress
                stream.avail_in = uInt(inBuffer.count)
                stream.next_out = outBuffer.bindMemory(to: Bytef.self).baseAddress
                stream.avail_out = uInt(outBuffer.count)
                return CZlib.deflate(&stream, Z_FINISH)
            }
        }
        guard status == Z_STREAM_END else { return nil }
        output.count = Int(stream.total_out)
        return output
    }

    private static func inflate(_ data: Data, size: Int, name: String) throws -> Data {
        var stream = z_stream()
        guard inflateInit2_(&stream, -MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else {
            throw Error.unsupported("zlib unavailable")
        }
        defer { inflateEnd(&stream) }
        // One spare byte shows whether the data unpacks to more than declared.
        var output = Data(count: size + 1)
        var input = data
        let status = input.withUnsafeMutableBytes { inBuffer in
            output.withUnsafeMutableBytes { outBuffer -> Int32 in
                stream.next_in = inBuffer.bindMemory(to: Bytef.self).baseAddress
                stream.avail_in = uInt(inBuffer.count)
                stream.next_out = outBuffer.bindMemory(to: Bytef.self).baseAddress
                stream.avail_out = uInt(outBuffer.count)
                return CZlib.inflate(&stream, Z_FINISH)
            }
        }
        guard status == Z_STREAM_END, Int(stream.total_out) == size else {
            throw Error.corrupt("\(name) doesn't unpack to its declared size")
        }
        output.count = size
        return output
    }

    private static var dosCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar
    }

    static func dosDateTime(_ date: Date) -> (time: UInt16, date: UInt16) {
        let parts = dosCalendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = min(max((parts.year ?? 1980) - 1980, 0), 127)
        let time = UInt16((parts.hour ?? 0) << 11 | (parts.minute ?? 0) << 5 | (parts.second ?? 0) / 2)
        let day = UInt16(year << 9 | (parts.month ?? 1) << 5 | (parts.day ?? 1))
        return (time, day)
    }

    static func dosDate(time: UInt16, date: UInt16) -> Date? {
        var parts = DateComponents()
        parts.year = Int(date >> 9) + 1980
        parts.month = Int(date >> 5 & 0xF)
        parts.day = Int(date & 0x1F)
        parts.hour = Int(time >> 11)
        parts.minute = Int(time >> 5 & 0x3F)
        parts.second = Int(time & 0x1F) * 2
        guard (1...12).contains(parts.month!), (1...31).contains(parts.day!) else { return nil }
        return dosCalendar.date(from: parts)
    }
}

extension Data {
    fileprivate mutating func append(le16 value: UInt16) {
        append(contentsOf: [UInt8(value & 0xFF), UInt8(value >> 8)])
    }

    fileprivate mutating func append(le32 value: UInt32) {
        append(contentsOf: [
            UInt8(value & 0xFF), UInt8(value >> 8 & 0xFF), UInt8(value >> 16 & 0xFF), UInt8(value >> 24),
        ])
    }
}

extension [UInt8] {
    fileprivate func le16(at index: Int) -> UInt16 {
        guard index >= 0, index + 2 <= count else { return 0 }
        return UInt16(self[index]) | UInt16(self[index + 1]) << 8
    }

    fileprivate func le32(at index: Int) -> UInt32 {
        guard index >= 0, index + 4 <= count else { return 0 }
        return UInt32(self[index]) | UInt32(self[index + 1]) << 8 | UInt32(self[index + 2]) << 16
            | UInt32(self[index + 3]) << 24
    }
}
