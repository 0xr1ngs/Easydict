//
//  MarkdownRenderer.swift
//  Easydict
//
//  Created by Lin on 2026/4/30.
//  Copyright © 2026 izual. All rights reserved.
//

import AppKit
import Foundation

// MARK: - MarkdownRenderer

/// Renders Markdown as native attributed text, including tables and mathematical attachments.
struct MarkdownRenderer {
    // MARK: Internal

    let baseFont: NSFont
    let foregroundColor: NSColor
    let lineSpacing: CGFloat
    let paragraphSpacing: CGFloat

    func render(_ markdown: String) -> NSAttributedString {
        render(markdown, stripTrailingNewline: true)
    }

    func render(_ markdown: String, stripTrailingNewline: Bool) -> NSAttributedString {
        let output = NSMutableAttributedString()
        append(MarkdownBlockParser().parse(markdown), indent: 0, quotes: [], to: output)
        // Every block owns its final paragraph separator. Retain separators inside tables
        // and when rendering a stable streaming prefix that joins with a trailing block.
        if stripTrailingNewline,
           output.string.hasSuffix("\n"),
           output.length > 0,
           (output.attribute(.paragraphStyle, at: output.length - 1, effectiveRange: nil) as? NSParagraphStyle)?
               .textBlocks.isEmpty != false {
            output.deleteCharacters(in: NSRange(location: output.length - 1, length: 1))
        }
        return output
    }

    // MARK: Private

    private var codeBackground: NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .vibrantDark]) != nil
                ? NSColor.white.withAlphaComponent(0.08) : NSColor.black.withAlphaComponent(0.06)
        }
    }

    private var inlineRenderer: MarkdownInlineRenderer { MarkdownInlineRenderer(codeBackground: codeBackground) }

    private func paragraph(indent: CGFloat) -> NSMutableParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = lineSpacing
        style.paragraphSpacing = max(paragraphSpacing, baseFont.pointSize * 0.25)
        style.firstLineHeadIndent = indent
        style.headIndent = indent
        style.baseWritingDirection = .natural
        style.alignment = .natural
        return style
    }

    private func attributes(
        font: NSFont? = nil,
        paragraph: NSParagraphStyle,
        quotes: [CGFloat]
    )
        -> [NSAttributedString.Key: Any] {
        var attrs: [NSAttributedString.Key: Any] = [
            .font: font ?? baseFont,
            .foregroundColor: quotes.isEmpty ? foregroundColor : NSColor.secondaryLabelColor,
            .paragraphStyle: paragraph,
            .kern: 0.2,
        ]
        if !quotes.isEmpty { attrs[.markdownBlockquote] = quotes }
        return attrs
    }

    private func append(
        _ blocks: [MarkdownBlockParser.Block],
        indent: CGFloat,
        quotes: [CGFloat],
        to output: NSMutableAttributedString
    ) {
        for block in blocks {
            let style = paragraph(indent: indent)
            var attrs = attributes(paragraph: style, quotes: quotes)
            switch block {
            case let .paragraph(text):
                output.append(inlineRenderer.render(text, attributes: attrs))
            case let .heading(level, text):
                let scales: [CGFloat] = [1.6, 1.4, 1.25, 1.15, 1.08, 1.04]
                attrs[.font] = NSFont.systemFont(
                    ofSize: baseFont.pointSize * scales[level - 1],
                    weight: level <= 2 ? .bold : .semibold
                )
                style.paragraphSpacingBefore = baseFont.pointSize * 0.4
                output.append(inlineRenderer.render(text, attributes: attrs))
            case let .code(code):
                attrs[.font] = NSFont.monospacedSystemFont(ofSize: baseFont.pointSize, weight: .regular)
                attrs[.backgroundColor] = codeBackground
                attrs[.markdownCodeBlock] = true
                style.headIndent += 6
                style.firstLineHeadIndent += 6
                output.append(NSAttributedString(string: code, attributes: attrs))
            case let .quote(children):
                append(children, indent: indent + baseFont.pointSize, quotes: quotes + [indent], to: output)
                continue
            case let .list(items):
                appendList(items, indent: indent, quotes: quotes, to: output)
                continue
            case let .table(headers, rows, alignments):
                appendTable(
                    (headers, rows, alignments),
                    indent: indent,
                    quotes: quotes,
                    to: output
                )
                continue
            case let .math(latex, source):
                style.paragraphSpacingBefore = baseFont.pointSize * 0.4
                if let formula = MarkdownMathRenderer.render(
                    latex: latex,
                    source: source,
                    font: baseFont,
                    color: attrs[.foregroundColor] as? NSColor ?? foregroundColor,
                    display: true
                ) {
                    style.alignment = .center
                    let result = NSMutableAttributedString(attributedString: formula)
                    result.addAttributes(attrs, range: NSRange(location: 0, length: result.length))
                    output.append(result)
                } else {
                    output.append(NSAttributedString(string: source, attributes: attrs))
                }
            case .rule:
                attrs[.markdownRule] = true
                output.append(NSAttributedString(string: "\u{200B}", attributes: attrs))
            }
            output.append(NSAttributedString(string: "\n", attributes: attrs))
        }
    }

    private func appendList(
        _ items: [(marker: String, blocks: [MarkdownBlockParser.Block])],
        indent: CGFloat,
        quotes: [CGFloat],
        to output: NSMutableAttributedString
    ) {
        let widest = items.map { ($0.marker as NSString).size(withAttributes: [.font: baseFont]).width }.max() ?? 0
        let contentIndent = indent + max(baseFont.pointSize * 1.4, widest + baseFont.pointSize * 0.5)
        for item in items {
            let start = output.length
            append(
                item.blocks,
                indent: contentIndent,
                quotes: quotes,
                to: output
            )
            // Empty containers, such as a bare blockquote, still need a paragraph for the marker.
            if output.length == start {
                append([.paragraph("")], indent: contentIndent, quotes: quotes, to: output)
            }
            let range = (output.string as NSString).paragraphRange(for: NSRange(location: start, length: 0))
            let style = (output.attribute(.paragraphStyle, at: start, effectiveRange: nil) as? NSParagraphStyle)?
                .mutableCopy()
                as? NSMutableParagraphStyle ?? paragraph(indent: contentIndent)
            style.firstLineHeadIndent = indent
            style.tabStops = [NSTextTab(textAlignment: .left, location: contentIndent)]
            output.addAttribute(.paragraphStyle, value: style, range: range)
            let attrs = attributes(paragraph: style, quotes: quotes)
            output.insert(NSAttributedString(string: item.marker + "\t", attributes: attrs), at: start)
        }
    }

    private func appendTable(
        _ content: (headers: [String], rows: [[String]], alignments: [MarkdownBlockParser.Alignment]),
        indent: CGFloat,
        quotes: [CGFloat],
        to output: NSMutableAttributedString
    ) {
        let (headers, rows, alignments) = content
        let table = NSTextTable()
        table.numberOfColumns = headers.count
        table.layoutAlgorithm = .fixedLayoutAlgorithm
        table.collapsesBorders = true
        table.hidesEmptyCells = false
        for (row, cells) in ([headers] + rows).enumerated() {
            for column in headers.indices {
                let cell = NSTextTableBlock(
                    table: table,
                    startingRow: row,
                    rowSpan: 1,
                    startingColumn: column,
                    columnSpan: 1
                )
                cell.setValue(100 / CGFloat(headers.count), type: .percentageValueType, for: .width)
                cell.setWidth(5, type: .absoluteValueType, for: .padding)
                cell.setWidth(0.5, type: .absoluteValueType, for: .border)
                cell.setBorderColor(.separatorColor)
                if row == 0 { cell.backgroundColor = codeBackground }
                let style = paragraph(indent: indent)
                style.textBlocks = [cell]
                switch alignments[column] {
                case .left: style.alignment = .left
                case .center: style.alignment = .center
                case .right: style.alignment = .right
                }
                let font = row == 0 ? NSFontManager.shared.convert(baseFont, toHaveTrait: .boldFontMask) : baseFont
                let attrs = attributes(font: font, paragraph: style, quotes: quotes)
                output.append(inlineRenderer.render(column < cells.count ? cells[column] : "", attributes: attrs))
                output.append(NSAttributedString(string: "\n", attributes: attrs))
            }
        }
        // A separate paragraph prevents subsequent content from joining the last table cell.
        output.append(NSAttributedString(
            string: "\n",
            attributes: attributes(paragraph: paragraph(indent: indent), quotes: quotes)
        ))
    }
}

extension NSAttributedString.Key {
    static let markdownCodeBlock = NSAttributedString.Key("EDMarkdownCodeBlock")
    static let markdownBlockquote = NSAttributedString.Key("EDMarkdownBlockquote")
    static let markdownRule = NSAttributedString.Key("EDMarkdownRule")
}

// MARK: - MarkdownStreamingCache

/// Incrementally renders Markdown streams by freezing completed blocks and updating only the active tail.
struct MarkdownStreamingCache {
    // MARK: Internal

    struct StyleSignature: Equatable {
        // MARK: Lifecycle

        init(renderer: MarkdownRenderer, appearance: NSAppearance) {
            self.fontName = renderer.baseFont.fontName
            self.fontSize = renderer.baseFont.pointSize
            self.foregroundColorDescription = Self.colorDescription(renderer.foregroundColor)
            self.lineSpacing = renderer.lineSpacing
            self.paragraphSpacing = renderer.paragraphSpacing
            self.appearanceName = appearance.name.rawValue
        }

        // MARK: Internal

        let fontName: String
        let fontSize: CGFloat
        let foregroundColorDescription: String
        let lineSpacing: CGFloat
        let paragraphSpacing: CGFloat
        let appearanceName: String

        // MARK: Private

        private static func colorDescription(_ color: NSColor) -> String {
            if let rgb = color.usingColorSpace(.deviceRGB) {
                return String(
                    format: "%.4f,%.4f,%.4f,%.4f",
                    rgb.redComponent,
                    rgb.greenComponent,
                    rgb.blueComponent,
                    rgb.alphaComponent
                )
            }
            return color.description
        }
    }

    private(set) var stablePrefixSource = ""
    private(set) var stablePrefixUTF16Length = 0

    mutating func reset(styleSignature: StyleSignature? = nil) {
        stablePrefixSource = ""
        stablePrefixUTF16Length = 0
        lastStyleSignature = styleSignature
    }

    mutating func update(
        source: String,
        renderer: MarkdownRenderer,
        styleSignature: StyleSignature,
        in textStorage: NSTextStorage
    )
        -> NSRange? {
        let tailStartIndex: String.Index? = if stablePrefixSource.isEmpty {
            source.startIndex
        } else {
            source.range(of: stablePrefixSource, options: [.anchored])?.upperBound
        }

        guard lastStyleSignature == styleSignature,
              let tailStartIndex,
              textStorage.length >= stablePrefixUTF16Length
        else {
            reset(styleSignature: styleSignature)
            let rendered = renderer.render(source, stripTrailingNewline: true)
            textStorage.setAttributedString(rendered)
            return NSRange(location: 0, length: textStorage.length)
        }

        lastStyleSignature = styleSignature
        let tailOffset = stablePrefixUTF16Length
        let currentTail = String(source[tailStartIndex...])
        let expectedReplacement = NSMutableAttributedString()

        if let split = MarkdownBlockParser().splitStablePrefix(in: currentTail) {
            let newStableAttr = renderer.render(split.prefix, stripTrailingNewline: false)
            let remainingTailAttr = renderer.render(split.tail, stripTrailingNewline: true)
            expectedReplacement.append(newStableAttr)
            expectedReplacement.append(remainingTailAttr)
            stablePrefixSource += split.prefix
            stablePrefixUTF16Length += newStableAttr.length
        } else {
            expectedReplacement.append(renderer.render(currentTail, stripTrailingNewline: true))
        }

        return applyTailDiff(
            expectedTail: expectedReplacement,
            atUTF16Offset: tailOffset,
            in: textStorage
        )
    }

    // MARK: Private

    private var lastStyleSignature: StyleSignature?

    private func applyTailDiff(
        expectedTail: NSAttributedString,
        atUTF16Offset tailOffset: Int,
        in textStorage: NSTextStorage
    )
        -> NSRange? {
        let existingTailLength = max(0, textStorage.length - tailOffset)
        let commonPrefixLength = matchingPrefixUTF16Length(
            in: textStorage,
            tailOffset: tailOffset,
            existingTailLength: existingTailLength,
            expectedTail: expectedTail
        )

        if commonPrefixLength == existingTailLength, commonPrefixLength == expectedTail.length {
            return nil
        }

        let replaceStart = tailOffset + commonPrefixLength
        let replaceRange = NSRange(location: replaceStart, length: max(0, textStorage.length - replaceStart))
        let replacement = expectedTail.attributedSubstring(
            from: NSRange(location: commonPrefixLength, length: expectedTail.length - commonPrefixLength)
        )
        textStorage.replaceCharacters(in: replaceRange, with: replacement)
        return NSRange(location: replaceStart, length: replacement.length)
    }

    private func matchingPrefixUTF16Length(
        in storage: NSTextStorage,
        tailOffset: Int,
        existingTailLength: Int,
        expectedTail: NSAttributedString
    )
        -> Int {
        let existingString = storage.string as NSString
        let expectedString = expectedTail.string as NSString
        let limit = min(existingTailLength, expectedString.length)
        var textMatchLength = 0
        while textMatchLength < limit {
            if existingString.character(at: tailOffset + textMatchLength)
                != expectedString.character(at: textMatchLength) {
                break
            }
            textMatchLength += 1
        }
        // Keep UTF-16 surrogate pairs together when backing off a mismatch.
        if textMatchLength > 0, textMatchLength < limit,
           CFStringIsSurrogateLowCharacter(expectedString.character(at: textMatchLength)) {
            textMatchLength -= 1
        }

        guard textMatchLength > 0 else { return 0 }

        var offset = 0
        while offset < textMatchLength {
            var existingEffective = NSRange(location: 0, length: 0)
            var expectedEffective = NSRange(location: 0, length: 0)
            let existingAttrs = storage.attributes(
                at: tailOffset + offset,
                longestEffectiveRange: &existingEffective,
                in: NSRange(location: tailOffset + offset, length: textMatchLength - offset)
            )
            let expectedAttrs = expectedTail.attributes(
                at: offset,
                longestEffectiveRange: &expectedEffective,
                in: NSRange(location: offset, length: textMatchLength - offset)
            )
            guard attributesMatch(existingAttrs, expectedAttrs) else {
                return offset
            }
            let step = min(existingEffective.length, expectedEffective.length)
            guard step > 0 else { return offset }
            offset += step
        }
        return textMatchLength
    }

    private func attributesMatch(
        _ lhs: [NSAttributedString.Key: Any],
        _ rhs: [NSAttributedString.Key: Any]
    )
        -> Bool {
        guard equalAttribute(lhs[.font], rhs[.font]),
              equalAttribute(lhs[.foregroundColor], rhs[.foregroundColor]),
              equalAttribute(lhs[.backgroundColor], rhs[.backgroundColor]),
              equalAttribute(lhs[.link], rhs[.link]),
              equalAttribute(lhs[.strikethroughStyle], rhs[.strikethroughStyle]),
              equalAttribute(lhs[.underlineStyle], rhs[.underlineStyle]),
              equalAttribute(lhs[.markdownCodeBlock], rhs[.markdownCodeBlock]),
              equalAttribute(lhs[.markdownBlockquote], rhs[.markdownBlockquote]),
              equalAttribute(lhs[.markdownRule], rhs[.markdownRule]),
              equalAttribute(lhs[.markdownMathSource], rhs[.markdownMathSource]),
              paragraphStylesMatch(lhs[.paragraphStyle], rhs[.paragraphStyle]),
              attachmentsMatch(lhs, rhs)
        else {
            return false
        }
        return true
    }

    private func equalAttribute(_ lhs: Any?, _ rhs: Any?) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil):
            true
        case let (left as NSObject, right as NSObject):
            left.isEqual(right)
        default:
            false
        }
    }

    private func paragraphStylesMatch(_ lhs: Any?, _ rhs: Any?) -> Bool {
        switch (lhs as? NSParagraphStyle, rhs as? NSParagraphStyle) {
        case (nil, nil):
            return true
        case let (left?, right?):
            // TextKit alignment / writing direction on storage may have been resolved by TranslationResultLabel
            // from `.natural`, while freshly rendered Markdown always starts `.natural`.
            let alignmentMatches = left.alignment == right.alignment || right.alignment == .natural
            return left.lineSpacing == right.lineSpacing
                && left.paragraphSpacing == right.paragraphSpacing
                && left.paragraphSpacingBefore == right.paragraphSpacingBefore
                && left.firstLineHeadIndent == right.firstLineHeadIndent
                && left.headIndent == right.headIndent
                && left.textBlocks == right.textBlocks
                && left.tabStops == right.tabStops
                && alignmentMatches
        default:
            return false
        }
    }

    private func attachmentsMatch(
        _ lhs: [NSAttributedString.Key: Any],
        _ rhs: [NSAttributedString.Key: Any]
    )
        -> Bool {
        switch (lhs[.attachment] as? NSTextAttachment, rhs[.attachment] as? NSTextAttachment) {
        case (nil, nil):
            return true
        case let (left?, right?):
            if let leftSource = lhs[.markdownMathSource] as? String,
               let rightSource = rhs[.markdownMathSource] as? String {
                return leftSource == rightSource && left.bounds == right.bounds
            }
            return left.isEqual(right)
        default:
            return false
        }
    }
}
