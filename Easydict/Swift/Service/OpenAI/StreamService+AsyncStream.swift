//
//  StreamService+AsyncStream.swift
//  Easydict
//
//  Created by tisfeng on 2025/1/18.
//  Copyright © 2025 izual. All rights reserved.
//

import Foundation
import OpenAI
import os

// MARK: - Stream Translate

extension StreamService {
    // MARK: Internal

    /// Resolves the query mode from the requested mode, text, and source language.
    func queryType(text: String, from: Language, to: Language) -> EZQueryTextType {
        if !queryType.isEmpty {
            return queryType
        }

        let supportedTypes = supportedQueryType()
        if supportedTypes.contains(.dictionary), (text as NSString).shouldQueryDictionary(
            withLanguage: from,
            maxWordCount: 2
        ) {
            return .dictionary
        }
        if supportedTypes.contains(.sentence), from == .english,
           (text as NSString).shouldQuerySentence(withLanguage: from) {
            return .sentence
        }
        return .translation
    }

    func chatStreamTranslate(
        _ text: String,
        from: Language,
        to: Language
    )
        -> AsyncThrowingStream<ChatStreamResult, Error> {
        let contentStream = contentStreamTranslate(text, from: from, to: to)
        return contentStreamToChatStream(contentStream)
    }

    /// Accumulates streaming deltas, throttles intermediate UI snapshots, and emits a terminal result.
    func throttledTranslateStream(
        text: String,
        from: Language,
        to: Language,
        targetResult: QueryResult,
        targetGeneration: UInt,
        interval: TimeInterval
    )
        -> AsyncThrowingStream<QueryResult, Error> {
        let latestRawText = OSAllocatedUnfairLock(initialState: "")
        let resolvedQueryType = queryType(text: text, from: from, to: to)
        let rawTextStream = accumulatedContentStream(
            text: text,
            from: from,
            to: to,
            targetResult: targetResult,
            targetGeneration: targetGeneration,
            latestRawText: latestRawText
        )

        return AsyncThrowingStream { [weak self] continuation in
            let task = Task {
                guard let self else {
                    continuation.finish()
                    return
                }

                var didYieldError = false

                do {
                    try await self.throttleUpdateResultText(
                        rawTextStream,
                        queryType: resolvedQueryType,
                        error: nil,
                        targetResult: targetResult,
                        targetGeneration: targetGeneration,
                        interval: interval
                    ) { result in
                        if result.error != nil {
                            didYieldError = true
                        }
                        continuation.yield(result)
                    }

                    let finalText = self.getFinalResultText(latestRawText.withLock { $0 })
                    var terminalError: Error?
                    // Pass markStreamFinished: true after all throttled snapshots complete so
                    // isStreamFinished and the final cleaned text update atomically in one step.
                    self.updateResultText(
                        finalText,
                        queryType: resolvedQueryType,
                        error: nil,
                        markStreamFinished: true,
                        targetResult: targetResult,
                        targetGeneration: targetGeneration
                    ) { result in
                        if let resultError = result.error {
                            didYieldError = true
                            terminalError = resultError
                        }
                        continuation.yield(result)
                    }
                    if let terminalError {
                        continuation.finish(throwing: terminalError)
                    } else {
                        continuation.finish()
                    }
                } catch is CancellationError {
                    let rawSnapshot = latestRawText.withLock { $0 }
                    if !rawSnapshot.isEmpty {
                        self.updateResultText(
                            rawSnapshot,
                            queryType: resolvedQueryType,
                            error: nil,
                            targetResult: targetResult,
                            targetGeneration: targetGeneration
                        ) { _ in }
                    }
                    self.updateResultLock.withLock {
                        guard self.resultGeneration == targetGeneration else { return }
                        targetResult.isStreamFinished = true
                        targetResult.isLoading = false
                        targetResult.error = nil
                        continuation.yield(targetResult)
                    }
                    continuation.finish()
                } catch {
                    let rawSnapshot = latestRawText.withLock { $0 }
                    self.updateResultText(
                        rawSnapshot,
                        queryType: resolvedQueryType,
                        error: error,
                        targetResult: targetResult,
                        targetGeneration: targetGeneration
                    ) { result in
                        if result.error != nil {
                            didYieldError = true
                        }
                        continuation.yield(result)
                    }
                    self.updateResultLock.withLock {
                        guard self.resultGeneration == targetGeneration else {
                            continuation.finish()
                            return
                        }
                        if !didYieldError {
                            if targetResult.error == nil {
                                targetResult.error = QueryError.queryError(from: error)
                            }
                            continuation.yield(targetResult)
                        }
                        continuation.finish(throwing: error)
                    }
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Convert AsyncThrowingStream<String, Error> to AsyncThrowingStream<ChatStreamResult, Error>
    func contentStreamToChatStream(
        _ contentStream: AsyncThrowingStream<String, Error>
    )
        -> AsyncThrowingStream<ChatStreamResult, Error> {
        AsyncThrowingStream<ChatStreamResult, Error> { continuation in
            let task = Task {
                do {
                    for try await content in contentStream {
                        let chatStreamResult = try ChatStreamResult.create(
                            content: content,
                            model: model
                        )
                        continuation.yield(chatStreamResult)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    // MARK: Private

    /// Accumulates raw content chunks without running regex filtering or mutating `QueryResult` per token.
    private func accumulatedContentStream(
        text: String,
        from: Language,
        to: Language,
        targetResult: QueryResult,
        targetGeneration: UInt,
        latestRawText: OSAllocatedUnfairLock<String>
    )
        -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                var accumulated = ""
                do {
                    let contentStream = try updateResultLock.withLock {
                        try Task.checkCancellation()
                        guard targetGeneration == resultGeneration else { throw CancellationError() }
                        targetResult.isStreamFinished = false
                        // Runner creation can replace an existing request. Keep it
                        // atomic with reset/stop rather than checking then unlocking.
                        return contentStreamTranslate(text, from: from, to: to)
                    }
                    for try await content in contentStream {
                        try Task.checkCancellation()
                        guard !content.isEmpty else { continue }
                        accumulated += content
                        latestRawText.withLock { $0 = accumulated }
                        continuation.yield(accumulated)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

extension ChatStreamResult {
    static func create(content: String, model: String) throws -> ChatStreamResult {
        let payload = OpenAIChatStreamChunkPayload(content: content, model: model)
        let data = try JSONEncoder().encode(payload)
        return try JSONDecoder().decode(ChatStreamResult.self, from: data)
    }

    var content: String? {
        choices.first?.delta.content
    }
}

// MARK: - OpenAIChatStreamChunkPayload

/// Encodes a text-only chunk that can be decoded by the upstream SDK result type.
private struct OpenAIChatStreamChunkPayload: Encodable {
    // MARK: Lifecycle

    init(content: String, model: String) {
        self.id = "chatcmpl-\(UUID().uuidString)"
        self.created = TimeInterval(Int(Date().timeIntervalSince1970))
        self.model = model
        self.choices = [.init(content: content)]
    }

    // MARK: Internal

    struct Choice: Encodable {
        // MARK: Lifecycle

        init(content: String) {
            self.delta = .init(content: content)
        }

        // MARK: Internal

        let index = 0
        let delta: Delta
    }

    struct Delta: Encodable {
        let content: String
    }

    let id: String
    let object = "chat.completion.chunk"
    let created: TimeInterval
    let model: String
    let choices: [Choice]
}
