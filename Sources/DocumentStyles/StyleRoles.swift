import Foundation

/// A part of a document that a theme styles, such as the body text or a
/// heading. Roles are presentation semantics, not Markdown elements, CSS
/// selectors or Typst functions: each projector maps them to its own target.
///
/// The raw values match the role IDs of MarkDocs themes, so their JSON reads
/// unchanged.
public enum DocumentStyleRole: String, CaseIterable, Codable, Sendable, Identifiable {
    case paper = "document.paper"
    case body = "body"
    case h1 = "heading.1"
    case h2 = "heading.2"
    case h3 = "heading.3"
    case h4 = "heading.4"
    case h5 = "heading.5"
    case h6 = "heading.6"
    case link = "link"
    case quote = "blockquote"
    case code = "code-block"
    case tableHeader = "table.header-cell"
    case paragraph = "paragraph"
    case strong = "strong"
    case emphasis = "emphasis"
    case unorderedList = "list.unordered"
    case orderedList = "list.ordered"
    case listItem = "list.item"
    case unorderedMarker = "list.marker.unordered"
    case orderedMarker = "list.marker.ordered"

    public var id: String { rawValue }

    /// The English name of the role.
    public var title: String {
        switch self {
        case .paper: "Document Paper"
        case .body: "Base Typography"
        case .h1: "Heading 1"
        case .h2: "Heading 2"
        case .h3: "Heading 3"
        case .h4: "Heading 4"
        case .h5: "Heading 5"
        case .h6: "Heading 6"
        case .link: "Link"
        case .quote: "Blockquote"
        case .code: "Code Block"
        case .tableHeader: "Table Header Cell"
        case .paragraph: "Paragraph"
        case .strong: "Strong"
        case .emphasis: "Emphasis"
        case .unorderedList: "Unordered List"
        case .orderedList: "Ordered List"
        case .listItem: "List Item"
        case .unorderedMarker: "Unordered List Marker"
        case .orderedMarker: "Ordered List Marker"
        }
    }

    /// Roles that came with format version 3.
    public var requiresFormat3: Bool {
        switch self {
        case .paragraph, .strong, .emphasis, .unorderedList, .orderedList, .listItem, .unorderedMarker,
            .orderedMarker:
            true
        default: false
        }
    }

    /// Whether the role can have a background.
    public var permitsSurface: Bool { self == .quote || self == .code || self == .tableHeader }
    /// Whether the role is a heading.
    public var isHeading: Bool { headingLevel != nil }
    /// Whether the role is a list marker.
    public var isMarker: Bool { self == .unorderedMarker || self == .orderedMarker }
    /// Whether the role is a list.
    public var isList: Bool { self == .unorderedList || self == .orderedList }

    /// The level of a heading role, 1 to 6.
    public var headingLevel: Int? {
        switch self {
        case .h1: 1
        case .h2: 2
        case .h3: 3
        case .h4: 4
        case .h5: 5
        case .h6: 6
        default: nil
        }
    }

    /// The properties a theme may set for the role.
    public var properties: Set<DocumentStyleProperty> {
        if self == .paper { return [.foreground] }
        if isList { return [.indent, .before, .after, .markerPosition] }
        if isMarker { return [.font, .foreground, .size, .weight, .markerKind] }
        var result: Set<DocumentStyleProperty> = [.font, .foreground, .size, .weight, .slant]
        if self == .body { result.formUnion([.leading, .measure]) }
        if self == .paragraph { result.formUnion([.alignment, .firstLineIndent, .before, .after, .leading]) }
        if isHeading || self == .quote { result.formUnion([.before, .after, .leading]) }
        if self == .listItem { result.formUnion([.alignment, .leading, .itemSpacing]) }
        if [.strong, .emphasis, .link].contains(self) { result.insert(.decoration) }
        if permitsSurface { result.insert(.surface) }
        return result
    }
}

/// A property of a role.
public enum DocumentStyleProperty: String, CaseIterable, Codable, Hashable, Sendable {
    case font, foreground, size, surface, weight, slant, decoration
    case leading, measure, alignment, firstLineIndent, before, after
    case indent, itemSpacing, markerPosition, markerKind
}

/// A font weight.
public enum StyleFontWeight: String, CaseIterable, Codable, Sendable {
    case normal, medium, semibold, bold, bolder
}

/// Upright or italic.
public enum StyleFontSlant: String, CaseIterable, Codable, Sendable {
    case normal, italic
}

/// A text decoration.
public enum StyleTextDecoration: String, CaseIterable, Codable, Sendable {
    case none, underline
}

/// The alignment of lines in a block.
public enum StyleAlignment: String, CaseIterable, Codable, Sendable {
    case start, center, end, justify
}

/// Whether list markers hang outside the text or sit inside it.
public enum StyleMarkerPosition: String, CaseIterable, Codable, Sendable {
    case outside, inside
}

/// The marker of a list item.
public enum StyleMarkerKind: String, CaseIterable, Codable, Sendable {
    case disc, circle, square, decimal
    case decimalLeadingZero = "decimal-leading-zero"
    case lowerAlpha = "lower-alpha"
    case upperAlpha = "upper-alpha"
    case lowerRoman = "lower-roman"
    case upperRoman = "upper-roman"

    /// Whether the marker fits the role: bullets for unordered lists,
    /// numbers for ordered ones.
    public func isAllowed(for role: DocumentStyleRole) -> Bool {
        switch self {
        case .disc, .circle, .square: role == .unorderedMarker
        default: role == .orderedMarker
        }
    }
}

/// Weight, slant and decoration a role sets on its text.
public struct SemanticTextOverrides: Codable, Equatable, Sendable {
    public var weight: StyleFontWeight?
    public var slant: StyleFontSlant?
    public var decoration: StyleTextDecoration?

    public init(weight: StyleFontWeight? = nil, slant: StyleFontSlant? = nil, decoration: StyleTextDecoration? = nil) {
        self.weight = weight
        self.slant = slant
        self.decoration = decoration
    }

    /// The properties that are set.
    public var properties: Set<DocumentStyleProperty> {
        var result = Set<DocumentStyleProperty>()
        if weight != nil { result.insert(.weight) }
        if slant != nil { result.insert(.slant) }
        if decoration != nil { result.insert(.decoration) }
        return result
    }
}

/// A spacing of a role: none, or a spacing step of the theme.
public enum StyleSpacingBinding: Codable, Equatable, Sendable {
    case zero
    case token(String)
}

/// The layout a role sets, by reference to the theme's scales.
public struct SemanticLayoutBindings: Codable, Equatable, Sendable {
    public var leadingRef: String?
    public var measureRef: String?
    public var alignment: StyleAlignment?
    public var firstLineIndent: StyleSpacingBinding?
    public var before: StyleSpacingBinding?
    public var after: StyleSpacingBinding?
    public var indent: StyleSpacingBinding?
    public var itemSpacing: StyleSpacingBinding?
    public var markerPosition: StyleMarkerPosition?

    public init(
        leadingRef: String? = nil, measureRef: String? = nil, alignment: StyleAlignment? = nil,
        firstLineIndent: StyleSpacingBinding? = nil, before: StyleSpacingBinding? = nil,
        after: StyleSpacingBinding? = nil, indent: StyleSpacingBinding? = nil,
        itemSpacing: StyleSpacingBinding? = nil, markerPosition: StyleMarkerPosition? = nil
    ) {
        self.leadingRef = leadingRef
        self.measureRef = measureRef
        self.alignment = alignment
        self.firstLineIndent = firstLineIndent
        self.before = before
        self.after = after
        self.indent = indent
        self.itemSpacing = itemSpacing
        self.markerPosition = markerPosition
    }

    /// The properties that are set.
    public var properties: Set<DocumentStyleProperty> {
        var result = Set<DocumentStyleProperty>()
        if leadingRef != nil { result.insert(.leading) }
        if measureRef != nil { result.insert(.measure) }
        if alignment != nil { result.insert(.alignment) }
        if firstLineIndent != nil { result.insert(.firstLineIndent) }
        if before != nil { result.insert(.before) }
        if after != nil { result.insert(.after) }
        if indent != nil { result.insert(.indent) }
        if itemSpacing != nil { result.insert(.itemSpacing) }
        if markerPosition != nil { result.insert(.markerPosition) }
        return result
    }
}
