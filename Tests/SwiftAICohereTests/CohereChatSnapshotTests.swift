import Foundation
import SwiftAIProvider
import SwiftAITransport
import Testing
@testable import SwiftAICohere

// @ai-sdk/cohere 4.0.97, cohere-chat-language-model.test.ts.snap.
// The snapshot fixture omits JS undefined keys. The native client generates
// sequential citation IDs and emits a separate HTTP head before message-start.
private func snapshot(_ mode: String, _ fixture: String) throws -> JSONValue {
    let entries = try #require(decodeJSONBody(cohereFixture("snapshot-expectations")).objectValue)
    let title = fixture.replacingOccurrences(of: "-", with: " ")
    return try #require(entries.first { $0.key.hasPrefix("\(mode) > \(title) > ") }?.value)
}

private func snapshotRequest(_ name: String) -> LanguageModelRequest {
    if name == "citations" {
        return LanguageModelRequest(messages: [
            AIMessage(role: .user, content: [
                .text("What are AI benefits?"),
                .file(mimeType: "text/plain", data: Data("AI provides automation and efficiency.".utf8), filename: "ai-benefits.txt")
            ])
        ])
    }
    var tools: [String: JSONValue] = [:]
    if name.hasSuffix("tool-call") {
        let empty = name == "empty-tool-call"
        tools["test-tool"] = [
            "type": "object", "properties": empty ? [:] : ["value": ["type": "string"]],
            "required": empty ? [] : ["value"], "additionalProperties": false,
            "$schema": "http://json-schema.org/draft-07/schema#"
        ]
    }
    return LanguageModelRequest(messages: [.system("you are a friendly bot!"), .user("Hello")], tools: tools)
}

private func checkSnapshotUsage(_ actual: TokenUsage?, _ expected: JSONValue?) throws {
    let usage = try #require(actual)
    let raw = try #require(expected)
    #expect(usage.rawValue == raw["raw"])
    #expect(usage.inputTokens == raw["inputTokens"]?["total"]?.intValue)
    #expect(usage.inputTokensCacheRead == raw["inputTokens"]?["cacheRead"]?.intValue)
    #expect(usage.inputTokensCacheWrite == raw["inputTokens"]?["cacheWrite"]?.intValue)
    #expect(usage.inputTokensNoCache == raw["inputTokens"]?["noCache"]?.intValue)
    #expect(usage.outputTokens == raw["outputTokens"]?["total"]?.intValue)
    #expect(usage.outputTextTokens == raw["outputTokens"]?["text"]?.intValue)
    #expect(usage.outputReasoningTokens == raw["outputTokens"]?["reasoning"]?.intValue)
}

private func snapshotTool(_ call: AIToolCall) -> JSONValue {
    ["type": "tool-call", "input": .string(call.arguments), "toolCallId": .string(call.id), "toolName": .string(call.name)]
}

@Test(arguments: ["text", "citations", "reasoning", "tool-call"])
func cohereChatGenerateReleaseSnapshots(_ name: String) async throws {
    let expected = try snapshot("doGenerate", name)
    let bytes = try cohereFixture(name)
    let body = try decodeJSONBody(bytes)
    let compact = try JSONSerialization.data(withJSONObject: JSONSerialization.jsonObject(with: bytes), options: [.withoutEscapingSlashes])
    let headers = ["content-type": "application/json", "content-length": String(compact.count)]
    let http = RecordingTransport(response: AIHTTPResponse(statusCode: 200, headers: headers, body: compact))
    let provider = try AIProviders.cohere(configuration: .init(apiKey: "test-api-key", transport: http))
    let model = try provider.languageModel("command-r-plus-08-2024")
    let result = try await model.generate(snapshotRequest(name))
    let sent = try #require(await http.requests().first?.body)
    #expect(try decodeJSONBody(sent) == expected["request"]?["body"])
    #expect(body == expected["response"]?["body"])
    #expect(result.responseMetadata.body == body)
    #expect(result.responseMetadata.id == expected["response"]?["id"]?.stringValue)
    #expect(result.responseMetadata.headers == headers)
    #expect(JSONValue.object(headers.mapValues(JSONValue.string)) == expected["response"]?["headers"])
    #expect(result.finishReason == expected["finishReason"]?["unified"]?.stringValue)
    #expect(body["finish_reason"] == expected["finishReason"]?["raw"])
    #expect(result.providerMetadata == expected["providerMetadata"]?.objectValue)
    #expect(result.warnings.isEmpty)
    try checkSnapshotUsage(result.usage, expected["usage"])

    var parts: [JSONValue] = []
    if !result.reasoning.isEmpty { parts.append(["type": "reasoning", "text": .string(result.reasoning)]) }
    if !result.text.isEmpty { parts.append(["type": "text", "text": .string(result.text)]) }
    parts += result.toolCalls.map(snapshotTool)
    for (index, source) in result.sources.enumerated() {
        #expect(source.id == "cohere-citation-\(index)")
        parts.append(.object([
            "type": "source", "id": "test-citation-id", "sourceType": .string(source.sourceType),
            "title": source.title.map(JSONValue.string), "mediaType": source.mediaType.map(JSONValue.string),
            "providerMetadata": .object(source.providerMetadata)
        ]))
    }
    #expect(parts == expected["content"]?.arrayValue)
}

@Test(arguments: ["text", "reasoning", "tool-call", "empty-tool-call"])
func cohereChatStreamReleaseSnapshots(_ name: String) async throws {
    let expected = try #require(snapshot("doStream", name).arrayValue)
    let bytes = try cohereFixture(name + ".chunks", ext: "txt")
    let lines = String(decoding: bytes, as: UTF8.self).split(separator: "\n")
    let events = try lines.map { try decodeJSONBody(Data($0.utf8)) }
    let sse = zip(lines, events).map { "event: \($1["type"]?.stringValue ?? "")\ndata: \($0)\n\n" }.joined()
    let http = RecordingTransport(response: sseResponse(sse))
    let provider = try AIProviders.cohere(configuration: .init(apiKey: "test-api-key", transport: http))
    let model = try provider.languageModel("command-r-plus-08-2024")
    var parts: [JSONValue] = []
    var headCount = 0
    for try await part in model.stream(snapshotRequest(name)) {
        switch part {
        case .streamStart(let warnings):
            #expect(warnings.isEmpty)
            parts.append(["type": "stream-start", "warnings": []])
        case .responseMetadata(let metadata):
            guard let id = metadata.id else {
                headCount += 1
                #expect(metadata.modelID == "command-r-plus-08-2024")
                continue
            }
            parts.append(["type": "response-metadata", "id": .string(id)])
        case .textStart(let id, _): parts.append(["type": "text-start", "id": .string(id)])
        case .textDeltaPart(let id, let delta, _): parts.append(["type": "text-delta", "id": .string(id), "delta": .string(delta)])
        case .textEnd(let id, _): parts.append(["type": "text-end", "id": .string(id)])
        case .reasoningStart(let id, _): parts.append(["type": "reasoning-start", "id": .string(id)])
        case .reasoningDeltaPart(let id, let delta, _): parts.append(["type": "reasoning-delta", "id": .string(id), "delta": .string(delta)])
        case .reasoningEnd(let id, _): parts.append(["type": "reasoning-end", "id": .string(id)])
        case .toolInputStart(let id, let name, _, _, _, _):
            parts.append(["type": "tool-input-start", "id": .string(id), "toolName": .string(name)])
        case .toolInputDelta(let id, let delta, _):
            parts.append(["type": "tool-input-delta", "id": .string(id), "delta": .string(delta)])
        case .toolInputEnd(let id, _): parts.append(["type": "tool-input-end", "id": .string(id)])
        case .toolCallDelta: break // Swift legacy mirror of tool-input deltas.
        case .toolCall(let call): parts.append(snapshotTool(call))
        case .finishMetadata(let reason, let usage, let metadata):
            let finish = try #require(expected.last)
            try checkSnapshotUsage(usage, finish["usage"])
            #expect(reason == finish["finishReason"]?["unified"]?.stringValue)
            #expect(events.last?["delta"]?["finish_reason"] == finish["finishReason"]?["raw"])
            #expect(metadata == finish["providerMetadata"]?.objectValue)
            #expect(finish["type"] == "finish")
            #expect(parts.count == expected.count - 1)
            parts.append(["type": "finish"])
        default: Issue.record("Unexpected stream part \(part)")
        }
    }
    #expect(headCount == 1)
    #expect(parts == Array(expected.dropLast()) + [["type": "finish"]])
}
