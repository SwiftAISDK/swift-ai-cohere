import Foundation
import SwiftAIProvider
import SwiftAITransport
import SwiftAIProviderUtilities


public final class CohereLanguageModel: LanguageModel, @unchecked Sendable {
    public let providerID = "cohere.chat"
    public let modelID: String
    private let config: CohereHTTPConfiguration

    public init(modelID: String, http: AIProviderHTTPClient) {
        self.modelID = modelID
        self.config = CohereHTTPConfiguration(http: http)
    }

    public func generate(_ request: LanguageModelRequest) async throws -> TextGenerationResult {
        let prepared = try body(for: request, stream: false)
        let response = try await config.sendJSONResponse(
            path: "/chat",
            modelID: modelID,
            body: .object(prepared.body),
            headers: request.headers,
            abortSignal: request.abortSignal
        )
        let raw = response.json
        guard cohereUsageIsValid(raw["usage"]) else {
            throw AIError.invalidResponse(provider: providerID, message: "Invalid Cohere usage: token counts must be numbers.")
        }
        let text = raw["message"]?["content"]?.arrayValue?.compactMap { item in
            item["type"]?.stringValue == "text" ? item["text"]?.stringValue : nil
        }.joined() ?? ""
        let reasoning = raw["message"]?["content"]?.arrayValue?.compactMap { item in
            item["type"]?.stringValue == "thinking" ? item["thinking"]?.stringValue : nil
        }.joined() ?? ""
        let toolCalls = cohereGeneratedToolCalls(from: raw["message"]?["tool_calls"])
        guard !text.isEmpty || !reasoning.isEmpty || raw["message"] != nil else {
            throw AIError.invalidResponse(provider: providerID, message: "No Cohere message content found.")
        }
        return TextGenerationResult(
            text: text,
            reasoning: reasoning,
            finishReason: mapCohereFinishReason(raw["finish_reason"]?.stringValue),
            usage: cohereTokenUsage(from: raw),
            toolCalls: toolCalls,
            sources: cohereSources(from: raw["message"]?["citations"]),
            providerMetadata: cohereChatMetadata(usage: raw["usage"], logprobs: raw["logprobs"]),
            rawValue: raw,
            warnings: prepared.warnings,
            responseMetadata: cohereResponseMetadata(from: raw, response: response.response, modelID: modelID)
        )
    }

    public func stream(_ request: LanguageModelRequest) -> AsyncThrowingStream<LanguageStreamPart, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    let prepared = try body(for: request, stream: true)
                    let httpRequest = try config.request(
                        path: "/chat",
                        modelID: modelID,
                        body: .object(prepared.body),
                        headers: request.headers,
                        abortSignal: request.abortSignal
                    )
                    let response = try await config.streamRequest(httpRequest)
                    guard (200..<300).contains(response.statusCode) else {
                        throw apiCallError(provider: providerID, response: try await bufferedHTTPResponse(from: response, request: httpRequest))
                    }
                    let responseHead = httpResponseHead(from: response, request: httpRequest)
                    continuation.yield(.streamStart(warnings: prepared.warnings))
                    continuation.yield(.responseMetadata(cohereResponseMetadata(response: responseHead, modelID: modelID)))
                    var finishReason: String? = "interrupted"
                    var usage: TokenUsage?
                    var logprobs: [JSONValue] = []
                    var pendingToolCall: CoherePendingToolCall?
                    var citationIndex = 0
                    var activeTextIDs: Set<String> = []
                    var activeReasoningIDs: Set<String> = []
                    eventLoop: for try await event in serverSentEvents(from: response.body) {
                        if event.data == "[DONE]" { break }
                        let raw: JSONValue
                        do {
                            raw = try decodeJSONBody(Data(event.data.utf8))
                        } catch {
                            finishReason = "error"
                            continuation.yield(.error(message: String(describing: error)))
                            continue
                        }
                        if request.includeRawChunks {
                            continuation.yield(.raw(raw))
                        }
                        switch raw["type"]?.stringValue {
                        case "message-start":
                            let metadataRaw: JSONValue? = raw["id"].map { .object(["id": $0]) }
                            continuation.yield(.responseMetadata(cohereResponseMetadata(from: metadataRaw, response: responseHead, modelID: modelID)))
                        case "content-start":
                            let id = String(raw["index"]?.intValue ?? 0)
                            if raw["delta"]?["message"]?["content"]?["type"]?.stringValue == "thinking" {
                                if activeReasoningIDs.insert(id).inserted {
                                    continuation.yield(.reasoningStart(id: id))
                                }
                            } else {
                                if activeTextIDs.insert(id).inserted {
                                    continuation.yield(.textStart(id: id))
                                }
                            }
                        case "content-delta":
                            if let entry = raw["logprobs"], entry != .null { logprobs.append(entry) }
                            let id = String(raw["index"]?.intValue ?? 0)
                            if let text = raw["delta"]?["message"]?["content"]?["text"]?.stringValue {
                                if activeTextIDs.insert(id).inserted {
                                    continuation.yield(.textStart(id: id))
                                }
                                continuation.yield(.textDeltaPart(id: id, delta: text))
                            }
                            if let thinking = raw["delta"]?["message"]?["content"]?["thinking"]?.stringValue {
                                if activeReasoningIDs.insert(id).inserted {
                                    continuation.yield(.reasoningStart(id: id))
                                }
                                continuation.yield(.reasoningDeltaPart(id: id, delta: thinking))
                            }
                        case "content-end":
                            let id = String(raw["index"]?.intValue ?? 0)
                            if activeReasoningIDs.remove(id) != nil {
                                continuation.yield(.reasoningEnd(id: id))
                            } else if activeTextIDs.remove(id) != nil {
                                continuation.yield(.textEnd(id: id))
                            }
                        case "citation-start":
                            if let value = raw["delta"]?["message"]?["citations"], value != .null {
                                let list = value.arrayValue == nil ? JSONValue.array([value]) : value
                                let sources = cohereSources(from: list, startIndex: citationIndex)
                                citationIndex += list.arrayValue?.count ?? 0
                                for source in sources { continuation.yield(.source(source)) }
                            }
                        case "tool-call-start":
                            let toolCall = raw["delta"]?["message"]?["tool_calls"]
                            if let id = toolCall?["id"]?.stringValue,
                               let name = toolCall?["function"]?["name"]?.stringValue {
                                let arguments = toolCall?["function"]?["arguments"]?.stringValue ?? ""
                                pendingToolCall = CoherePendingToolCall(id: id, name: name, arguments: arguments, rawValue: toolCall)
                                continuation.yield(.toolInputStart(id: id, name: name))
                                continuation.yield(.toolCallDelta(id: id, name: name, argumentsDelta: arguments, index: nil))
                                if !arguments.isEmpty {
                                    continuation.yield(.toolInputDelta(id: id, delta: arguments))
                                }
                            }
                        case "tool-call-delta":
                            let arguments = raw["delta"]?["message"]?["tool_calls"]?["function"]?["arguments"]?.stringValue ?? ""
                            if var pending = pendingToolCall {
                                pending.arguments += arguments
                                pending.rawValue = raw["delta"]?["message"]?["tool_calls"] ?? pending.rawValue
                                pendingToolCall = pending
                                continuation.yield(.toolCallDelta(id: pending.id, name: pending.name, argumentsDelta: arguments, index: nil))
                                if !arguments.isEmpty {
                                    continuation.yield(.toolInputDelta(id: pending.id, delta: arguments))
                                }
                            }
                        case "tool-call-end":
                            if let pending = pendingToolCall {
                                continuation.yield(.toolInputEnd(id: pending.id))
                                continuation.yield(.toolCall(AIToolCall(
                                    id: pending.id,
                                    name: pending.name,
                                    arguments: try cohereStreamedToolArguments(pending.arguments),
                                    rawValue: pending.rawValue
                                )))
                                pendingToolCall = nil
                            }
                        case "message-end":
                            guard let delta = raw["delta"], cohereUsageIsValid(delta["usage"]) else {
                                finishReason = "error"
                                continuation.yield(.error(message: "Invalid Cohere message-end event: token counts must be numbers."))
                                continue
                            }
                            finishReason = mapCohereFinishReason(delta["finish_reason"]?.stringValue)
                            usage = cohereTokenUsage(from: delta)
                            break eventLoop
                        case "citation-end", "tool-plan-delta":
                            break
                        default:
                            // Upstream validates chunks against a discriminated union; unknown
                            // event types fail validation and surface as error parts.
                            finishReason = "error"
                            continuation.yield(.error(message: "Invalid Cohere stream event type: \(raw["type"].flatMap { $0.stringValue } ?? "missing")."))
                        }
                    }
                    for id in activeTextIDs.sorted() {
                        continuation.yield(.textEnd(id: id))
                    }
                    for id in activeReasoningIDs.sorted() {
                        continuation.yield(.reasoningEnd(id: id))
                    }
                    continuation.yield(.finishMetadata(
                        reason: finishReason,
                        usage: usage,
                        providerMetadata: cohereChatMetadata(usage: usage?.rawValue, logprobs: logprobs.isEmpty ? nil : .array(logprobs))
                    ))
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { @Sendable _ in task.cancel() }
        }
    }

    private func body(for request: LanguageModelRequest, stream: Bool) throws -> CoherePreparedCall {
        var thinkingWarnings: [AIWarning] = []
        var options = try cohereProviderOptions(from: request)
        let responseFormat = cohereResolvedResponseFormat(request: request, options: &options)
        let toolChoice = request.toolChoice ?? options.removeValue(forKey: "toolChoice")
        let prompt = try coherePromptJSON(from: request.messages)
        var body: [String: JSONValue] = [
            "model": .string(modelID),
            "messages": .array(prompt.messages)
        ]
        if !prompt.documents.isEmpty { body["documents"] = .array(prompt.documents) }
        if stream { body["stream"] = true }
        if let maxOutputTokens = request.maxOutputTokens { body["max_tokens"] = .number(Double(maxOutputTokens)) }
        if let temperature = request.temperature { body["temperature"] = .number(temperature) }
        if let topP = request.topP { body["p"] = .number(topP) }
        if let topK = request.topK { body["k"] = .number(Double(topK)) }
        if let frequencyPenalty = request.frequencyPenalty { body["frequency_penalty"] = .number(frequencyPenalty) }
        if let presencePenalty = request.presencePenalty { body["presence_penalty"] = .number(presencePenalty) }
        if let seed = request.seed { body["seed"] = .number(Double(seed)) }
        if !request.stopSequences.isEmpty { body["stop_sequences"] = .array(request.stopSequences) }
        if let responseFormat {
            body["response_format"] = responseFormat
        }
        if let thinking = cohereThinking(reasoning: request.reasoning, options: &options, warnings: &thinkingWarnings) {
            body["thinking"] = thinking
        }
        let preparedTools = cohereTools(from: request.tools, only: cohereForcedToolName(from: toolChoice))
        // Upstream sends the (possibly empty after filtering) tools array whenever tools were provided.
        if !request.tools.isEmpty {
            body["tools"] = .array(preparedTools.tools)
            if let toolChoice = cohereToolChoice(from: toolChoice) {
                body["tool_choice"] = toolChoice
            }
        }
        for (key, value) in options where !["thinking", "responseFormat", "toolChoice"].contains(key) {
            switch key {
            case "safetyMode": body["safety_mode"] = value
            case "citationOptions": body["citation_options"] = value
            case "strictTools": body["strict_tools"] = value
            default: body[key] = value
            }
        }
        // Upstream order: tool warnings, prompt warnings, then reasoning warnings.
        var warnings = preparedTools.warnings
        warnings.append(contentsOf: prompt.warnings)
        warnings.append(contentsOf: thinkingWarnings)
        return CoherePreparedCall(body: body, warnings: warnings)
    }
}

struct CoherePreparedCall {
    var body: [String: JSONValue]
    var warnings: [AIWarning]
}

struct CoherePendingToolCall {
    var id: String
    var name: String
    var arguments: String
    var rawValue: JSONValue?
}

struct CoherePreparedTools {
    var tools: [JSONValue]
    var warnings: [AIWarning]
}

func cohereProviderOptions(from request: LanguageModelRequest) throws -> [String: JSONValue] {
    var output = cohereProviderOptions(from: request.extraBody)
    if let value = request.providerOptions["cohere"] {
        guard value != .null else { return output }
        guard let nested = value.objectValue else {
            throw AIError.invalidArgument(argument: "providerOptions.cohere", message: "Cohere provider options must be an object.")
        }
        for key in cohereLanguageProviderOptionKeys {
            output.removeValue(forKey: key)
        }
        output.merge(try cohereValidateLanguageProviderOptions(nested)) { _, providerValue in providerValue }
    }
    return output
}

func cohereProviderOptions(from extraBody: [String: JSONValue]) -> [String: JSONValue] {
    var output = extraBody
    if let nested = output.removeValue(forKey: "cohere")?.objectValue {
        output.merge(nested) { _, nested in nested }
    }
    return output
}

let cohereLanguageProviderOptionKeys: Set<String> = ["thinking", "safetyMode", "citationOptions", "strictTools", "logprobs", "priority"]

func cohereResolvedResponseFormat(request: LanguageModelRequest, options: inout [String: JSONValue]) -> JSONValue? {
    if let responseFormat = request.responseFormat {
        options.removeValue(forKey: "responseFormat")
        return cohereResponseFormatJSON(responseFormat)
    }
    return cohereResponseFormat(from: options.removeValue(forKey: "responseFormat"))
}

func cohereResponseFormatJSON(_ responseFormat: AIResponseFormat) -> JSONValue? {
    switch responseFormat {
    case .text:
        return nil
    case let .json(schema, _, _):
        return .object([
            "type": .string("json_object"),
            "json_schema": schema
        ])
    }
}

func cohereResponseFormat(from value: JSONValue?) -> JSONValue? {
    guard let value else { return nil }
    if value["type"]?.stringValue == "json" {
        return .object([
            "type": .string("json_object"),
            "json_schema": value["schema"]
        ])
    }
    return value
}

func cohereThinking(reasoning: String?, options: inout [String: JSONValue], warnings: inout [AIWarning]) -> JSONValue? {
    if let thinking = options.removeValue(forKey: "thinking") {
        return cohereThinking(from: thinking)
    }
    guard let reasoning, isCustomReasoning(reasoning) else { return nil }
    if reasoning == "none" {
        return .object(["type": .string("disabled")])
    }
    let tokenBudget = mapReasoningToProviderBudget(
        reasoning: reasoning,
        maxOutputTokens: 32768,
        maxReasoningBudget: 32768,
        warnings: &warnings
    )
    return .object([
        "type": .string("enabled"),
        "token_budget": tokenBudget.map { .number(Double($0)) }
    ])
}

func cohereThinking(from value: JSONValue) -> JSONValue {
    guard var object = value.objectValue else { return value }
    if let tokenBudget = object.removeValue(forKey: "tokenBudget") {
        object["token_budget"] = tokenBudget
    }
    if object["type"] == nil {
        object["type"] = .string("enabled")
    }
    return .object(object)
}

func cohereTools(from tools: [String: JSONValue], only forcedToolName: String? = nil) -> CoherePreparedTools {
    var warnings: [AIWarning] = []
    let values = tools.sorted { $0.key < $1.key }.compactMap { name, schema -> JSONValue? in
        let object = schema.objectValue
        if object?["type"]?.stringValue == "provider" || object?["id"]?.stringValue != nil {
            warnings.append(AIWarning(
                type: "unsupported",
                feature: "provider-defined tool \(object?["id"]?.stringValue ?? name)"
            ))
            return nil
        }
        guard forcedToolName == nil || forcedToolName == name else { return nil }
        return .object([
            "type": .string("function"),
            "function": .object([
                "name": .string(name),
                "description": schema["description"],
                // Upstream `cohere-prepare-tools` sends `tool.inputSchema` as `parameters`.
                "parameters": aiFunctionToolInputSchema(schema)
            ])
        ])
    }
    return CoherePreparedTools(tools: values, warnings: warnings)
}

func cohereForcedToolName(from value: JSONValue?) -> String? {
    guard value?["type"]?.stringValue == "tool" else { return nil }
    return value?["toolName"]?.stringValue ?? value?["name"]?.stringValue
}

func cohereToolChoice(from value: JSONValue?) -> JSONValue? {
    switch value?["type"]?.stringValue ?? value?.stringValue {
    case "none":
        return .string("NONE")
    case "required", "tool":
        return .string("REQUIRED")
    case "auto", nil:
        return nil
    default:
        return value
    }
}

func coherePromptJSON(from messages: [AIMessage]) throws -> (messages: [JSONValue], documents: [JSONValue], warnings: [AIWarning]) {
    var cohereMessages: [JSONValue] = []
    var documents: [JSONValue] = []
    var warnings: [AIWarning] = []

    for message in messages {
        let converted = try cohereMessageJSON(message)
        cohereMessages.append(contentsOf: converted.messages)
        documents.append(contentsOf: converted.documents)
        warnings.append(contentsOf: converted.warnings)
    }

    return (cohereMessages, documents, warnings)
}

func cohereMessageJSON(_ message: AIMessage) throws -> (messages: [JSONValue], documents: [JSONValue], warnings: [AIWarning]) {
    switch message.role {
    case .system:
        return ([.object(["role": .string("system"), "content": .string(message.combinedText)])], [], [])
    case .assistant:
        var output: [String: JSONValue] = ["role": .string("assistant")]
        let toolCalls = message.content.compactMap(cohereAssistantToolCallJSON)
        if !toolCalls.isEmpty {
            output["tool_calls"] = .array(toolCalls)
        } else {
            output["content"] = .string(message.content.compactMap(\.text).joined())
        }
        return ([.object(output)], [], [])
    case .tool:
        // Upstream maps tool results only; approval responses produce no message.
        return (message.content.compactMap(cohereToolResultMessageJSON), [], [])
    case .user:
        let hasImage = message.content.contains {
            if let payload = $0.filePayload { return cohereIsImageMediaType(payload.mimeType) }
            if case .imageURL = $0 { return true }
            return false
        }
        var documents: [JSONValue] = []
        for part in message.content {
            if let document = try cohereDocumentJSON(part) {
                documents.append(document)
            }
        }
        guard hasImage else {
            let text = message.content.compactMap(\.text).joined()
            return ([.object(["role": .string("user"), "content": .string(text)])], documents, [])
        }
        var content: [JSONValue] = []
        for part in message.content {
            if let converted = try cohereContentPartJSON(part) {
                content.append(converted)
            }
        }
        return ([.object([
            "role": .string("user"),
            "content": .array(content)
        ])], documents, [])
    }
}

func cohereAssistantToolCallJSON(_ part: AIContentPart) -> JSONValue? {
    guard case let .toolCall(call) = part else { return nil }
    return .object([
        "id": .string(call.id),
        "type": .string("function"),
        "function": .object([
            "name": .string(call.name),
            "arguments": .string(cohereSerializeToolCallArguments(call.arguments))
        ])
    ])
}

func cohereToolResultMessageJSON(_ part: AIContentPart) -> JSONValue? {
    guard case let .toolResult(result) = part else { return nil }
    return .object([
        "role": .string("tool"),
        "content": .string(cohereToolResultContent(result)),
        "tool_call_id": .string(result.toolCallID)
    ])
}

func cohereToolResultContent(_ result: AIToolResult) -> String {
    let output = result.modelOutput ?? result.result
    // A plain string tool output becomes a `text` model output upstream.
    if let text = output.stringValue {
        return text
    }
    switch output["type"]?.stringValue {
    case "text", "error-text":
        return output["value"]?.stringValue ?? ""
    case "execution-denied":
        return output["reason"]?.stringValue ?? "Tool call execution denied."
    case "content", "json", "error-json":
        if let value = output["value"] {
            return cohereJSONString(value) ?? value.stringValue ?? ""
        }
        return cohereJSONString(output) ?? output.stringValue ?? ""
    default:
        return cohereJSONString(output) ?? output.stringValue ?? ""
    }
}

func cohereJSONString(_ value: JSONValue) -> String? {
    try? decisionJSONText(value)
}

func cohereContentPartJSON(_ part: AIContentPart) throws -> JSONValue? {
    switch part {
    case let .text(text, _):
        return text.isEmpty ? nil : .object(["type": .string("text"), "text": .string(text)])
    case let .reasoning(text, _):
        return text.isEmpty ? nil : .object(["type": .string("text"), "text": .string(text)])
    case let .imageURL(url, providerMetadata):
        return try cohereImageURLPart(url: url, providerMetadata: providerMetadata)
    case let .data(mimeType, data, providerMetadata) where cohereIsImageMediaType(mimeType),
         let .file(mimeType, data, _, providerMetadata) where cohereIsImageMediaType(mimeType):
        let mediaType = try resolveFullMediaType(mediaType: mimeType, data: data)
        return try cohereImageURLPart(
            url: "data:\(mediaType);base64,\(data.base64EncodedString())",
            providerMetadata: providerMetadata
        )
    case .providerReference:
        throw AIError.invalidArgument(
            argument: "files",
            message: "Cohere chat API expects file URLs to be downloaded before prompt conversion."
        )
    case .data, .file, .reasoningFile, .custom, .toolCall, .toolResult, .toolApprovalRequest, .toolApprovalResponse:
        return nil
    }
}

func cohereImageURLPart(url: String, providerMetadata: [String: JSONValue]) throws -> JSONValue {
    var imageURL: [String: JSONValue] = ["url": .string(url)]
    if let detail = providerMetadata["cohere"]?["detail"], detail != .null {
        guard let value = detail.stringValue, ["auto", "low", "high"].contains(value) else {
            throw AIError.invalidArgument(
                argument: "providerOptions.cohere.detail",
                message: "Cohere image detail must be auto, low, or high."
            )
        }
        imageURL["detail"] = detail
    }
    return .object(["type": .string("image_url"), "image_url": .object(imageURL)])
}

func cohereDocumentJSON(_ part: AIContentPart) throws -> JSONValue? {
    // Upstream turns every non-image file into a text document without reading its media type.
    guard let payload = part.filePayload, !cohereIsImageMediaType(payload.mimeType) else {
        return nil
    }
    var data: [String: JSONValue] = [
        "text": .string(String(decoding: payload.data, as: UTF8.self))
    ]
    if let filename = payload.filename { data["title"] = .string(filename) }
    return .object(["data": .object(data)])
}

func cohereIsImageMediaType(_ mediaType: String) -> Bool {
    mediaType == "image" || mediaType.hasPrefix("image/")
}


func mapCohereFinishReason(_ reason: String?) -> String? {
    switch reason {
    case "COMPLETE", "STOP_SEQUENCE":
        return "stop"
    case "MAX_TOKENS":
        return "length"
    case "ERROR":
        return "error"
    case "TOOL_CALL":
        return "tool-calls"
    default:
        return "other"
    }
}

func cohereSources(from value: JSONValue?, startIndex: Int = 0) -> [AISource] {
    value?.arrayValue?.enumerated().compactMap { index, citation in
        guard let document = citation["sources"]?.arrayValue?.compactMap({ $0["document"]?.objectValue }).first else { return nil }
        var metadata: [String: JSONValue] = [:]
        if let start = citation["start"], start != .null { metadata["start"] = start }
        if let end = citation["end"], end != .null { metadata["end"] = end }
        if let text = citation["text"], text != .null { metadata["text"] = text }
        if let sources = citation["sources"], sources != .null { metadata["sources"] = sources }
        if let citationType = citation["type"], citationType != .null { metadata["citationType"] = citationType }
        return AISource(
            id: "cohere-citation-\(startIndex + index)",
            sourceType: "document",
            title: document["title"]?.stringValue.flatMap { $0.isEmpty ? nil : $0 } ?? "Document",
            mediaType: "text/plain",
            providerMetadata: ["cohere": .object(metadata)],
            rawValue: citation
        )
    } ?? []
}

/// Generate path: upstream only replaces the literal `null` with `{}` and keeps other arguments verbatim.
func cohereGeneratedToolCalls(from value: JSONValue?) -> [AIToolCall] {
    value?.arrayValue?.enumerated().compactMap { index, item in
        guard let name = item["function"]?["name"]?.stringValue else { return nil }
        let arguments = item["function"]?["arguments"]?.stringValue ?? ""
        return AIToolCall(
            id: item["id"]?.stringValue ?? "tool-call-\(index)",
            name: name,
            arguments: arguments == "null" ? "{}" : arguments,
            rawValue: item
        )
    } ?? []
}

/// Stream path: upstream parses the accumulated arguments (empty -> `{}`), rejects invalid JSON or
/// prototype keys by failing the stream, maps `null` to `{}` and re-serializes the parsed value.
func cohereStreamedToolArguments(_ arguments: String) throws -> String {
    let trimmed = arguments.trimmingCharacters(in: .whitespacesAndNewlines)
    let parsed = try secureJSONParse(trimmed.isEmpty ? "{}" : trimmed)
    return try decisionJSONText(parsed == .null ? .object([:]) : parsed)
}

func cohereUsageIsValid(_ usage: JSONValue?) -> Bool {
    guard let usage, usage != .null else { return true }
    guard let object = usage.objectValue else { return false }
    func isNumberOrNull(_ value: JSONValue?) -> Bool {
        switch value {
        case nil, .null?, .number?: return true
        default: return false
        }
    }
    for key in ["billed_units", "tokens"] {
        guard let nested = object[key], nested != .null else { continue }
        guard let nestedObject = nested.objectValue,
              isNumberOrNull(nestedObject["input_tokens"]),
              isNumberOrNull(nestedObject["output_tokens"]),
              isNumberOrNull(nestedObject["reasoning_tokens"]),
              isNumberOrNull(nestedObject["search_units"]),
              isNumberOrNull(nestedObject["classifications"]) else { return false }
    }
    return isNumberOrNull(object["cached_tokens"])
}

func cohereTokenUsage(from raw: JSONValue) -> TokenUsage? {
    guard let usage = raw["usage"], usage != .null else { return nil }
    let tokens = usage["tokens"]
    let inputTokens = tokens?["input_tokens"]?.intValue
    let cachedTokens = usage["cached_tokens"]?.intValue
    return TokenUsage(
        inputTokens: inputTokens,
        outputTokens: tokens?["output_tokens"]?.intValue,
        totalTokens: (tokens?["input_tokens"]?.intValue).flatMap { input in
            (tokens?["output_tokens"]?.intValue).map { input + $0 }
        },
        inputTokensNoCache: inputTokens.map { $0 - (cachedTokens ?? 0) },
        inputTokensCacheRead: cachedTokens,
        outputTextTokens: tokens?["output_tokens"]?.intValue.map { max(0, $0 - (tokens?["reasoning_tokens"]?.intValue ?? 0)) },
        outputReasoningTokens: tokens?["reasoning_tokens"]?.intValue,
        rawValue: usage
    )
}

func cohereResponseMetadata(from raw: JSONValue? = nil, response: AIHTTPResponse, modelID: String) -> AIResponseMetadata {
    AIResponseMetadata(
        id: raw?["id"]?.stringValue ?? raw?["generation_id"]?.stringValue,
        timestamp: Date(),
        modelID: raw?["model"]?.stringValue ?? modelID,
        headers: response.headers,
        body: raw
    )
}

private func cohereSerializeToolCallArguments(_ input: String) -> String {
    if (try? decodeJSONBody(Data(input.utf8))) != nil { return input }
    return canonicalJSONText(.string(input)) ?? input
}

func cohereChatMetadata(usage: JSONValue?, logprobs: JSONValue?) -> [String: JSONValue] {
    var billed: [String: JSONValue] = [:]
    for (wire, key) in [("input_tokens", "inputTokens"), ("output_tokens", "outputTokens"),
                        ("search_units", "searchUnits"), ("classifications", "classifications")] {
        if let value = usage?["billed_units"]?[wire], value != .null { billed[key] = value }
    }
    var metadata: [String: JSONValue] = [:]
    if !billed.isEmpty { metadata["billedUnits"] = .object(billed) }
    if let logprobs, logprobs != .null { metadata["logprobs"] = logprobs }
    return metadata.isEmpty ? [:] : ["cohere": .object(metadata)]
}
