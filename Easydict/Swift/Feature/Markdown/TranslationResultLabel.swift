//
//  TranslationResultLabel.swift
//  Easydict
//
//  Copyright © 2026 izual. All rights reserved.
//

import AppKit
import QuartzCore

// MARK: - TranslationResultLabel

/// Explicit paragraph direction and alignment for results, independent of the interface language,
/// plus DisplayLink-paced streaming reveal and trailing character fade-in.
@objc(EZTranslationResultLabel)
final class TranslationResultLabel: MarkdownLabel {
    // MARK: Lifecycle

    deinit {
        frameDriver?.stop()
    }

    // MARK: Internal

    @objc var onStreamingDisplayDidChange: (() -> ())?
    @objc var onStreamingTextDidCatchUp: (() -> ())?

    @objc var hasPendingStreamingText: Bool {
        !pacer.isCaughtUp
    }

    @objc var isStreamingPresentationActive: Bool {
        !pacer.isCaughtUp || fadeTracker.hasActiveSegments || frameDriver?.isRunning == true
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil {
            shouldFadeInitialTextOnWindowAttach = false
            frameDriver?.stop()
        }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        if shouldFadeInitialTextOnWindowAttach {
            shouldFadeInitialTextOnWindowAttach = false
            startInitialTextFadeIfNeeded()
        } else if !pacer.isCaughtUp || fadeTracker.hasActiveSegments {
            ensureFrameDriverRunning()
        }
    }

    override func updateDisplayedText() {
        guard !isApplyingStreamingUpdate else { return }

        guard let textStorage else {
            super.updateDisplayedText()
            return
        }

        let currentText = text ?? ""
        markdownCache.reset()
        if !isResettingPresentationFromDirectTextChange, currentText != pacer.displayedText {
            pacer.reset(displayedText: currentText, isStreamFinished: !isStreamingActive)
            fadeTracker.clear()
            frameDriver?.stop()
        }

        // Batch base Markdown/plain rendering and paragraph alignment into one TextKit edit pass.
        textStorage.beginEditing()
        super.updateDisplayedText()
        if textStorage.length > 0 {
            applyParagraphDirections(
                in: textStorage,
                affectedRange: NSRange(location: 0, length: textStorage.length)
            )
        }
        textStorage.endEditing()

        if fadeTracker.hasActiveSegments {
            applyFadeAttributes(at: CACurrentMediaTime())
        }
    }

    /// Seeds initial content created alongside the cell without re-typing already received characters.
    @objc
    func seedStreamingText(_ text: String, markdownEnabled: Bool, isStreaming: Bool) {
        isStreamingActive = isStreaming
        pacer.reset(displayedText: text, isStreamFinished: !isStreaming)
        fadeTracker.clear()
        frameDriver?.stop()

        let shouldAnimateInitialFade = isStreaming
            && !text.isEmpty
            && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

        if shouldAnimateInitialFade {
            if window != nil {
                startInitialTextFadeIfNeeded()
            } else {
                shouldFadeInitialTextOnWindowAttach = true
            }
        } else {
            shouldFadeInitialTextOnWindowAttach = false
            clearAllTemporaryFadeAttributes()
        }

        if self.markdownEnabled != markdownEnabled {
            isResettingPresentationFromDirectTextChange = true
            self.markdownEnabled = markdownEnabled
            isResettingPresentationFromDirectTextChange = false
        }
    }

    /// Queues a new streaming target snapshot and drives frame-paced reveal when attached to a window.
    ///
    /// - Returns: `true` when visible text or Markdown state changed synchronously in this call
    ///   (e.g. headless mode, Reduce Motion, final quote cleanup, or style change).
    @objc
    func setStreamingTargetText(
        _ text: String,
        markdownEnabled: Bool,
        isStreamFinished: Bool
    )
        -> Bool {
        isStreamingActive = !isStreamFinished
        let markdownChanged = self.markdownEnabled != markdownEnabled
        if window != nil, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let didSnap = pacer.updateTarget(text, isStreamFinished: isStreamFinished)
            if didSnap || markdownChanged {
                let targetDisplayed = pacer.displayedText
                applyRenderedStreamingText(
                    targetDisplayed,
                    markdownEnabled: markdownEnabled,
                    fadeNewRange: false,
                    now: CACurrentMediaTime()
                )
                if didSnap {
                    fadeTracker.clear()
                    clearAllTemporaryFadeAttributes()
                }
                if !pacer.isCaughtUp || fadeTracker.hasActiveSegments {
                    ensureFrameDriverRunning()
                } else {
                    frameDriver?.stop()
                }
                return true
            }
            if !pacer.isCaughtUp || fadeTracker.hasActiveSegments {
                ensureFrameDriverRunning()
            }
            return false
        }

        shouldFadeInitialTextOnWindowAttach = false
        frameDriver?.stop()
        fadeTracker.clear()
        _ = pacer.updateTarget(text, isStreamFinished: isStreamFinished)
        let flushed = pacer.flush()
        let contentChanged = flushed || markdownChanged || (self.text ?? "") != text
        if contentChanged {
            applyRenderedStreamingText(
                pacer.displayedText,
                markdownEnabled: markdownEnabled,
                fadeNewRange: false,
                now: CACurrentMediaTime()
            )
        }
        clearAllTemporaryFadeAttributes()
        return contentChanged
    }

    @objc
    func stopStreamingPresentation(flush: Bool) {
        shouldFadeInitialTextOnWindowAttach = false
        frameDriver?.stop()
        if flush, pacer.flush() {
            applyRenderedStreamingText(
                pacer.displayedText,
                markdownEnabled: markdownEnabled,
                fadeNewRange: false,
                now: CACurrentMediaTime()
            )
        }
        fadeTracker.clear()
        clearAllTemporaryFadeAttributes()
    }

    @discardableResult
    func stepStreamingPresentation(now: CFTimeInterval, deltaTime: TimeInterval) -> Bool {
        let wasCaughtUp = pacer.isCaughtUp
        let didAdvance = pacer.advance(deltaTime: deltaTime, markdownAware: markdownEnabled)
        if didAdvance {
            applyRenderedStreamingText(
                pacer.displayedText,
                markdownEnabled: markdownEnabled,
                fadeNewRange: true,
                now: now,
                frameDuration: deltaTime
            )
        } else if fadeTracker.hasActiveSegments {
            applyFadeAttributes(at: now)
        }

        if pacer.isCaughtUp, !fadeTracker.hasActiveSegments {
            frameDriver?.stop()
        }

        if didAdvance {
            onStreamingDisplayDidChange?()
        }
        if !wasCaughtUp, pacer.isCaughtUp, !isStreamingActive {
            onStreamingTextDidCatchUp?()
        }
        return didAdvance
    }

    // MARK: Private

    // Unicode bidi classes skip neutral punctuation and numbers, including list markers.
    private static let firstStrongCharacter = try! NSRegularExpression(
        pattern: #"(?<rtl>[\p{bc=R}\p{bc=AL}])|\p{bc=L}"#
    )

    private var pacer = StreamingTextPacer()
    private var fadeTracker = StreamingFadeTracker()
    private var markdownCache = MarkdownStreamingCache()
    private var frameDriver: StreamingFrameDriver?
    private var lastPlainStyleSignature: PlainStyleSignature?
    private var isApplyingStreamingUpdate = false
    private var isResettingPresentationFromDirectTextChange = false
    private var isStreamingActive = false
    private var shouldFadeInitialTextOnWindowAttach = false

    private static func writingDirection(in text: NSString, range: NSRange) -> NSWritingDirection {
        guard let match = firstStrongCharacter.firstMatch(in: text as String, range: range) else {
            return .leftToRight
        }
        return match.range(withName: "rtl").location != NSNotFound ? .rightToLeft : .leftToRight
    }

    private func startInitialTextFadeIfNeeded() {
        guard let textStorage, textStorage.length > 0 else { return }
        let now = CACurrentMediaTime()
        fadeTracker.clear()
        let initialStagger = min(0.08, Double(textStorage.length) * 0.012)
        fadeTracker.recordReveal(
            range: NSRange(location: 0, length: textStorage.length),
            in: textStorage.string as NSString,
            at: now,
            staggerDuration: initialStagger
        )
        applyFadeAttributes(at: now)
        ensureFrameDriverRunning()
    }

    private func ensureFrameDriverRunning() {
        guard window != nil else { return }
        let driver: StreamingFrameDriver
        if let existing = frameDriver {
            driver = existing
        } else {
            driver = StreamingFrameDriver { [weak self] now, deltaTime in
                _ = self?.stepStreamingPresentation(now: now, deltaTime: deltaTime)
            }
            frameDriver = driver
        }
        driver.start(on: self)
    }

    private func applyRenderedStreamingText(
        _ newText: String,
        markdownEnabled newMarkdownEnabled: Bool,
        fadeNewRange: Bool,
        now: CFTimeInterval,
        frameDuration: TimeInterval = 1.0 / 60.0
    ) {
        let selectedRanges = self.selectedRanges
        let previousUTF16Length = textStorage?.length ?? 0

        isApplyingStreamingUpdate = true
        defer { isApplyingStreamingUpdate = false }

        if self.markdownEnabled != newMarkdownEnabled {
            self.markdownEnabled = newMarkdownEnabled
            markdownCache.reset()
        }
        updateStoredTextWithoutRendering(newText)

        guard let textStorage else {
            restoreValidSelectedRanges(selectedRanges)
            return
        }

        let mutatedRange: NSRange?
        if newMarkdownEnabled {
            mutatedRange = updateMarkdownTextStorage(source: newText, in: textStorage)
        } else {
            markdownCache.reset()
            mutatedRange = updatePlainTextStorage(source: newText, in: textStorage)
        }

        let newUTF16Length = textStorage.length
        if fadeNewRange {
            if newUTF16Length > previousUTF16Length {
                let grownRange = NSRange(
                    location: previousUTF16Length,
                    length: newUTF16Length - previousUTF16Length
                )
                fadeTracker.recordReveal(
                    range: grownRange,
                    in: textStorage.string as NSString,
                    at: now,
                    staggerDuration: frameDuration
                )
            } else if newUTF16Length < previousUTF16Length {
                fadeTracker.clamp(toLength: newUTF16Length)
            }
        } else if newUTF16Length < previousUTF16Length {
            fadeTracker.clamp(toLength: newUTF16Length)
        }

        // Apply fade attributes synchronously right after the TextKit edit so newly revealed
        // glyphs start faded instead of flashing at full opacity for one frame.
        if fadeTracker.hasActiveSegments {
            applyFadeAttributes(at: now)
        } else if mutatedRange != nil {
            needsDisplay = true
        }

        restoreValidSelectedRanges(selectedRanges)
    }

    private func updateMarkdownTextStorage(source: String, in textStorage: NSTextStorage) -> NSRange? {
        guard !source.isEmpty else {
            markdownCache.reset()
            guard textStorage.length > 0 else { return nil }
            textStorage.beginEditing()
            textStorage.setAttributedString(NSAttributedString())
            textStorage.endEditing()
            return NSRange(location: 0, length: 0)
        }

        var mutatedRange: NSRange?
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let renderer = MarkdownRenderer(
                baseFont: font ?? .systemFont(ofSize: 14),
                foregroundColor: resolvedTextForegroundColor,
                lineSpacing: lineSpacing,
                paragraphSpacing: paragraphSpacing
            )
            let signature = MarkdownStreamingCache.StyleSignature(
                renderer: renderer,
                appearance: effectiveAppearance
            )
            textStorage.beginEditing()
            mutatedRange = markdownCache.update(
                source: source,
                renderer: renderer,
                styleSignature: signature,
                in: textStorage
            )
            if let mutatedRange, mutatedRange.length > 0, textStorage.length > 0 {
                applyParagraphDirections(in: textStorage, affectedRange: mutatedRange)
            }
            textStorage.endEditing()
        }
        return mutatedRange
    }

    private func updatePlainTextStorage(source: String, in textStorage: NSTextStorage) -> NSRange? {
        var mutatedRange: NSRange?
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let baseFont = font ?? .systemFont(ofSize: 14)
            let color = resolvedTextForegroundColor
            let signature = PlainStyleSignature(
                fontName: baseFont.fontName,
                fontSize: baseFont.pointSize,
                colorDescription: color.usingColorSpace(.deviceRGB)?.description ?? color.description,
                lineSpacing: lineSpacing,
                paragraphSpacing: paragraphSpacing,
                appearanceName: effectiveAppearance.name.rawValue
            )

            let currentString = textStorage.string
            let appendRange = (lastPlainStyleSignature == signature && !currentString.isEmpty)
                ? source.range(of: currentString, options: [.anchored])
                : nil
            lastPlainStyleSignature = signature

            textStorage.beginEditing()
            if let appendRange {
                let appended = String(source[appendRange.upperBound...])
                guard !appended.isEmpty else {
                    textStorage.endEditing()
                    return
                }
                let attrs = plainAttributes(font: baseFont, color: color)
                let insertLocation = textStorage.length
                let appendedAttr = NSAttributedString(string: appended, attributes: attrs)
                textStorage.replaceCharacters(
                    in: NSRange(location: insertLocation, length: 0),
                    with: appendedAttr
                )
                let range = NSRange(location: insertLocation, length: appendedAttr.length)
                applyParagraphDirections(in: textStorage, affectedRange: range)
                mutatedRange = range
            } else {
                let fullAttr: NSAttributedString
                if source.isEmpty {
                    fullAttr = NSAttributedString()
                } else {
                    fullAttr = NSAttributedString(
                        string: source,
                        attributes: plainAttributes(font: baseFont, color: color)
                    )
                }
                textStorage.setAttributedString(fullAttr)
                let range = NSRange(location: 0, length: textStorage.length)
                if range.length > 0 {
                    applyParagraphDirections(in: textStorage, affectedRange: range)
                }
                mutatedRange = range
            }
            textStorage.endEditing()
        }
        return mutatedRange
    }

    private func plainAttributes(font: NSFont, color: NSColor) -> [NSAttributedString.Key: Any] {
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = lineSpacing
        paragraphStyle.paragraphSpacing = paragraphSpacing
        return [
            .paragraphStyle: paragraphStyle,
            .kern: 0.2,
            .font: font,
            .foregroundColor: color,
        ]
    }

    private func applyParagraphDirections(in textStorage: NSTextStorage, affectedRange: NSRange) {
        let totalLength = textStorage.length
        guard totalLength > 0 else { return }

        let safeLocation = min(max(0, affectedRange.location), totalLength - 1)
        let safeMax = min(totalLength, safeLocation + max(1, affectedRange.length))
        let clampedRange = NSRange(location: safeLocation, length: safeMax - safeLocation)

        // Work from a snapshot so paragraph edits preserve all inline rendering attributes.
        let rendered = NSAttributedString(attributedString: textStorage)
        let text = rendered.string as NSString
        let enclosingParagraphs = text.paragraphRange(for: clampedRange)

        text.enumerateSubstrings(
            in: enclosingParagraphs,
            options: [.byParagraphs, .substringNotRequired]
        ) { _, _, paragraphRange, _ in
            guard paragraphRange.location < rendered.length else { return }
            let original = rendered.attribute(.paragraphStyle, at: paragraphRange.location, effectiveRange: nil)
                as? NSParagraphStyle ?? .default
            let style = original.mutableCopy() as! NSMutableParagraphStyle
            guard style.alignment != .center else { return }
            let isCode = rendered.attribute(.markdownCodeBlock, at: paragraphRange.location, effectiveRange: nil)
                as? Bool ?? false
            // Natural alignment can follow the app locale. Resolve content explicitly so
            // a short final Urdu line aligns with the paragraph's right edge.
            let direction = isCode ? NSWritingDirection.leftToRight : Self.writingDirection(
                in: text,
                range: paragraphRange
            )
            if style.textBlocks.isEmpty {
                style.alignment = direction == .rightToLeft ? .right : .left
            }
            style.baseWritingDirection = direction
            textStorage.addAttribute(.paragraphStyle, value: style, range: paragraphRange)
        }
    }

    private func applyFadeAttributes(at now: CFTimeInterval) {
        guard let layoutManager, let textStorage else { return }
        let totalLength = textStorage.length
        let evaluated = fadeTracker.evaluate(at: now, maxLength: totalLength, in: textStorage.string as NSString)
        guard !evaluated.completed.isEmpty || !evaluated.active.isEmpty else { return }

        var dirtyRect = NSRect.null
        effectiveAppearance.performAsCurrentDrawingAppearance {
            for range in evaluated.completed where range.length > 0 && NSMaxRange(range) <= totalLength {
                layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: range)
                dirtyRect = dirtyRect.union(boundingRect(for: range, in: layoutManager))
            }

            let fallbackColor = resolvedTextForegroundColor
            for item in evaluated.active where item.range.length > 0 && NSMaxRange(item.range) <= totalLength {
                textStorage.enumerateAttribute(.foregroundColor, in: item.range) { value, subRange, _ in
                    let baseColor = (value as? NSColor) ?? fallbackColor
                    // Resolve catalog colors into their native component space (P3/sRGB) without forcing deviceRGB.
                    let componentColor = baseColor.usingType(.componentBased) ?? baseColor
                    let faded = componentColor.withAlphaComponent(componentColor.alphaComponent * item.alpha)
                    layoutManager.addTemporaryAttributes([.foregroundColor: faded], forCharacterRange: subRange)
                }
                dirtyRect = dirtyRect.union(boundingRect(for: item.range, in: layoutManager))
            }
        }
        invalidateFadeRect(dirtyRect)
    }

    private func boundingRect(for characterRange: NSRange, in layoutManager: NSLayoutManager) -> NSRect {
        guard let textContainer else { return .null }
        let glyphRange = layoutManager.glyphRange(forCharacterRange: characterRange, actualCharacterRange: nil)
        guard glyphRange.length > 0 else { return .null }
        var rect = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
        guard !rect.isNull, !rect.isEmpty else { return .null }
        let origin = textContainerOrigin
        rect.origin.x += origin.x
        rect.origin.y += origin.y
        return rect.insetBy(dx: -4, dy: -4)
    }

    private func invalidateFadeRect(_ dirtyRect: NSRect) {
        if textContainer == nil {
            needsDisplay = true
        } else if !dirtyRect.isNull, !dirtyRect.isEmpty {
            let clamped = dirtyRect.intersection(bounds)
            if !clamped.isEmpty {
                setNeedsDisplay(clamped)
            }
        }
    }

    private func clearAllTemporaryFadeAttributes() {
        guard let layoutManager, let textStorage, textStorage.length > 0 else { return }
        layoutManager.removeTemporaryAttribute(
            .foregroundColor,
            forCharacterRange: NSRange(location: 0, length: textStorage.length)
        )
        needsDisplay = true
    }

    private func restoreValidSelectedRanges(_ selectedRanges: [NSValue]) {
        guard !selectedRanges.isEmpty else { return }
        let totalLength = (string as NSString).length
        let validRanges = selectedRanges.filter { value in
            let range = value.rangeValue
            return range.length > 0 && NSMaxRange(range) <= totalLength
        }
        if !validRanges.isEmpty {
            self.selectedRanges = validRanges
        }
    }
}

// MARK: - PlainStyleSignature

private struct PlainStyleSignature: Equatable {
    let fontName: String
    let fontSize: CGFloat
    let colorDescription: String
    let lineSpacing: CGFloat
    let paragraphSpacing: CGFloat
    let appearanceName: String
}

// MARK: - StreamingTextPacer

/// Decouples uneven network SSE chunks from per-frame character presentation.
struct StreamingTextPacer {
    // MARK: Internal

    private(set) var displayedText = ""
    private(set) var targetText = ""
    private(set) var isStreamFinished = false

    var isCaughtUp: Bool {
        pendingReadIndex >= pendingCharacters.count && displayedText == targetText
    }

    mutating func reset(displayedText: String = "", isStreamFinished: Bool = false) {
        self.displayedText = displayedText
        self.targetText = displayedText
        self.isStreamFinished = isStreamFinished
        pendingCharacters.removeAll(keepingCapacity: true)
        pendingReadIndex = 0
        carry = 0
        smoothedVelocity = 0
    }

    /// Updates the desired target string.
    ///
    /// - Returns: `true` if `displayedText` had to snap immediately (for example, when final
    ///   post-processing alters already-visible leading characters).
    mutating func updateTarget(_ newTarget: String, isStreamFinished: Bool) -> Bool {
        self.isStreamFinished = isStreamFinished
        if newTarget == targetText {
            return false
        }

        if targetText.isEmpty {
            pendingCharacters.append(contentsOf: newTarget)
            targetText = newTarget
            return false
        }

        if let prefixRange = newTarget.range(of: targetText, options: [.anchored]) {
            let appended = newTarget[prefixRange.upperBound...]
            pendingCharacters.append(contentsOf: appended)
            targetText = newTarget
            return false
        }

        if displayedText.isEmpty {
            targetText = newTarget
            pendingCharacters = Array(newTarget)
            pendingReadIndex = 0
            return false
        }

        if let prefixRange = newTarget.range(of: displayedText, options: [.anchored]) {
            targetText = newTarget
            pendingCharacters = Array(newTarget[prefixRange.upperBound...])
            pendingReadIndex = 0
            return false
        }

        displayedText = newTarget
        targetText = newTarget
        pendingCharacters.removeAll(keepingCapacity: true)
        pendingReadIndex = 0
        carry = 0
        smoothedVelocity = 0
        return true
    }

    /// Advances revealed characters for a single frame of `deltaTime` seconds.
    mutating func advance(deltaTime: TimeInterval, markdownAware: Bool) -> Bool {
        let dt = min(max(deltaTime, 1.0 / 240.0), 1.0 / 20.0)
        let backlog = pendingCharacters.count - pendingReadIndex
        guard backlog > 0 else {
            carry = 0
            if smoothedVelocity > 0 {
                smoothedVelocity *= exp(-dt * velocityResponseRate)
                if smoothedVelocity < 1.0 {
                    smoothedVelocity = 0
                }
            }
            return false
        }

        let catchUp = isStreamFinished ? finishingCatchUpSeconds : activeCatchUpSeconds
        let minRate = isStreamFinished ? minFinishingRate : minActiveRate
        let desiredRate = max(minRate, Double(backlog) / catchUp)
        let smoothing = 1.0 - exp(-dt * velocityResponseRate)
        if smoothedVelocity < minRate {
            smoothedVelocity = minRate
        }
        smoothedVelocity += (desiredRate - smoothedVelocity) * smoothing

        carry += smoothedVelocity * dt
        var revealCount = min(backlog, Int(floor(carry)))
        guard revealCount > 0 else { return false }
        carry -= Double(revealCount)

        if markdownAware, revealCount < backlog {
            let extra = markdownBoundaryLookahead(
                from: pendingReadIndex,
                initialCount: revealCount
            )
            if extra > 0 {
                revealCount += extra
                carry = max(0, carry - Double(extra))
            }
        }

        let endIndex = pendingReadIndex + revealCount
        displayedText.append(contentsOf: pendingCharacters[pendingReadIndex ..< endIndex])
        pendingReadIndex = endIndex
        if pendingReadIndex >= pendingCharacters.count {
            pendingCharacters.removeAll(keepingCapacity: true)
            pendingReadIndex = 0
            carry = 0
        } else if pendingReadIndex >= compactionThreshold {
            pendingCharacters.removeFirst(pendingReadIndex)
            pendingReadIndex = 0
        }
        return true
    }

    @discardableResult
    mutating func flush() -> Bool {
        guard !isCaughtUp else { return false }
        displayedText = targetText
        pendingCharacters.removeAll(keepingCapacity: true)
        pendingReadIndex = 0
        carry = 0
        smoothedVelocity = 0
        return true
    }

    // MARK: Private

    private let activeCatchUpSeconds = 0.24
    private let finishingCatchUpSeconds = 0.18
    private let minActiveRate = 18.0
    private let minFinishingRate = 32.0
    private let velocityResponseRate = 5.5
    private let maxMarkdownLookahead = 4
    private let compactionThreshold = 512

    private var pendingCharacters: [Character] = []
    private var pendingReadIndex = 0
    private var carry = 0.0
    private var smoothedVelocity = 0.0

    /// Extends a cut by a few buffered characters so short Markdown delimiters do not flash literally.
    private func markdownBoundaryLookahead(from startIndex: Int, initialCount: Int) -> Int {
        let cutIndex = startIndex + initialCount
        guard cutIndex > startIndex, cutIndex < pendingCharacters.count else { return 0 }

        let boundaryChar = pendingCharacters[cutIndex - 1]
        let remaining = min(maxMarkdownLookahead, pendingCharacters.count - cutIndex)
        guard remaining > 0 else { return 0 }

        let repeatedDelimiters: Set<Character> = ["*", "_", "`", "#", "~", "$"]
        if repeatedDelimiters.contains(boundaryChar) {
            var extra = 0
            while extra < remaining, pendingCharacters[cutIndex + extra] == boundaryChar {
                extra += 1
            }
            if boundaryChar == "#",
               extra < remaining,
               pendingCharacters[cutIndex + extra] == " " {
                extra += 1
            }
            return extra
        }

        if boundaryChar == "\\" {
            return 1
        }

        if boundaryChar == "-" || boundaryChar == ">" || boundaryChar == "+" {
            let isAtLineStart = (cutIndex - 1 == startIndex && (displayedText.isEmpty || displayedText.last == "\n"))
                || (cutIndex - 2 >= startIndex && pendingCharacters[cutIndex - 2] == "\n")
            if isAtLineStart, pendingCharacters[cutIndex] == " " {
                return 1
            }
        }

        return 0
    }
}

// MARK: - StreamingFadeTracker

/// Tracks timestamps of recently revealed text ranges so layoutManager temporary attributes fade smoothly.
struct StreamingFadeTracker {
    // MARK: Internal

    struct FadeSlice {
        let range: NSRange
        let alpha: CGFloat
    }

    let fadeDuration: CFTimeInterval = 0.30
    let maxActiveUTF16Length = 64
    let safetyRampUTF16Length = 16
    let minimumAlpha = 0.0

    var hasActiveSegments: Bool {
        !segments.isEmpty
    }

    mutating func clear() {
        segments.removeAll(keepingCapacity: true)
    }

    mutating func clamp(toLength maxLength: Int) {
        guard maxLength > 0 else {
            segments.removeAll(keepingCapacity: true)
            return
        }
        segments = segments.compactMap { segment in
            guard segment.location < maxLength else { return nil }
            let clampedLength = min(segment.length, maxLength - segment.location)
            guard clampedLength > 0 else { return nil }
            return Segment(location: segment.location, length: clampedLength, startTime: segment.startTime)
        }
    }

    mutating func recordReveal(
        range: NSRange,
        in text: NSString? = nil,
        at now: CFTimeInterval,
        staggerDuration: TimeInterval = 1.0 / 60.0
    ) {
        guard range.length > 0, range.location >= 0 else { return }
        let units = composedRanges(for: range, in: text)
        guard !units.isEmpty else { return }

        var selectedUnits: [NSRange] = []
        var accumulatedUTF16 = 0
        for unit in units.reversed() {
            if !selectedUnits.isEmpty, accumulatedUTF16 + unit.length > maxActiveUTF16Length {
                break
            }
            selectedUnits.append(unit)
            accumulatedUTF16 += unit.length
        }
        selectedUnits.reverse()

        let effectiveAnchor = selectedUnits.first?.location ?? range.location
        clamp(toLength: effectiveAnchor)

        // Preserve monotonic left-to-right fade order if an earlier staggered wave is still ahead of `now`.
        let maxForwardLead: CFTimeInterval = 0.08
        let baseStart: CFTimeInterval
        if let lastStart = segments.last?.startTime, lastStart >= now {
            baseStart = min(lastStart + 0.002, now + maxForwardLead)
        } else {
            baseStart = now
        }

        if selectedUnits.count == 1, let unit = selectedUnits.first {
            segments.append(Segment(location: unit.location, length: unit.length, startTime: baseStart))
            return
        }

        // Forward micro-stagger per composed character so every glyph starts at 0% opacity
        // and forms a smooth left-to-right fade wave without splitting surrogate pairs.
        let spread = min(max(staggerDuration, 0.004), maxForwardLead)
        let availableLead = max(0, (now + maxForwardLead) - baseStart)
        let effectiveSpread = min(spread, availableLead)
        for (index, unit) in selectedUnits.enumerated() {
            let fraction = Double(index) / Double(selectedUnits.count)
            let unitStartTime = baseStart + effectiveSpread * fraction
            segments.append(Segment(location: unit.location, length: unit.length, startTime: unitStartTime))
        }
    }

    mutating func evaluate(
        at now: CFTimeInterval,
        maxLength: Int,
        in text: NSString? = nil
    )
        -> (active: [FadeSlice], completed: [NSRange]) {
        clamp(toLength: maxLength)
        guard !segments.isEmpty else { return ([], []) }

        var fadeWindowStart = max(0, maxLength - maxActiveUTF16Length)
        if fadeWindowStart > 0, let text, fadeWindowStart < text.length {
            fadeWindowStart = text.rangeOfComposedCharacterSequence(at: fadeWindowStart).location
        }

        var remaining: [Segment] = []
        var active: [FadeSlice] = []
        var completed: [NSRange] = []

        for segment in segments {
            let segmentEnd = segment.location + segment.length
            if segmentEnd <= fadeWindowStart {
                completed.append(NSRange(location: segment.location, length: segment.length))
                continue
            }

            var activeLocation = segment.location
            var activeLength = segment.length
            if activeLocation < fadeWindowStart {
                let promotedLength = fadeWindowStart - activeLocation
                completed.append(NSRange(location: activeLocation, length: promotedLength))
                activeLocation = fadeWindowStart
                activeLength -= promotedLength
            }

            guard activeLength > 0 else { continue }
            let range = NSRange(location: activeLocation, length: activeLength)
            let elapsed = now - segment.startTime
            if elapsed >= fadeDuration {
                completed.append(range)
            } else {
                // Smoothstep (ease-in-out) starts with zero slope at 0% opacity so characters
                // emerge softly from the background instead of popping in abruptly.
                let timeProgress = min(max(elapsed / fadeDuration, 0), 1)
                let timeSmoothstep = timeProgress * timeProgress * (3.0 - 2.0 * timeProgress)
                let timeAlpha = minimumAlpha + (1.0 - minimumAlpha) * timeSmoothstep

                // Keep normal streaming 100% time-driven across the newest 48 UTF-16 units while
                // gently ramping the oldest 16 units of the 64-unit safety window to 1.0 so fast
                // local streams never snap when crossing `fadeWindowStart`.
                let rampStart = maxActiveUTF16Length - safetyRampUTF16Length
                let distanceFromEnd = max(0, maxLength - (activeLocation + activeLength))
                let safetyAlpha: Double
                if distanceFromEnd > rampStart {
                    let rampProgress = min(1.0, Double(distanceFromEnd - rampStart) / Double(safetyRampUTF16Length))
                    safetyAlpha = rampProgress * rampProgress * (3.0 - 2.0 * rampProgress)
                } else {
                    safetyAlpha = 0
                }

                let alpha = CGFloat(max(timeAlpha, safetyAlpha))
                active.append(FadeSlice(range: range, alpha: alpha))
                remaining.append(Segment(location: activeLocation, length: activeLength, startTime: segment.startTime))
            }
        }

        segments = remaining
        return (active, completed)
    }

    // MARK: Private

    private struct Segment {
        let location: Int
        let length: Int
        let startTime: CFTimeInterval
    }

    private var segments: [Segment] = []

    private func composedRanges(for range: NSRange, in text: NSString?) -> [NSRange] {
        guard let text, text.length >= NSMaxRange(range) else {
            return (0 ..< range.length).map { NSRange(location: range.location + $0, length: 1) }
        }

        var units: [NSRange] = []
        var cursor = range.location
        let limit = NSMaxRange(range)
        while cursor < limit {
            let unit = text.rangeOfComposedCharacterSequence(at: cursor)
            guard unit.length > 0 else { break }
            units.append(unit)
            let nextCursor = NSMaxRange(unit)
            guard nextCursor > cursor else { break }
            cursor = nextCursor
        }
        return units
    }
}

// MARK: - StreamingFrameDriver

private final class StreamingFrameDriver {
    // MARK: Lifecycle

    init(onFrame: @escaping (CFTimeInterval, TimeInterval) -> ()) {
        self.onFrame = onFrame
    }

    deinit {
        stop()
    }

    // MARK: Internal

    var isRunning: Bool {
        displayLinkStorage != nil || fallbackTimer != nil
    }

    func start(on view: NSView) {
        guard !isRunning else { return }
        lastTimestamp = CACurrentMediaTime()

        let proxy = DisplayLinkProxy { [weak self] in
            self?.handleFrame()
        }
        self.proxy = proxy

        if #available(macOS 14.0, *) {
            let link = view.displayLink(target: proxy, selector: #selector(DisplayLinkProxy.step))
            link.add(to: .main, forMode: .common)
            displayLinkStorage = link
        } else {
            let timer = Timer(
                timeInterval: 1.0 / 60.0,
                target: proxy,
                selector: #selector(DisplayLinkProxy.step),
                userInfo: nil,
                repeats: true
            )
            RunLoop.main.add(timer, forMode: .common)
            fallbackTimer = timer
        }
    }

    func stop() {
        if #available(macOS 14.0, *), let link = displayLinkStorage as? CADisplayLink {
            link.invalidate()
        }
        displayLinkStorage = nil
        fallbackTimer?.invalidate()
        fallbackTimer = nil
        proxy = nil
        lastTimestamp = 0
    }

    // MARK: Private

    private let onFrame: (CFTimeInterval, TimeInterval) -> ()
    private var displayLinkStorage: AnyObject?
    private var fallbackTimer: Timer?
    private var proxy: DisplayLinkProxy?
    private var lastTimestamp: CFTimeInterval = 0

    private func handleFrame() {
        let now = CACurrentMediaTime()
        let rawDelta = lastTimestamp > 0 ? (now - lastTimestamp) : (1.0 / 60.0)
        lastTimestamp = now
        let deltaTime = min(max(rawDelta, 1.0 / 240.0), 1.0 / 20.0)
        onFrame(now, deltaTime)
    }
}

// MARK: - DisplayLinkProxy

private final class DisplayLinkProxy: NSObject {
    // MARK: Lifecycle

    init(handler: @escaping () -> ()) {
        self.handler = handler
    }

    // MARK: Internal

    @objc
    func step() {
        handler()
    }

    // MARK: Private

    private let handler: () -> ()
}
