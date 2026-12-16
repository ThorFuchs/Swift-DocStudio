import Foundation

/// A color as a 24-bit RGB value.
public struct ThemeColorValue: Equatable, Hashable, Sendable {
    public let rgb: UInt32

    public init(rgb: UInt32) { self.rgb = rgb & 0xFF_FFFF }

    /// A `#RRGGBB` color.
    public init?(hex: String) {
        guard let rgb = ThemeHex.rgb(hex) else { return nil }
        self.rgb = rgb
    }

    /// `#RRGGBB`.
    public var hex: String { ThemeHex.hex(rgb) }
}

/// A length in CSS pixels or rem.
public struct ThemeLength: Equatable, Sendable {
    public let value: Double
    public let unit: ThemeScaleUnit

    public init(_ value: Double, _ unit: ThemeScaleUnit = .px) {
        self.value = value == 0 ? 0 : value
        self.unit = unit == .ratio ? .px : unit
    }

    /// The length in points, taking a rem as 16 px and a px as 0.75 pt.
    public var points: Double { (unit == .rem ? value * 16 : value) * 0.75 }
}

/// A font family with the generic family that stands in for it.
public struct ResolvedFont: Equatable, Sendable {
    public let family: String
    public let generic: GenericFontFamily

    public init(family: String, generic: GenericFontFamily) {
        self.family = family
        self.generic = generic
    }
}

/// A background: a color, or a gradient of two colors.
public enum ResolvedSurface: Equatable, Sendable {
    case solid(ThemeColorValue)
    /// 0 degrees runs from left to right.
    case linear(ThemeColorValue, ThemeColorValue, degrees: Double)
}

/// The layout of a role, in lengths.
public struct ResolvedRoleLayout: Equatable, Sendable {
    /// Line height as a multiple of the font size.
    public var leading: Double?
    public var alignment: StyleAlignment?
    public var firstLineIndent: ThemeLength?
    public var before: ThemeLength?
    public var after: ThemeLength?
    public var indent: ThemeLength?
    public var itemSpacing: ThemeLength?
    public var markerPosition: StyleMarkerPosition?

    public init(
        leading: Double? = nil, alignment: StyleAlignment? = nil, firstLineIndent: ThemeLength? = nil,
        before: ThemeLength? = nil, after: ThemeLength? = nil, indent: ThemeLength? = nil,
        itemSpacing: ThemeLength? = nil, markerPosition: StyleMarkerPosition? = nil
    ) {
        self.leading = leading
        self.alignment = alignment
        self.firstLineIndent = firstLineIndent
        self.before = before
        self.after = after
        self.indent = indent
        self.itemSpacing = itemSpacing
        self.markerPosition = markerPosition
    }
}

/// The style of a role with every reference resolved. `nil` means the role
/// inherits the value from where it appears.
public struct ResolvedRoleStyle: Equatable, Sendable, Identifiable {
    public let role: DocumentStyleRole
    public var id: DocumentStyleRole { role }
    public var font: ResolvedFont?
    public var foreground: ThemeColorValue?
    public var size: ThemeLength?
    public var surface: ResolvedSurface?
    public var text: SemanticTextOverrides
    public var layout: ResolvedRoleLayout
    public var marker: StyleMarkerKind?

    public init(
        role: DocumentStyleRole, font: ResolvedFont? = nil, foreground: ThemeColorValue? = nil,
        size: ThemeLength? = nil, surface: ResolvedSurface? = nil, text: SemanticTextOverrides = .init(),
        layout: ResolvedRoleLayout = .init(), marker: StyleMarkerKind? = nil
    ) {
        self.role = role
        self.font = font
        self.foreground = foreground
        self.size = size
        self.surface = surface
        self.text = text
        self.layout = layout
        self.marker = marker
    }
}

/// Something a projector can't show as the theme says.
public enum ThemeIssue: String, Sendable, Equatable {
    /// A font family isn't available, so a fallback is used.
    case fontFallback
    /// Text and background have a contrast below 4.5:1.
    case lowContrast
    /// Strong, emphasis or a link look like plain text.
    case emphasisNotDistinct
}

/// A note about a role in a mode.
public struct ThemeDiagnostic: Equatable, Sendable {
    public let issue: ThemeIssue
    public let role: DocumentStyleRole
    public let mode: ThemeMode
    public let detail: String

    public init(_ issue: ThemeIssue, role: DocumentStyleRole, mode: ThemeMode, detail: String) {
        self.issue = issue
        self.role = role
        self.mode = mode
        self.detail = detail
    }
}

/// A theme in one mode, with every role resolved.
public struct ResolvedThemeMode: Equatable, Sendable {
    public let mode: ThemeMode
    public let paper: ThemeColorValue
    public let ink: ThemeColorValue
    public let accent: ThemeColorValue
    public let muted: ThemeColorValue
    public let rule: ThemeColorValue
    public let code: ThemeColorValue
    /// Line height of the body as a multiple of its font size.
    public let leading: Double
    /// The widest a line of body text should be.
    public let measure: ThemeLength
    /// The space between paragraphs.
    public let paragraphSpacing: ThemeLength
    /// One style for each role, in the order of `DocumentStyleRole.allCases`.
    public let styles: [ResolvedRoleStyle]

    /// The style of a role.
    public func style(for role: DocumentStyleRole) -> ResolvedRoleStyle {
        styles.first { $0.role == role } ?? ResolvedRoleStyle(role: role)
    }
}

/// A theme ready for a projector, in both modes.
public struct ResolvedTheme: Equatable, Sendable {
    public let id: UUID
    public let revision: Int
    public let name: String
    public let light: ResolvedThemeMode
    public let dark: ResolvedThemeMode
    public let diagnostics: [ThemeDiagnostic]

    public func mode(_ mode: ThemeMode) -> ResolvedThemeMode { mode == .light ? light : dark }

    /// Resolves a theme, filling in the defaults a role doesn't set: body
    /// 17 px, headings bold, links underlined in the accent color, code in a
    /// monospaced font, and so on.
    public init(_ theme: StyleTheme) throws {
        let theme = try theme.validated()
        var diagnostics: [ThemeDiagnostic] = []
        id = theme.id
        revision = theme.revision
        name = theme.name
        light = try Self.resolve(theme, mode: .light, diagnostics: &diagnostics)
        dark = try Self.resolve(theme, mode: .dark, diagnostics: &diagnostics)
        self.diagnostics = diagnostics
    }

    private static func resolve(
        _ theme: StyleTheme, mode: ThemeMode, diagnostics: inout [ThemeDiagnostic]
    ) throws -> ResolvedThemeMode {
        let scales = Dictionary(theme.scales.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let surfaces = Dictionary(theme.surfaces.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        func color(_ ref: String) throws -> ThemeColorValue {
            guard let hex = theme.color(ref, mode: mode), let value = ThemeColorValue(hex: hex) else {
                throw StyleThemeError.missingReference(ref)
            }
            return value
        }
        func optionalColor(_ ref: String, fallback: ThemeColorValue) throws -> ThemeColorValue {
            theme.colors.contains { $0.id == ref } ? try color(ref) : fallback
        }
        func length(_ ref: String, kind: ThemeScaleKind) throws -> ThemeLength {
            guard let scale = scales[ref], scale.kind == kind else { throw StyleThemeError.missingReference(ref) }
            return ThemeLength(scale.value, scale.unit)
        }
        func spacing(_ binding: StyleSpacingBinding?) throws -> ThemeLength? {
            switch binding {
            case nil: nil
            case .zero?: ThemeLength(0)
            case .token(let ref)?: try length(ref, kind: .spacing)
            }
        }
        func leading(_ ref: String) throws -> Double {
            guard let scale = scales[ref], scale.kind == .leading else { throw StyleThemeError.missingReference(ref) }
            return scale.value
        }
        func conventional(_ id: String) -> String? { scales[id] == nil ? nil : id }

        let paper = try color("color/paper")
        let ink = try color("color/ink")
        let accent = try optionalColor("color/accent", fallback: ink)
        let muted = try optionalColor("color/muted", fallback: ink)
        let rule = try optionalColor("color/rule", fallback: muted)
        let code = try optionalColor("color/code", fallback: paper)
        let body = theme.style(for: .body)
        let measure =
            try (body?.layout?.measureRef ?? conventional("scale/measure")).map { try length($0, kind: .measure) }
            ?? ThemeLength(720)
        let paragraphSpacing =
            try conventional("scale/spacing-3").map { try length($0, kind: .spacing) } ?? ThemeLength(16)
        let bodyLeading =
            try (body?.layout?.leadingRef ?? conventional("scale/leading")).map(leading) ?? 1.5
        let bodyInk = try body?.foregroundRef.map(color) ?? ink

        var styles: [ResolvedRoleStyle] = []
        for role in DocumentStyleRole.allCases {
            let source = theme.style(for: role) ?? ThemeRoleStyle(role: role)
            let allowed = role.properties
            var style = ResolvedRoleStyle(role: role)

            if allowed.contains(.font), let ref = source.fontRef, let font = theme.font(ref) {
                style.font = ResolvedFont(family: font.family, generic: font.generic)
            } else if role == .code {
                style.font = ResolvedFont(family: "Menlo", generic: .monospace)
            }

            if allowed.contains(.foreground), let ref = source.foregroundRef {
                style.foreground = try color(ref)
            } else if role == .link {
                style.foreground = accent
            } else if role == .paper {
                style.foreground = paper
            }

            if allowed.contains(.size), let ref = source.sizeRef {
                style.size = try length(ref, kind: .typeSize)
            } else {
                switch role {
                case .body, .h6: style.size = ThemeLength(17)
                case .h1: style.size = ThemeLength(34)
                case .h2: style.size = ThemeLength(25)
                case .h3, .h4, .h5: style.size = ThemeLength(21)
                default: break
                }
            }

            var text = source.text ?? .init()
            if !allowed.contains(.weight) { text.weight = nil }
            if !allowed.contains(.slant) { text.slant = nil }
            if !allowed.contains(.decoration) { text.decoration = nil }
            if role == .strong && text.weight == nil { text.weight = .bolder }
            if role == .emphasis && text.slant == nil { text.slant = .italic }
            if role.isHeading && text.weight == nil { text.weight = .bold }
            if role == .link && text.decoration == nil { text.decoration = .underline }
            style.text = text
            let plainStrong =
                role == .strong && text.weight == .normal && text.slant != .italic && text.decoration != .underline
            let plainEmphasis =
                role == .emphasis && text.slant == .normal && (text.weight ?? .normal) == .normal
                && text.decoration != .underline
            let plainLink = role == .link && text.decoration == StyleTextDecoration.none
            if plainStrong || plainEmphasis || plainLink {
                diagnostics.append(
                    .init(
                        .emphasisNotDistinct, role: role, mode: mode,
                        detail: "\(role.title) may look like plain text."))
            }

            let bindings = source.layout ?? .init()
            style.layout = ResolvedRoleLayout(
                leading: role == .body ? bodyLeading : try bindings.leadingRef.map(leading),
                alignment: bindings.alignment,
                firstLineIndent: try spacing(bindings.firstLineIndent),
                before: try spacing(bindings.before),
                after: try spacing(bindings.after) ?? (role == .paragraph ? paragraphSpacing : nil),
                indent: try spacing(bindings.indent) ?? (role.isList ? ThemeLength(24) : nil),
                itemSpacing: try spacing(bindings.itemSpacing) ?? (role == .listItem ? ThemeLength(4) : nil),
                markerPosition: bindings.markerPosition ?? (role.isList ? .outside : nil))

            if allowed.contains(.surface), let ref = source.surfaceRef, let surface = surfaces[ref] {
                let first = mode == .light ? surface.light : surface.dark
                let second = mode == .light ? surface.lightSecondary : surface.darkSecondary
                guard let a = ThemeColorValue(hex: first), let b = ThemeColorValue(hex: second) else {
                    throw StyleThemeError.invalidResource(ref)
                }
                style.surface = a == b ? .solid(a) : .linear(a, b, degrees: 0)
            }

            // Check the contrast where the background is known: the role's
            // own surface, or the paper.
            let checked = style.foreground ?? (style.surface != nil ? bodyInk : nil)
            if role != .paper, let foreground = checked {
                let backgrounds: [ThemeColorValue] =
                    switch style.surface {
                    case .solid(let fill)?: [fill]
                    case .linear(let a, let b, _)?: [a, b]
                    case nil: [paper]
                    }
                if backgrounds.contains(where: { (ThemeHex.contrast(foreground.hex, $0.hex) ?? 0) < 4.5 }) {
                    diagnostics.append(
                        .init(
                            .lowContrast, role: role, mode: mode,
                            detail: "\(role.title) has a contrast below 4.5:1 in \(mode.rawValue)."))
                }
            }
            style.marker =
                source.marker ?? (role == .unorderedMarker ? .disc : role == .orderedMarker ? .decimal : nil)
            styles.append(style)
        }
        return ResolvedThemeMode(
            mode: mode, paper: paper, ink: ink, accent: accent, muted: muted, rule: rule, code: code,
            leading: bodyLeading, measure: measure, paragraphSpacing: paragraphSpacing, styles: styles)
    }
}
