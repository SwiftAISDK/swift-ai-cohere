import Foundation
import SwiftAIProvider
import SwiftAITransport
import SwiftAIProviderUtilities


public final class CohereEmbeddingModel: EmbeddingModel, @unchecked Sendable {
    public let providerID = "cohere.textEmbedding"
    public let modelID: String
    public var maxEmbeddingsPerCall: Int? { 96 }
    private let config: CohereHTTPConfiguration

    public init(modelID: String, http: AIProviderHTTPClient) {
        self.modelID = modelID
        self.config = CohereHTTPConfiguration(http: http)
    }

    public var providerOptionsTransformer: AIEmbeddingProviderOptionsTransformer? {
        { context in
            var options = context.providerOptions
            guard var cohere = options["cohere"]?.objectValue, let parts = cohere["content"]?.arrayValue else { return options }
            try validateContentCount(parts.count, values: context.values.count)
            guard context.startIndex >= 0, context.endIndex <= parts.count, context.startIndex <= context.endIndex else {
                throw AIError.invalidArgument(argument: "providerOptions", message: "Invalid embedding batch range.")
            }
            cohere["content"] = .array(Array(parts[context.startIndex..<context.endIndex]))
            options["cohere"] = .object(cohere)
            return options
        }
    }

    public func embed(_ request: EmbeddingRequest) async throws -> EmbeddingResult {
        let options = try cohereEmbeddingProviderOptions(
            extraBody: request.extraBody,
            providerOptions: request.providerOptions
        )
        let content = options["content"]?.arrayValue
        if let content { try validateContentCount(content.count, values: request.values.count) }
        let embeddingLimit = maxEmbeddingsPerCall ?? 96
        guard request.values.count <= embeddingLimit else {
            throw AITooManyEmbeddingValuesForCallError(
                provider: providerID,
                modelID: modelID,
                maxEmbeddingsPerCall: embeddingLimit,
                values: request.values
            )
        }
        let embeddingType = options["embeddingType"]?.stringValue ?? "float"
        var body: [String: JSONValue] = [
            "model": .string(modelID),
            "embedding_types": .array([.string(embeddingType)]),
            "input_type": options["inputType"] ?? options["input_type"] ?? .string("search_query")
        ]
        if let content {
            body["inputs"] = .array(zip(request.values, content).map { value, entry in
                let text: JSONValue = ["type": "text", "text": .string(value)]
                var parts: [JSONValue] = value.isEmpty && entry != .null ? [] : [text]
                parts += entry.arrayValue ?? []
                return ["content": .array(parts)]
            })
        } else { body["texts"] = .array(request.values) }
        if let dimensions = request.dimensions {
            body["output_dimension"] = .number(Double(dimensions))
        }
        for (key, value) in options {
            switch key {
            case "content": break
            case "inputType":
                body["input_type"] = value
            case "outputDimension":
                body["output_dimension"] = value
            case "embeddingType":
                body["embedding_types"] = .array([value])
            default:
                body[key] = value
            }
        }
        let response = try await config.sendJSONResponse(path: "/embed", modelID: modelID, body: .object(body), headers: request.headers, abortSignal: request.abortSignal)
        let raw = response.json
        guard let vectors = raw["embeddings"]?[embeddingType]?.arrayValue,
              vectors.allSatisfy({ $0.arrayValue?.allSatisfy { $0.doubleValue?.isFinite == true } == true }),
              let billed = raw["meta"]?["billed_units"]?.objectValue,
              ["input_tokens", "image_tokens"].allSatisfy({ billed[$0] == nil || billed[$0] == .null || billed[$0]?.doubleValue != nil }) else {
            throw AIError.invalidResponse(provider: providerID, message: "Invalid Cohere \(embeddingType) embedding response.")
        }
        let embeddings = vectors.map { $0.arrayValue!.compactMap(\.doubleValue) }
        return EmbeddingResult(
            embeddings: embeddings,
            usage: TokenUsage(totalTokens: (billed["input_tokens"]?.intValue ?? 0) + (billed["image_tokens"]?.intValue ?? 0)),
            rawValue: raw,
            requestMetadata: AIRequestMetadata(body: .object(body), headers: request.headers),
            responseMetadata: aiResponseMetadata(from: raw, response: response.response, modelID: modelID)
        )
    }
}

public final class CohereRerankingModel: RerankingModel, @unchecked Sendable {
    public let providerID = "cohere.reranking"
    public let modelID: String
    private let config: CohereHTTPConfiguration

    public init(modelID: String, http: AIProviderHTTPClient) {
        self.modelID = modelID
        self.config = CohereHTTPConfiguration(http: http)
    }

    public func rerank(_ request: RerankingRequest) async throws -> RerankingResult {
        let options = try cohereRerankingProviderOptions(
            extraBody: request.extraBody,
            providerOptions: request.providerOptions
        )
        let preparedDocuments = cohereRerankingDocuments(from: request)
        var body: [String: JSONValue] = [
            "model": .string(modelID),
            "query": .string(request.query),
            "documents": .array(preparedDocuments.documents.map(JSONValue.string))
        ]
        if let topK = request.topK { body["top_n"] = .number(Double(topK)) }
        for (key, value) in options {
            switch key {
            case "relevantSpans":
                body["relevant_spans"] = .object(["mode": "enabled", "threshold": value["threshold"], "max_spans": value["maxSpans"]])
            case "maxTokensPerDoc":
                body["max_tokens_per_doc"] = value
            default:
                body[key] = value
            }
        }
        let response = try await config.sendJSONResponse(path: "/rerank", modelID: modelID, body: .object(body), headers: request.headers, abortSignal: request.abortSignal)
        let raw = response.json
        var metadata: [String: JSONValue] = [:]
        if options["relevantSpans"] != nil {
            let rows = (raw["results"]?.arrayValue ?? []).map { row -> JSONValue in
                ["index": row["index"] ?? .null, "spans": .array(row["relevant_spans"]?.arrayValue ?? [])]
            }
            metadata["cohere"] = ["relevantSpans": .array(rows)]
        }
        return RerankingResult(
            results: rerankingResults(from: raw["results"]),
            rawValue: raw,
            warnings: preparedDocuments.warnings,
            providerMetadata: metadata,
            requestMetadata: AIRequestMetadata(body: .object(body), headers: request.headers),
            responseMetadata: aiResponseMetadata(from: raw, response: response.response, modelID: modelID)
        )
    }
}

let cohereEmbeddingProviderOptionKeys: Set<String> = ["embeddingType", "inputType", "truncate", "outputDimension", "content"]
let cohereRerankingProviderOptionKeys: Set<String> = ["maxTokensPerDoc", "priority", "relevantSpans"]

func cohereEmbeddingProviderOptions(
    extraBody: [String: JSONValue],
    providerOptions: [String: JSONValue]
) throws -> [String: JSONValue] {
    var output = cohereProviderOptions(from: extraBody)
    if let value = providerOptions["cohere"] {
        guard value != .null else { return output }
        guard let nested = value.objectValue else {
            throw AIError.invalidArgument(argument: "providerOptions.cohere", message: "Cohere provider options must be an object.")
        }
        for key in cohereEmbeddingProviderOptionKeys {
            output.removeValue(forKey: key)
        }
        output.merge(try cohereValidateEmbeddingProviderOptions(nested)) { _, providerValue in providerValue }
    }
    return output
}

func cohereRerankingProviderOptions(
    extraBody: [String: JSONValue],
    providerOptions: [String: JSONValue]
) throws -> [String: JSONValue] {
    var output = cohereProviderOptions(from: extraBody)
    if let value = providerOptions["cohere"] {
        guard value != .null else { return output }
        guard let nested = value.objectValue else {
            throw AIError.invalidArgument(argument: "providerOptions.cohere", message: "Cohere provider options must be an object.")
        }
        for key in cohereRerankingProviderOptionKeys {
            output.removeValue(forKey: key)
        }
        output.merge(try cohereValidateRerankingProviderOptions(nested)) { _, providerValue in providerValue }
    }
    return output
}

func cohereValidateLanguageProviderOptions(_ options: [String: JSONValue]) throws -> [String: JSONValue] {
    var settings: [String: JSONValue] = [:]
    for key in cohereLanguageProviderOptionKeys where key != "thinking" {
        guard let value = options[key] else { continue }
        switch key {
        case "safetyMode" where ["STRICT", "CONTEXTUAL", "OFF"].contains(value.stringValue ?? ""): break
        case "priority" where value.doubleValue != nil: break
        case "logprobs" where value.boolValue != nil, "strictTools" where value.boolValue != nil: break
        case "citationOptions" where value.objectValue != nil && (value["mode"] == nil ||
            ["ENABLED", "DISABLED", "FAST", "ACCURATE", "OFF"].contains(value["mode"]?.stringValue ?? "")):
            settings[key] = .object(["mode": value["mode"]])
            continue
        default: throw AIError.invalidArgument(argument: "providerOptions.cohere.\(key)", message: "Invalid Cohere \(key).")
        }
        settings[key] = value
    }
    guard let thinking = options["thinking"] else { return settings }
    guard thinking != .null else {
        throw AIError.invalidArgument(argument: "providerOptions.cohere.thinking", message: "Cohere thinking cannot be null.")
    }
    guard let object = thinking.objectValue else {
        throw AIError.invalidArgument(argument: "providerOptions.cohere.thinking", message: "Cohere thinking must be an object.")
    }
    var output: [String: JSONValue] = [:]
    if let type = object["type"] {
        guard type != .null else {
            throw AIError.invalidArgument(argument: "providerOptions.cohere.thinking.type", message: "Cohere thinking.type cannot be null.")
        }
        guard let string = type.stringValue, ["enabled", "disabled"].contains(string) else {
            throw AIError.invalidArgument(argument: "providerOptions.cohere.thinking.type", message: "Cohere thinking.type must be enabled or disabled.")
        }
        output["type"] = type
    }
    if let tokenBudget = object["tokenBudget"] {
        guard tokenBudget != .null else {
            throw AIError.invalidArgument(argument: "providerOptions.cohere.thinking.tokenBudget", message: "Cohere thinking.tokenBudget cannot be null.")
        }
        try cohereRequireNumber(tokenBudget, argument: "providerOptions.cohere.thinking.tokenBudget", message: "Cohere thinking.tokenBudget must be a number.")
        output["tokenBudget"] = tokenBudget
    }
    settings["thinking"] = .object(output)
    return settings
}

func cohereValidateEmbeddingProviderOptions(_ options: [String: JSONValue]) throws -> [String: JSONValue] {
    var output: [String: JSONValue] = [:]
    for (key, value) in options where cohereEmbeddingProviderOptionKeys.contains(key) {
        guard value != .null else {
            throw AIError.invalidArgument(argument: "providerOptions.cohere.\(key)", message: "Cohere \(key) cannot be null.")
        }
        switch key {
        case "content":
            output[key] = try cohereEmbeddingContent(value)
        case "embeddingType":
            guard let string = value.stringValue, ["float", "int8", "uint8", "binary", "ubinary"].contains(string) else {
                throw AIError.invalidArgument(argument: "providerOptions.cohere.embeddingType", message: "Cohere embeddingType must be float, int8, uint8, binary, or ubinary.")
            }
            output[key] = value
        case "inputType":
            guard let string = value.stringValue, ["search_document", "search_query", "classification", "clustering", "image"].contains(string) else {
                throw AIError.invalidArgument(argument: "providerOptions.cohere.inputType", message: "Cohere inputType must be one of search_document, search_query, classification, clustering, image.")
            }
            output[key] = value
        case "truncate":
            guard let string = value.stringValue, ["NONE", "START", "END"].contains(string) else {
                throw AIError.invalidArgument(argument: "providerOptions.cohere.truncate", message: "Cohere truncate must be one of NONE, START, END.")
            }
            output[key] = value
        case "outputDimension":
            guard let dimension = value.intValue, [256, 512, 768, 1024, 1536, 2048].contains(dimension), value.doubleValue == Double(dimension) else {
                throw AIError.invalidArgument(argument: "providerOptions.cohere.outputDimension", message: "Cohere outputDimension must be one of 256, 512, 768, 1024, 1536, 2048.")
            }
            output[key] = value
        default:
            break
        }
    }
    return output
}

func cohereValidateRerankingProviderOptions(_ options: [String: JSONValue]) throws -> [String: JSONValue] {
    var output: [String: JSONValue] = [:]
    for (key, value) in options where cohereRerankingProviderOptionKeys.contains(key) {
        guard value != .null else {
            throw AIError.invalidArgument(argument: "providerOptions.cohere.\(key)", message: "Cohere \(key) cannot be null.")
        }
        if key == "relevantSpans" {
            guard let object = value.objectValue else {
                throw AIError.invalidArgument(argument: "providerOptions.cohere.relevantSpans", message: "Expected an object.")
            }
            for field in ["threshold", "maxSpans"] {
                if let option = object[field] {
                    try cohereRequireNumber(option, argument: "providerOptions.cohere.relevantSpans." + field, message: "Expected a number.")
                }
            }
            output[key] = value
            continue
        }
        try cohereRequireNumber(value, argument: "providerOptions.cohere.\(key)", message: "Cohere \(key) must be a number.")
        output[key] = value
    }
    return output
}

func cohereRequireNumber(_ value: JSONValue, argument: String, message: String) throws {
    guard value.doubleValue != nil else {
        throw AIError.invalidArgument(argument: argument, message: message)
    }
}

struct CohereRerankingDocuments {
    var documents: [String]
    var warnings: [AIWarning]
}

func cohereRerankingDocuments(from request: RerankingRequest) -> CohereRerankingDocuments {
    guard let documentObjects = request.documentObjects else {
        return CohereRerankingDocuments(documents: request.documents, warnings: [])
    }
    let documents = documentObjects.map { object in
        cohereJSONString(.object(object)) ?? ""
    }
    return CohereRerankingDocuments(
        documents: documents,
        warnings: [
            AIWarning(
                type: "compatibility",
                feature: "object documents",
                message: "Object documents are converted to strings."
            )
        ]
    )
}
private func validateContentCount(_ count: Int, values: Int) throws {
    guard count == values else {
        throw AIError.invalidArgument(argument: "providerOptions",
            message: "The number of providerOptions.cohere.content entries (\(count)) must match the number of values (\(values)).")
    }
}

private func cohereEmbeddingContent(_ value: JSONValue) throws -> JSONValue {
    let invalid = AIError.invalidArgument(argument: "providerOptions.cohere.content", message: "Expected text or image_url content per value.")
    guard let entries = value.arrayValue else { throw invalid }
    return .array(try entries.map { entry -> JSONValue in
        if entry == .null { return .null }
        guard let parts = entry.arrayValue, !parts.isEmpty else { throw invalid }
        return .array(try parts.map { part -> JSONValue in
            if part["type"] == "text", let text = part["text"]?.stringValue {
                return ["type": "text", "text": .string(text)]
            }
            if part["type"] == "image_url", let url = part["image_url"]?["url"]?.stringValue {
                return ["type": "image_url", "image_url": ["url": .string(url)]]
            }
            throw invalid
        })
    })
}
