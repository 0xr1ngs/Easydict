//
//  MarkdownToggleButton.swift
//  Easydict
//
//  Created by Lin on 2026/4/30.
//  Copyright © 2026 izual. All rights reserved.
//

import AppKit

/// Switches between rendered Markdown and its source.
@objc(EDMarkdownToggleButton)
final class MarkdownToggleButton: EZHoverButton {
    // MARK: Lifecycle

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    // MARK: Internal

    /// Callback invoked when the user clicks the button. Set from the host
    /// view to refresh the result with the toggled state.
    @objc var clickAction: (() -> ())?

    /// Whether Markdown rendering is currently active for the owning result.
    /// Drives the icon color and the accessibility / tooltip strings.
    @objc var markdownEnabled: Bool = true {
        didSet {
            guard oldValue != markdownEnabled else { return }
            applyVisualState()
        }
    }

    /// Draws a crisp vector template Markdown badge (`M↓`) proportioned to match 16×16 toolbar icons.
    static func makeMarkdownBadgeImage() -> NSImage {
        let size = NSSize(width: 17, height: 12)
        let image = NSImage(size: size, flipped: true) { _ in
            NSColor.black.setStroke()

            let borderRect = NSRect(x: 0.75, y: 0.75, width: 15.5, height: 10.5)
            let borderPath = NSBezierPath(roundedRect: borderRect, xRadius: 2.2, yRadius: 2.2)
            borderPath.lineWidth = 1.2
            borderPath.stroke()

            let mPath = NSBezierPath()
            mPath.lineWidth = 1.3
            mPath.lineCapStyle = .round
            mPath.lineJoinStyle = .round
            mPath.move(to: NSPoint(x: 3.3, y: 8.6))
            mPath.line(to: NSPoint(x: 3.3, y: 3.4))
            mPath.line(to: NSPoint(x: 6.0, y: 6.4))
            mPath.line(to: NSPoint(x: 8.7, y: 3.4))
            mPath.line(to: NSPoint(x: 8.7, y: 8.6))
            mPath.stroke()

            let arrowPath = NSBezierPath()
            arrowPath.lineWidth = 1.3
            arrowPath.lineCapStyle = .round
            arrowPath.lineJoinStyle = .round
            arrowPath.move(to: NSPoint(x: 12.6, y: 3.3))
            arrowPath.line(to: NSPoint(x: 12.6, y: 8.4))
            arrowPath.move(to: NSPoint(x: 10.8, y: 6.7))
            arrowPath.line(to: NSPoint(x: 12.6, y: 8.6))
            arrowPath.line(to: NSPoint(x: 14.4, y: 6.7))
            arrowPath.stroke()

            return true
        }
        image.isTemplate = true
        return image
    }

    // MARK: Private

    private func configure() {
        cornerRadius = 5
        image = Self.makeMarkdownBadgeImage()

        clickBlock = { [weak self] _ in
            self?.clickAction?()
        }

        executeOnAppearanceChange { [weak self] _, _ in
            self?.applyVisualState()
        }
    }

    private func applyVisualState() {
        let onColor: NSColor = isDarkMode
            ? .ez_imageTintDark()
            : .ez_imageTintLight()
        let offColor = onColor.withAlphaComponent(0.35)

        contentTintColor = markdownEnabled ? onColor : offColor

        toolTip = markdownEnabled
            ? String(localized: "markdown.toggle.tooltip.on")
            : String(localized: "markdown.toggle.tooltip.off")
    }
}
