import Foundation

/// A document read from another format, such as Word, in a form every app
/// can write out in its own format: Typst, Markdown or HTML.
///
/// The model keeps structure and meaning (headings, lists, tables,
/// emphasis, footnotes, pictures, formulas), not layout. What a reader
/// couldn't carry over is listed in ``notes``.
public struct ImportedDocument: Sendable, Hashable {
    /// The document's title from its properties, if it has one.
    public var title: String?
    /// The authors from its properties.
    public var authors: [String]
    /// The content, in order.
    public var blocks: [ImportedBlock]
    /// Pictures by ``ImportedImage/mediaID``.
    public var media: [String: ImportedMedia]
    /// What was approximated or left out.
    public var notes: [ImportNote]

    /// Creates a document.
    public init(
        title: String? = nil, authors: [String] = [], blocks: [ImportedBlock] = [],
        media: [String: ImportedMedia] = [:], notes: [ImportNote] = []
    ) {
        self.title = title
        self.authors = authors
        self.blocks = blocks
        self.media = media
        self.notes = notes
    }
}

/// A block of an imported document.
public indirect enum ImportedBlock: Sendable, Hashable {
    /// The document's title, as set in its Title style.
    case title([ImportedInline])
    /// A heading; level 1 is the top level.
    case heading(level: Int, [ImportedInline])
    /// A paragraph.
    case paragraph([ImportedInline], alignment: ImportedAlignment = .start)
    /// A quotation.
    case quote([ImportedBlock])
    /// Preformatted text, such as code.
    case code(String)
    /// A list; each item is a list of blocks, so items can hold nested lists.
    case list(ordered: Bool, items: [[ImportedBlock]])
    /// A table.
    case table(ImportedTable)
    /// A formula on its own line, as LaTeX (KaTeX dialect).
    case math(latex: String)
    /// A page break.
    case pageBreak
}

/// Horizontal alignment of a paragraph.
public enum ImportedAlignment: String, Sendable, Hashable {
    case start, center, end, justified
}

/// A piece of text inside a block.
public indirect enum ImportedInline: Sendable, Hashable {
    /// Text with a style.
    case text(String, ImportedTextStyle)
    /// A link to a web address or to a bookmark in the document.
    case link(ImportedLinkTarget, [ImportedInline])
    /// A picture.
    case image(ImportedImage)
    /// A footnote with its content.
    case footnote([ImportedBlock])
    /// A formula inside text, as LaTeX (KaTeX dialect).
    case math(latex: String)
    /// A line break inside a paragraph.
    case lineBreak
    /// A named place that links can point to.
    case bookmark(String)
}

/// Where a link goes.
public enum ImportedLinkTarget: Sendable, Hashable {
    /// A web address or another external location.
    case url(String)
    /// A ``ImportedInline/bookmark(_:)`` in the same document.
    case bookmark(String)
}

/// Character formatting that carries meaning.
public struct ImportedTextStyle: OptionSet, Sendable, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let bold = Self(rawValue: 1 << 0)
    public static let italic = Self(rawValue: 1 << 1)
    public static let underline = Self(rawValue: 1 << 2)
    public static let strikethrough = Self(rawValue: 1 << 3)
    public static let superscript = Self(rawValue: 1 << 4)
    public static let `subscript` = Self(rawValue: 1 << 5)
    public static let smallCaps = Self(rawValue: 1 << 6)
    public static let monospace = Self(rawValue: 1 << 7)
}

/// A picture placed in the text.
public struct ImportedImage: Sendable, Hashable {
    /// The key of its bytes in ``ImportedDocument/media``.
    public var mediaID: String
    /// The description for screen readers.
    public var alt: String?
    /// The width and height in points, if the document gives them.
    public var width: Double?
    public var height: Double?

    public init(mediaID: String, alt: String? = nil, width: Double? = nil, height: Double? = nil) {
        self.mediaID = mediaID
        self.alt = alt
        self.width = width
        self.height = height
    }
}

/// The bytes of a picture.
public struct ImportedMedia: Sendable, Hashable {
    /// A file name for it, such as `image1.png`.
    public var fileName: String
    /// The bytes.
    public var data: Data

    public init(fileName: String, data: Data) {
        self.fileName = fileName
        self.data = data
    }

    /// The file name extension in lower case, such as `png`.
    public var fileExtension: String { (fileName as NSString).pathExtension.lowercased() }
}

/// A table; spanning cells occupy the first of their grid positions only.
public struct ImportedTable: Sendable, Hashable {
    /// The rows, top to bottom.
    public var rows: [[ImportedCell]]
    /// How many rows at the top repeat as a header.
    public var headerRows: Int
    /// The number of grid columns.
    public var columnCount: Int

    public init(rows: [[ImportedCell]], headerRows: Int = 0, columnCount: Int) {
        self.rows = rows
        self.headerRows = headerRows
        self.columnCount = columnCount
    }
}

/// A table cell.
public struct ImportedCell: Sendable, Hashable {
    public var blocks: [ImportedBlock]
    public var columnSpan: Int
    public var rowSpan: Int

    public init(blocks: [ImportedBlock], columnSpan: Int = 1, rowSpan: Int = 1) {
        self.blocks = blocks
        self.columnSpan = columnSpan
        self.rowSpan = rowSpan
    }
}

/// Something the reader approximated or left out.
public struct ImportNote: Sendable, Hashable {
    /// The feature, such as `Comments`.
    public var feature: String
    /// What happened to it, as a sentence.
    public var message: String

    public init(feature: String, message: String) {
        self.feature = feature
        self.message = message
    }
}
