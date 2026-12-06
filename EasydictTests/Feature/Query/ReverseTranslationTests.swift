//
//  ReverseTranslationTests.swift
//  EasydictTests
//
//  Created by tisfeng on 2026/9/5.
//

import AppKit
import Defaults
@testable import Easydict
import ObjectiveC
import Testing

// MARK: - ReverseTranslationTests

/// Exercises the real controller and language cell without starting a query window
/// or contacting translation services. Captures the cell's query callback and
/// restores the language preferences that the production toggle updates.
@MainActor
@Suite("Reverse Translation", .serialized, .tags(.unit))
struct ReverseTranslationTests {
    // MARK: Internal

    @Test("Auto source reverses to the detected language, not an Auto target")
    func detectedSource() throws {
        try withFixture { controller, model, service in
            model.detectedLanguage = .japanese
            #expect(model.queryFromLanguage == .japanese)
            #expect(model.queryTargetLanguage == .simplifiedChinese)

            controller.perform(NSSelectorFromString("toggleTranslationLanguages"))

            #expect(model.inputText == "你好")
            #expect(model.userSourceLanguage == .simplifiedChinese)
            #expect(model.userTargetLanguage == .japanese)
            #expect(model.queryTargetLanguage == .japanese)
            #expect(model.ocrImage == nil)
            #expect(model.actionType == .inputQuery)
            #expect(service.result.translatedText == "你好")
        }
    }

    @Test("Explicit languages still reverse with completed stream output")
    func explicitSource() throws {
        try withFixture { controller, model, service in
            model.userSourceLanguage = .english
            service.result.from = .english
            service.streaming = true
            service.result.isStreamFinished = true

            controller.perform(NSSelectorFromString("toggleTranslationLanguages"))

            #expect(model.inputText == "你好")
            #expect(model.userSourceLanguage == .simplifiedChinese)
            #expect(model.userTargetLanguage == .english)
        }
    }

    @Test(
        "Unavailable results preserve the original text and language-only swap",
        arguments: ["empty", "whitespace", "loading", "streaming", "error", "stale"]
    )
    func unavailableResult(state: String) throws {
        try withFixture { controller, model, service in
            makeResultUnavailable(state, controller: controller, service: service)

            controller.perform(NSSelectorFromString("toggleTranslationLanguages"))

            #expect(model.inputText == "こんにちは")
            #expect(model.userSourceLanguage == .simplifiedChinese)
            #expect(model.userTargetLanguage == .auto)
            #expect(model.ocrImage != nil)
            #expect(model.actionType == .ocrQuery)
        }
    }

    @Test("Invalid result languages do not replace the input", arguments: ["same", "autoFrom", "autoTo"])
    func invalidResultLanguages(state: String) throws {
        try withFixture { controller, model, service in
            switch state {
            case "same": service.result.from = service.result.to
            case "autoFrom": service.result.from = .auto
            case "autoTo": service.result.to = .auto
            default: Issue.record("Unknown language state")
            }

            controller.perform(NSSelectorFromString("toggleTranslationLanguages"))

            #expect(model.inputText == "こんにちは")
            #expect(model.userSourceLanguage == .simplifiedChinese)
            #expect(model.userTargetLanguage == .auto)
            #expect(model.ocrImage != nil)
            #expect(model.actionType == .ocrQuery)
        }
    }

    @Test("Completed result direction survives language preference propagation")
    func changedPreferences() async throws {
        let config = MyConfiguration.shared
        let savedFrom = config.fromLanguage
        let savedTo = config.toLanguage
        defer {
            config.fromLanguage = savedFrom
            config.toLanguage = savedTo
        }

        // Retain the fixture across the asynchronous Defaults propagation below.
        var fixture: (NSViewController, QueryModel, ReverseTranslationService)?
        try withFixture { fixture = ($0, $1, $2) }
        let (controller, model, service) = try #require(fixture)
        config.fromLanguage = .english
        config.toLanguage = .french

        let deadline = ContinuousClock.now.advanced(by: .seconds(1))
        while model.userSourceLanguage != .english || model.userTargetLanguage != .french,
              ContinuousClock.now < deadline {
            try await Task.sleep(for: .milliseconds(1))
        }
        try #require(model.queryFromLanguage == .english)
        try #require(model.queryTargetLanguage == .french)
        #expect(service.result.queryModel === model)
        #expect(service.result.from == .japanese)
        #expect(service.result.to == .simplifiedChinese)

        controller.perform(NSSelectorFromString("toggleTranslationLanguages"))

        #expect(model.inputText == "你好")
        #expect(model.userSourceLanguage == .simplifiedChinese)
        #expect(model.userTargetLanguage == .japanese)
        #expect(config.fromLanguage == .simplifiedChinese)
        #expect(config.toLanguage == .japanese)
        #expect(model.ocrImage == nil)
        #expect(model.actionType == .inputQuery)
    }

    @Test("Auto to Auto requeries completed output without changing preferences", arguments: [false, true])
    func bothAutomatic(streaming: Bool) throws {
        try withFixture { controller, model, service in
            MyConfiguration.shared.fromLanguage = .auto
            MyConfiguration.shared.toLanguage = .auto
            model.userTargetLanguage = .auto
            service.streaming = streaming
            var queryCount = 0

            try withCapturedQuery(controller, capture: { text, action in
                queryCount += 1
                #expect(text == "你好")
                #expect(action == .inputQuery)
                #expect(model.ocrImage == nil)
                #expect(model.userSourceLanguage == .auto)
                #expect(model.userTargetLanguage == .auto)
            }) {
                controller.perform(NSSelectorFromString("toggleTranslationLanguages"))
            }

            #expect(queryCount == 1)
            #expect(model.userSourceLanguage == .auto)
            #expect(model.userTargetLanguage == .auto)
            #expect(MyConfiguration.shared.fromLanguage == .auto)
            #expect(MyConfiguration.shared.toLanguage == .auto)
        }
    }

    @Test(
        "Auto to Auto ignores unavailable output without changing input or preferences",
        arguments: ["missing", "empty", "whitespace", "loading", "streaming", "error", "stale"]
    )
    func bothAutomaticUnavailable(state: String) throws {
        try withFixture { controller, model, service in
            MyConfiguration.shared.fromLanguage = .auto
            MyConfiguration.shared.toLanguage = .auto
            model.userTargetLanguage = .auto
            makeResultUnavailable(state, controller: controller, service: service)
            var queryCount = 0

            try withCapturedQuery(controller, capture: { _, _ in queryCount += 1 }) {
                controller.perform(NSSelectorFromString("toggleTranslationLanguages"))
            }

            #expect(queryCount == 0)
            #expect(model.inputText == "こんにちは")
            #expect(model.userSourceLanguage == .auto)
            #expect(model.userTargetLanguage == .auto)
            #expect(model.ocrImage != nil)
            #expect(model.actionType == .ocrQuery)
            #expect(MyConfiguration.shared.fromLanguage == .auto)
            #expect(MyConfiguration.shared.toLanguage == .auto)
        }
    }

    @Test("Expanding an existing result preserves the rendered text views")
    func resultExpansionPreservesContent() throws {
        let cellType = try #require(NSClassFromString("EZResultView") as? NSView.Type)
        let cell = cellType.init(frame: NSRect(x: 0, y: 0, width: 504, height: 300))
        let service = AppleService()
        let result = QueryResult()
        service.result = result
        result.translatedResults = ["A long translation.\n译文内容应保持原样。"]
        result.isShowing = true
        cell.setValue(service, forKey: "service")
        cell.setValue(result, forKey: "result")
        let body = try #require(cell.value(forKey: "wordResultView") as? NSView)
        let views = body.subviews.map(ObjectIdentifier.init)
        let expandedHeight = result.viewHeight
        #expect(expandedHeight > 30)
        #expect(!views.isEmpty)

        result.isShowing = false
        cell.perform(NSSelectorFromString("updateExpandedState"))
        #expect(result.viewHeight == 30)
        #expect(body.subviews.map(ObjectIdentifier.init) == views)

        result.isShowing = true
        cell.perform(NSSelectorFromString("updateExpandedState"))
        #expect(result.viewHeight == expandedHeight)
        #expect(body.subviews.map(ObjectIdentifier.init) == views)

        result.translatedResults = ["Updated output."]
        cell.setValue(result, forKey: "result")
        let renderedTexts = body.subviews.compactMap { ($0 as? NSTextView)?.string }
        #expect(renderedTexts.contains("Updated output."))
    }

    @Test("Streaming updates reuse existing result subviews in place while growing height")
    func streamingUpdatesReuseExistingSubviewsInPlace() throws {
        let cellType = try #require(NSClassFromString("EZResultView") as? NSView.Type)
        let cell = cellType.init(frame: NSRect(x: 0, y: 0, width: 504, height: 300))
        let service = ReverseTranslationService()
        service.streaming = true
        let result = QueryResult()
        service.result = result
        result.translatedResults = ["第一段简短译文。"]
        result.isShowing = true
        result.isStreamFinished = false

        cell.setValue(service, forKey: "service")
        cell.setValue(result, forKey: "result")

        let body = try #require(cell.value(forKey: "wordResultView") as? NSView)
        let stopButton = try #require(cell.value(forKey: "stopButton") as? NSView)
        let initialSubviews = body.subviews.map(ObjectIdentifier.init)
        let initialHeight = result.viewHeight
        #expect(!initialSubviews.isEmpty)
        #expect(!stopButton.isHidden)

        let selector = NSSelectorFromString("updateStreamingResultIfPossible:")
        let method = try #require(class_getInstanceMethod(cellType, selector))
        typealias UpdateStreamingIMP = @convention(c) (AnyObject, Selector, AnyObject) -> ObjCBool
        let updateInPlace = unsafeBitCast(method_getImplementation(method), to: UpdateStreamingIMP.self)

        let longStreamingText = String(
            repeating: "这是一段连续增长的长文本流式译文，用于验证原地刷新复用视图且高度平滑增长。",
            count: 6
        )
        result.translatedResults = [longStreamingText]
        #expect(updateInPlace(cell, selector, result).boolValue)
        #expect(body.subviews.map(ObjectIdentifier.init) == initialSubviews)
        let wideStreamingHeight = result.viewHeight
        #expect(wideStreamingHeight > initialHeight)
        let updatedTexts = descendantTextViews(in: body).map(\.string)
        #expect(updatedTexts.contains(longStreamingText))

        // Shrinking column width when a vertical scroller appears must still update in place.
        cell.setFrameSize(NSSize(width: 489, height: 300))
        #expect(updateInPlace(cell, selector, result).boolValue)
        #expect(body.subviews.map(ObjectIdentifier.init) == initialSubviews)
        #expect(result.viewHeight >= wideStreamingHeight)

        result.isStreamFinished = true
        #expect(updateInPlace(cell, selector, result).boolValue)
        #expect(stopButton.isHidden)
        #expect(body.subviews.map(ObjectIdentifier.init) == initialSubviews)
        let toolbarHiddenAfterFinish = try #require(body.value(forKey: "isStreamingToolbarHidden") as? Bool)
        #expect(!toolbarHiddenAfterFinish)
        #expect(result.viewHeight > wideStreamingHeight)

        result.error = QueryError(type: .api)
        #expect(!updateInPlace(cell, selector, result).boolValue)
    }

    @Test("Expanded window anchors top in open space, then pins bottom and grows upward")
    func expandedWindowPinsBottomAndGrowsUpward() throws {
        let controllerClass: AnyClass = try #require(NSClassFromString("EZBaseQueryViewController"))
        let selector = NSSelectorFromString(
            "safeExpandedWindowFrameForCurrentFrame:targetHeight:maxWindowHeight:screenVisibleFrame:"
        )
        let method = try #require(class_getClassMethod(controllerClass, selector))
        typealias ExpandedFrameIMP = @convention(c) (AnyClass, Selector, CGRect, CGFloat, CGFloat, CGRect) -> CGRect
        let expandedFrame = unsafeBitCast(method_getImplementation(method), to: ExpandedFrameIMP.self)

        let screen = CGRect(x: 0, y: 40, width: 1440, height: 860)

        // Upper screen with ample space below: top edge stays anchored, bottom expands downward.
        let upperStart = CGRect(x: 200, y: 600, width: 520, height: 120)
        let upperExpanded = expandedFrame(controllerClass, selector, upperStart, 260, 600, screen)
        #expect(upperExpanded.maxY == upperStart.maxY)
        #expect(upperExpanded.minY == 460)
        #expect(upperExpanded.height == 260)

        // Near bottom of screen: window bottom pins to screen bottom and top grows upward.
        let nearBottomStart = CGRect(x: 200, y: 50, width: 520, height: 120)
        let bottomPinned = expandedFrame(controllerClass, selector, nearBottomStart, 350, 600, screen)
        #expect(bottomPinned.minY == screen.minY)
        #expect(bottomPinned.height == 350)
        #expect(bottomPinned.maxY == 390)

        // Multi-monitor negative visibleFrame origin still pins bottom and grows upward.
        let secondaryScreen = CGRect(x: 0, y: -1080, width: 1920, height: 1055)
        let secondaryStart = CGRect(x: 200, y: -1060, width: 520, height: 120)
        let secondaryExpanded = expandedFrame(controllerClass, selector, secondaryStart, 300, 600, secondaryScreen)
        #expect(secondaryExpanded.minY == -1080)
        #expect(secondaryExpanded.height == 300)
        #expect(secondaryExpanded.maxY == -780)

        // Oversized target clamps to screen height without pushing top past menu bar.
        let clamped = expandedFrame(controllerClass, selector, nearBottomStart, 1200, 1200, screen)
        #expect(clamped.minY == screen.minY)
        #expect(clamped.height == screen.height)
        #expect(clamped.maxY <= screen.maxY)
    }

    @Test("SmoothDamp caps rapid window unfold velocity and settles without overshoot")
    func smoothDampCapsVelocityWithoutOvershoot() throws {
        let controllerClass: AnyClass = try #require(NSClassFromString("EZBaseQueryViewController"))
        let selector = NSSelectorFromString(
            "smoothDampHeightFrom:to:velocity:smoothTime:maxSpeed:deltaTime:"
        )
        let method = try #require(class_getClassMethod(controllerClass, selector))
        typealias SmoothDampIMP = @convention(c) (
            AnyClass, Selector, CGFloat, CGFloat, UnsafeMutablePointer<CGFloat>?, CGFloat, CGFloat, CFTimeInterval
        ) -> CGFloat
        let smoothDamp = unsafeBitCast(method_getImplementation(method), to: SmoothDampIMP.self)

        var height: CGFloat = 120
        var velocity: CGFloat = 0
        let dt: CFTimeInterval = 1.0 / 120.0
        let maxSpeed: CGFloat = 360.0
        var maxStepSeen: CGFloat = 0

        for _ in 0 ..< 240 {
            let next = smoothDamp(controllerClass, selector, height, 620, &velocity, 0.22, maxSpeed, dt)
            maxStepSeen = max(maxStepSeen, next - height)
            #expect(next >= height)
            #expect(next <= 620)
            height = next
        }
        #expect(maxStepSeen <= maxSpeed * dt + 0.05)
        #expect(abs(height - 620) < 0.5)

        // Shrinking must also avoid undershooting target height.
        velocity = 0
        for _ in 0 ..< 240 {
            let next = smoothDamp(controllerClass, selector, height, 150, &velocity, 0.22, maxSpeed, dt)
            #expect(next <= height)
            #expect(next >= 150)
            height = next
        }
        #expect(abs(height - 150) < 0.5)
    }

    @Test("Local AI endpoints are detected and omit disabled link buttons when no web link exists")
    func localAIServiceHidesEmptyLinkButtonAndKeepsCloudLink() throws {
        #expect(StreamService.isLocalEndpoint("http://127.0.0.1:12888/v1/chat/completions"))
        #expect(StreamService.isLocalEndpoint("http://localhost:11434/v1/chat/completions"))
        #expect(StreamService.isLocalEndpoint("http://[::1]:8080/v1/chat/completions"))
        #expect(StreamService.isLocalEndpoint("http://mac-studio.local:8000/v1/chat/completions"))
        #expect(StreamService.isLocalEndpoint("http://0.0.0.0:8000/v1/chat/completions"))
        #expect(!StreamService.isLocalEndpoint("https://api.openai.com/v1/chat/completions"))
        #expect(!StreamService.isLocalEndpoint("https://api.deepseek.com/v1/chat/completions"))
        #expect(!StreamService.isLocalEndpoint(""))
        #expect(!StreamService.isLocalEndpoint("not a url"))

        let cellType = try #require(NSClassFromString("EZResultView") as? NSView.Type)
        let linkButtonType: AnyClass = try #require(NSClassFromString("EZOpenLinkButton"))

        let localCell = cellType.init(frame: NSRect(x: 0, y: 0, width: 504, height: 300))
        let localService = ReverseTranslationService()
        localService.streaming = true
        localService.localAI = true
        let localResult = QueryResult()
        localService.result = localResult
        localResult.translatedResults = ["本地 AI 译文。"]
        localResult.isShowing = true
        localResult.isStreamFinished = true
        localCell.setValue(localService, forKey: "service")
        localCell.setValue(localResult, forKey: "result")

        let localBody = try #require(localCell.value(forKey: "wordResultView") as? NSView)
        let localHasLinkButton = localBody.subviews.contains { $0.isKind(of: linkButtonType) }
        #expect(!localHasLinkButton)

        let cloudCell = cellType.init(frame: NSRect(x: 0, y: 0, width: 504, height: 300))
        let cloudService = ReverseTranslationService()
        cloudService.streaming = true
        cloudService.localAI = false
        let cloudResult = QueryResult()
        cloudService.result = cloudResult
        cloudResult.translatedResults = ["云端 AI 译文。"]
        cloudResult.isShowing = true
        cloudResult.isStreamFinished = true
        cloudCell.setValue(cloudService, forKey: "service")
        cloudCell.setValue(cloudResult, forKey: "result")

        let cloudBody = try #require(cloudCell.value(forKey: "wordResultView") as? NSView)
        let cloudHasLinkButton = cloudBody.subviews.contains { $0.isKind(of: linkButtonType) }
        #expect(cloudHasLinkButton)

        // Local AI service with an explicit web link must keep its link button.
        let localWithLinkCell = cellType.init(frame: NSRect(x: 0, y: 0, width: 504, height: 300))
        let localWithLinkService = ReverseTranslationService()
        localWithLinkService.streaming = true
        localWithLinkService.localAI = true
        localWithLinkService.customLink = "https://example.com/local"
        let localWithLinkResult = QueryResult()
        localWithLinkService.result = localWithLinkResult
        localWithLinkResult.translatedResults = ["带链接的本地 AI 译文。"]
        localWithLinkResult.isShowing = true
        localWithLinkResult.isStreamFinished = true
        localWithLinkCell.setValue(localWithLinkService, forKey: "service")
        localWithLinkCell.setValue(localWithLinkResult, forKey: "result")

        let localWithLinkBody = try #require(localWithLinkCell.value(forKey: "wordResultView") as? NSView)
        let localWithLinkHasButton = localWithLinkBody.subviews.contains { $0.isKind(of: linkButtonType) }
        #expect(localWithLinkHasButton)
    }

    @Test("Streaming card height steps smoothly in lockstep and preserves big-word layout without clipping")
    func streamingCardHeightSmoothSteppingAndBigWordLayout() throws {
        let cellType = try #require(NSClassFromString("EZResultView") as? NSView.Type)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.orderFront(nil)
        defer { window.orderOut(nil) }

        // 1. Streaming big-word dictionary query must reserve bigWordLabel height so text is never clipped.
        let bigWordCell = cellType.init(frame: NSRect(x: 0, y: 0, width: 504, height: 300))
        window.contentView?.addSubview(bigWordCell)
        let bigWordService = ReverseTranslationService()
        bigWordService.streaming = true
        let bigWordResult = QueryResult()
        bigWordService.result = bigWordResult
        bigWordResult.queryText = "hello"
        bigWordResult.queryModel.userSourceLanguage = .english
        bigWordResult.showBigWord = true
        bigWordResult.translatedResults = ["你好；喂\n用于问候或打招呼。"]
        bigWordResult.isShowing = true
        bigWordResult.isStreamFinished = true
        bigWordCell.setValue(bigWordService, forKey: "service")
        bigWordCell.setValue(bigWordResult, forKey: "result")
        bigWordCell.setFrameSize(NSSize(width: 504, height: bigWordResult.viewHeight))
        bigWordCell.layoutSubtreeIfNeeded()

        let bigWordBody = try #require(bigWordCell.value(forKey: "wordResultView") as? NSView)
        let bigWordLabel = try #require(bigWordBody.subviews.first { $0 is NSTextView })
        let clipView = try #require(bigWordBody.value(forKey: "streamingTextClipView") as? NSView)
        let resultLabel = try #require(bigWordBody.value(forKey: "streamingResultLabel") as? NSView)
        #expect(bigWordLabel.frame.height > 20)
        #expect(clipView.frame.height >= resultLabel.frame.height - 0.5)
        bigWordCell.removeFromSuperview()

        // 2. Visible streaming card defers height growth and steps smoothly via SmoothDamp without jumping.
        let cell = cellType.init(frame: NSRect(x: 0, y: 0, width: 504, height: 300))
        window.contentView?.addSubview(cell)
        let service = ReverseTranslationService()
        service.streaming = true
        let result = QueryResult()
        service.result = result
        result.translatedResults = ["短句。"]
        result.isShowing = true
        result.isStreamFinished = false
        cell.setValue(service, forKey: "service")
        cell.setValue(result, forKey: "result")

        let initialHeight = result.viewHeight
        let updateSelector = NSSelectorFromString("updateStreamingResultIfPossible:")
        let updateMethod = try #require(class_getInstanceMethod(cellType, updateSelector))
        typealias UpdateStreamingIMP = @convention(c) (AnyObject, Selector, AnyObject) -> ObjCBool
        let updateInPlace = unsafeBitCast(method_getImplementation(updateMethod), to: UpdateStreamingIMP.self)

        let stepSelector = NSSelectorFromString("stepStreamingHeightWithDeltaTime:smoothTime:maxSpeed:")
        let stepMethod = try #require(class_getInstanceMethod(cellType, stepSelector))
        typealias StepHeightIMP = @convention(c) (AnyObject, Selector, CFTimeInterval, CGFloat, CGFloat) -> ObjCBool
        let stepHeight = unsafeBitCast(method_getImplementation(stepMethod), to: StepHeightIMP.self)

        let snapSelector = NSSelectorFromString("snapStreamingHeightToTarget")
        let snapMethod = try #require(class_getInstanceMethod(cellType, snapSelector))
        typealias SnapHeightIMP = @convention(c) (AnyObject, Selector) -> ObjCBool
        let snapHeight = unsafeBitCast(method_getImplementation(snapMethod), to: SnapHeightIMP.self)

        let body = try #require(cell.value(forKey: "wordResultView") as? NSView)
        let audioButton = try #require(body.value(forKey: "audioButton") as? NSButton)
        let replaceButton = try #require(body.value(forKey: "replaceTextButton") as? NSButton)
        let initiallyHidden = try #require(body.value(forKey: "isStreamingToolbarHidden") as? Bool)
        #expect(initiallyHidden)
        #expect(audioButton.isHidden)
        #expect(replaceButton.isHidden)

        // Non-prefix rewrite triggers synchronous snap in pacer while deferring card height smoothly.
        let longRewrittenText = String(
            repeating: "这是一段重写后明显变长的流式译文，用来验证卡片高度与底部工具栏平滑步进展开。",
            count: 6
        )
        result.translatedResults = [longRewrittenText]
        result.isStreamFinished = true
        let didReuse = updateInPlace(cell, updateSelector, result).boolValue
        #expect(didReuse)

        if window.isVisible, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            let textTargetHeight = try #require(body.value(forKey: "targetViewHeight") as? CGFloat)
            let pending = try #require(cell.value(forKey: "hasPendingStreamingHeightTransition") as? Bool)
            let stillHiddenWhileUnfolding = try #require(body.value(forKey: "isStreamingToolbarHidden") as? Bool)
            #expect(textTargetHeight + 30 > initialHeight)
            #expect(pending)
            #expect(stillHiddenWhileUnfolding)
            #expect(audioButton.isHidden)
            #expect(result.viewHeight == initialHeight)

            let didStep = stepHeight(cell, stepSelector, 1.0 / 60.0, 0.22, 360.0).boolValue
            #expect(didStep)
            #expect(result.viewHeight > initialHeight)
            #expect(result.viewHeight < textTargetHeight + 30)

            // Stepping into the final lead window reveals the +24pt toolbar without an asymptotic stall.
            var revealedViaStep = false
            for _ in 0 ..< 240 where !revealedViaStep {
                _ = stepHeight(cell, stepSelector, 1.0 / 60.0, 0.22, 360.0)
                let hiddenNow = try #require(body.value(forKey: "isStreamingToolbarHidden") as? Bool)
                if !hiddenNow {
                    revealedViaStep = true
                }
            }
            #expect(revealedViaStep)
            let pendingForToolbar = try #require(cell.value(forKey: "hasPendingStreamingHeightTransition") as? Bool)
            let revealingToolbar = try #require(body.value(forKey: "isRevealingStreamingToolbar") as? Bool)
            let finalTargetHeight = try #require(body.value(forKey: "targetViewHeight") as? CGFloat)
            #expect(pendingForToolbar)
            #expect(revealingToolbar)
            #expect(result.viewHeight >= textTargetHeight + 30 - 8.5)
            #expect(result.viewHeight < textTargetHeight + 30 - 0.5)
            #expect(finalTargetHeight > textTargetHeight + 20)
            #expect(!audioButton.isHidden)
            #expect(replaceButton.isHidden)

            // Once stepped into the +24pt toolbar region, clipView keeps the full text unclipped.
            for _ in 0 ..< 10 where result.viewHeight < textTargetHeight + 30 {
                _ = stepHeight(cell, stepSelector, 1.0 / 60.0, 0.22, 360.0)
            }
            #expect(result.viewHeight >= textTargetHeight + 30)
            cell.setFrameSize(NSSize(width: 504, height: result.viewHeight))
            cell.layoutSubtreeIfNeeded()
            let revealClipView = try #require(body.value(forKey: "streamingTextClipView") as? NSView)
            let revealResultLabel = try #require(body.value(forKey: "streamingResultLabel") as? NSView)
            #expect(revealClipView.frame.height >= revealResultLabel.frame.height - 0.5)

            // Stepping to completion settles quickly under the 0.08s reveal smoothTime and clears the flag.
            for _ in 0 ..< 45 {
                if !stepHeight(cell, stepSelector, 1.0 / 60.0, 0.22, 360.0).boolValue {
                    break
                }
            }
            let pendingAfterSettle = try #require(cell.value(forKey: "hasPendingStreamingHeightTransition") as? Bool)
            let revealingAfterSettle = try #require(body.value(forKey: "isRevealingStreamingToolbar") as? Bool)
            #expect(!pendingAfterSettle)
            #expect(!revealingAfterSettle)
            #expect(abs(result.viewHeight - (finalTargetHeight + 30)) < 0.5)
            #expect(!snapHeight(cell, snapSelector).boolValue)
        }
        cell.removeFromSuperview()

        // 3. Clicking Stop mid-stream immediately reveals toolbar (including replaceTextButton when enabled).
        let stopCell = cellType.init(frame: NSRect(x: 0, y: 0, width: 504, height: 300))
        window.contentView?.addSubview(stopCell)
        let stopService = ReverseTranslationService()
        stopService.streaming = true
        let stopResult = QueryResult()
        stopService.result = stopResult
        stopResult.showReplaceButton = true
        stopResult.translatedResults = ["流式输出中途被停止。"]
        stopResult.isShowing = true
        stopResult.isStreamFinished = false
        stopCell.setValue(stopService, forKey: "service")
        stopCell.setValue(stopResult, forKey: "result")

        let stopBody = try #require(stopCell.value(forKey: "wordResultView") as? NSView)
        let stopAudio = try #require(stopBody.value(forKey: "audioButton") as? NSButton)
        let stopReplace = try #require(stopBody.value(forKey: "replaceTextButton") as? NSButton)
        let stopHiddenBefore = try #require(stopBody.value(forKey: "isStreamingToolbarHidden") as? Bool)
        #expect(stopHiddenBefore)
        #expect(stopAudio.isHidden)
        #expect(stopReplace.isHidden)

        stopResult.isStreamFinished = true
        stopBody.perform(NSSelectorFromString("finishStreamingPresentation"))
        let stopHiddenAfter = try #require(stopBody.value(forKey: "isStreamingToolbarHidden") as? Bool)
        #expect(!stopHiddenAfter)
        #expect(!stopAudio.isHidden)
        #expect(!stopReplace.isHidden)
        stopCell.removeFromSuperview()
    }

    @Test("Custom OpenAI hides model name by default, updates live when toggled, and cards use 6pt corner radius")
    func customOpenAIModelNameDefaultsHiddenAndHonorsToggle() throws {
        let customService = CustomOpenAIService()
        customService.uuid = "test-\(UUID().uuidString)"
        defer {
            Defaults.reset(
                customService.showModelNameKey,
                customService.supportedModelsKey,
                customService.modelKey
            )
        }

        #expect(!customService.defaultShowModelName)
        #expect(!customService.showModelName)
        #expect(OpenAIService().defaultShowModelName)

        customService.supportedModels = "qwen3-8b"
        customService.model = "qwen3-8b"
        let result = QueryResult()
        customService.result = result
        result.translatedResults = ["测试结果。"]
        result.isShowing = true
        result.isStreamFinished = true

        let cellType = try #require(NSClassFromString("EZResultView") as? NSView.Type)
        let cell = cellType.init(frame: NSRect(x: 0, y: 0, width: 504, height: 300))
        cell.setValue(customService, forKey: "service")
        cell.setValue(result, forKey: "result")

        let body = try #require(cell.value(forKey: "wordResultView") as? NSView)
        let modelButton = try #require(cell.value(forKey: "serviceModelButton") as? NSButton)
        #expect(cell.layer?.cornerRadius == 6)
        #expect(body.layer?.cornerRadius == 6)
        #expect(modelButton.isHidden)
        #expect(modelButton.title.isEmpty)

        customService.showModelName = true
        NotificationCenter.default.post(
            name: .serviceModelNameDisplayDidChange,
            object: customService.serviceTypeWithUniqueIdentifier()
        )
        #expect(!modelButton.isHidden)
        #expect(!modelButton.title.isEmpty)

        customService.showModelName = false
        NotificationCenter.default.post(
            name: .serviceModelNameDisplayDidChange,
            object: customService.serviceTypeWithUniqueIdentifier()
        )
        #expect(modelButton.isHidden)
        #expect(modelButton.title.isEmpty)
    }

    @Test("Floating query windows use borderless 10pt panels while main window stays titled")
    func floatingQueryWindowsUseBorderlessCompactCornerRadius() throws {
        let miniWindow = EZBaseQueryWindow(windowType: .mini)
        defer { miniWindow.close() }

        let miniContentView = try #require(miniWindow.contentView)
        let miniScrollView = try #require(miniWindow.queryViewController.value(forKey: "scrollView") as? NSScrollView)
        #expect(!miniScrollView.hasVerticalScroller)
        #expect(!miniWindow.styleMask.contains(.titled))
        #expect(miniWindow.styleMask.contains(.resizable))
        #expect(!miniWindow.isOpaque)
        #expect(miniWindow.hasShadow)
        #expect(miniContentView.layer?.cornerRadius == 10)
        #expect(miniContentView.layer?.masksToBounds == true)
        if #available(macOS 14.0, *) {
            #expect(miniContentView.clipsToBounds)
        }
        #expect(miniWindow.titleBar.superview === miniContentView)

        let closeMenuItem = NSMenuItem(title: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        #expect(miniWindow.validateUserInterfaceItem(closeMenuItem))

        let mainWindow = EZBaseQueryWindow(windowType: .main)
        defer { mainWindow.close() }

        #expect(mainWindow.styleMask.contains(.titled))
        #expect(mainWindow.isOpaque)
        #expect(mainWindow.contentView?.layer?.cornerRadius == 6)
    }

    // MARK: Private

    private func descendantTextViews(in view: NSView) -> [NSTextView] {
        var result: [NSTextView] = []
        for subview in view.subviews {
            if let textView = subview as? NSTextView {
                result.append(textView)
            } else {
                result.append(contentsOf: descendantTextViews(in: subview))
            }
        }
        return result
    }

    private func makeResultUnavailable(
        _ state: String, controller: NSViewController, service: ReverseTranslationService
    ) {
        switch state {
        case "missing": controller.setValue(nil, forKey: "firstService")
        case "empty": service.result.translatedResults = []
        case "whitespace": service.result.translatedResults = [" \n\t "]
        case "loading": service.result.isLoading = true
        case "streaming":
            service.streaming = true
            service.result.isStreamFinished = false
        case "error": service.result.error = QueryError(type: .api)
        case "stale": service.result.queryText = "a different query"
        default: Issue.record("Unknown result state")
        }
    }

    /// Replaces only this fixture's query entry point, preventing detection and
    /// network work while leaving the production toggle and other instances intact.
    private func withCapturedQuery(
        _ controller: NSViewController,
        capture: @escaping (String?, ActionType) -> (),
        body: () -> ()
    ) throws {
        let originalClass: AnyClass = try #require(object_getClass(controller))
        let selector = NSSelectorFromString("startQueryText:actionType:")
        let method = try #require(class_getInstanceMethod(originalClass, selector))
        let subclass: AnyClass = try #require(objc_allocateClassPair(
            originalClass, "ReverseTranslationQueryCapture_\(UUID().uuidString)", 0
        ))
        let block: @convention(block) (NSObject, NSString?, NSString) -> () = { _, text, action in
            capture(text as String?, ActionType(rawValue: action as String))
        }
        let implementation = imp_implementationWithBlock(block)
        defer {
            object_setClass(controller, originalClass)
            objc_disposeClassPair(subclass)
            imp_removeBlock(implementation)
        }
        try #require(class_addMethod(subclass, selector, implementation, method_getTypeEncoding(method)))
        objc_registerClassPair(subclass)
        object_setClass(controller, subclass)
        body()
    }

    /// KVC supplies existing private collaborators without adding production hooks.
    /// The inherited nib initializer avoids unrelated window and service setup.
    private func withFixture(
        _ body: (NSViewController, QueryModel, ReverseTranslationService) throws -> ()
    ) throws {
        let config = MyConfiguration.shared
        let savedFrom = config.fromLanguage
        let savedTo = config.toLanguage
        defer {
            config.fromLanguage = savedFrom
            config.toLanguage = savedTo
        }

        let controllerType = try #require(NSClassFromString("EZBaseQueryViewController") as? NSViewController.Type)
        let cellType = try #require(NSClassFromString("EZSelectLanguageCell") as? NSView.Type)
        let controller = controllerType.init(nibName: nil, bundle: nil)
        let cell = cellType.init(frame: .zero)
        let model = QueryModel()
        model.userSourceLanguage = .auto
        model.userTargetLanguage = .simplifiedChinese
        controller.setValue(model, forKey: "queryModel")
        controller.setValue("こんにちは", forKey: "inputText")
        model.detectedLanguage = .japanese
        model.actionType = .ocrQuery
        model.ocrImage = NSImage(size: NSSize(width: 1, height: 1))
        cell.setValue(model, forKey: "queryModel")
        let query: @convention(block) (NSString, NSString) -> () = { from, to in
            model.userSourceLanguage = Language(rawValue: from as String)
            model.userTargetLanguage = Language(rawValue: to as String)
        }
        cell.setValue(query, forKey: "enterActionBlock")
        controller.setValue(cell, forKey: "selectLanguageCell")

        let service = ReverseTranslationService()
        service.queryModel = model
        service.result = QueryResult()
        service.result.queryText = model.queryText
        service.result.from = model.queryFromLanguage
        service.result.to = model.queryTargetLanguage
        service.result.translatedResults = ["你好"]
        controller.setValue(service, forKey: "firstService")
        try body(controller, model, service)
    }
}

// MARK: - ReverseTranslationService

/// Supplies completed or streaming results without invoking a provider.
private final class ReverseTranslationService: QueryService {
    var streaming = false
    var localAI = false
    var customLink: String?

    override var isLocalAIService: Bool { localAI }

    override func serviceType() -> ServiceType { .apple }

    override func name() -> String { "Reverse Translation" }

    override func link() -> String? { customLink }

    override func isStream() -> Bool { streaming }
}
