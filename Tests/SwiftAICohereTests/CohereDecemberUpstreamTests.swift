import Foundation
import SwiftAIProvider
import SwiftAITransport
import Testing
@testable import SwiftAICohere

private func cohereClient(_ http: RecordingTransport) throws -> CohereProvider {
    try AIProviders.cohere(configuration: .init(apiKey: "test-api-key", transport: http))
}

private func recorded(_ http: RecordingTransport) async throws -> JSONValue {
    try decodeJSONBody(#require(await http.requests().last?.body))
}

@Test func cohereChatBillingAndOptions() async throws {
    for name in ["text", "logprobs"] {
        let bytes = try cohereFixture(name)
        let raw = try decodeJSONBody(bytes)
        let http = RecordingTransport(response: AIHTTPResponse(statusCode: 200, headers: [:], body: bytes))
        let chat = try cohereClient(http).languageModel("command-r-plus-08-2024")
        let options: [String: JSONValue] = name == "text" ? [:] : ["cohere": ["logprobs": true]]
        let result = try await chat.generate(.init(messages: [.user("Hello")], providerOptions: options))
        let body = try await recorded(http)
        if name == "text" {
            for key in ["safety_mode", "citation_options", "strict_tools", "logprobs", "priority"] {
                #expect(body[key] == nil)
            }
            #expect(result.providerMetadata == ["cohere": ["billedUnits": ["inputTokens": 12, "outputTokens": 7]]])
            _ = try await chat.generate(.init(messages: [.user("Hello")], tools: [
                "test-tool": ["type": "object", "properties": ["value": ["type": "string"]],
                              "required": ["value"], "additionalProperties": false]
            ], providerOptions: ["cohere": ["safetyMode": "STRICT", "citationOptions": ["mode": "FAST"],
                                            "strictTools": true, "priority": 5]]))
            let request = try await recorded(http)
            #expect(request["safety_mode"] == "STRICT")
            #expect(request["citation_options"] == ["mode": "FAST"])
            #expect(request["strict_tools"] == true)
            #expect(request["priority"] == 5)
        } else {
            #expect(body["logprobs"] == true)
            let tokens = try #require(raw["logprobs"])
            #expect(result.providerMetadata == ["cohere": ["billedUnits": ["inputTokens": 3, "outputTokens": 8], "logprobs": tokens]])
        }
    }
    let billed: JSONValue = ["billed_units": ["input_tokens": 5, "output_tokens": 1], "tokens": ["input_tokens": 500, "output_tokens": 4]]
    #expect(cohereChatMetadata(usage: billed, logprobs: nil) == ["cohere": ["billedUnits": ["inputTokens": 5, "outputTokens": 1]]])
    let units: JSONValue = ["input_tokens": 10, "output_tokens": .null, "search_units": 1, "classifications": 2]
    #expect(cohereChatMetadata(usage: ["billed_units": units], logprobs: nil) ==
        ["cohere": ["billedUnits": ["classifications": 2, "inputTokens": 10, "searchUnits": 1]]])
    #expect(cohereChatMetadata(usage: ["billed_units": [:], "tokens": ["input_tokens": 3]], logprobs: nil).isEmpty)
    #expect(cohereChatMetadata(usage: nil, logprobs: nil).isEmpty)
    let probs: JSONValue = [["logprobs": [-0.1], "text": "Hi", "token_ids": [1]]]
    #expect(cohereChatMetadata(usage: .null, logprobs: probs) == ["cohere": ["logprobs": probs]])
}

@Test func cohereReasoningUsage() async throws {
    let raw = #"{"message":{"role":"assistant","content":[{"type":"text","text":"Hello"}]},"usage":{"billed_units":{"input_tokens":16,"output_tokens":79},"tokens":{"input_tokens":1402,"output_tokens":84,"reasoning_tokens":67},"cached_tokens":1360}}"#
    let model = try cohereClient(RecordingTransport(response: jsonResponse(raw))).languageModel("command-r-plus-08-2024")
    let result = try await model.generate(.init(messages: [.user("Hello")]))
    #expect(result.usage?.outputTokens == 84)
    #expect(result.usage?.outputTextTokens == 17)
    #expect(result.usage?.outputReasoningTokens == 67)
    let end = #"{"type":"message-end","delta":{"finish_reason":"COMPLETE","usage":{"billed_units":{"input_tokens":14,"output_tokens":73},"tokens":{"input_tokens":39,"output_tokens":77,"reasoning_tokens":72}}}}"#
    let streaming = try cohereClient(RecordingTransport(response: sseResponse("data: \(end)\n\n"))).languageModel("command-r-plus-08-2024")
    var usage: TokenUsage?
    for try await part in streaming.stream(.init(messages: [.user("Hi")])) {
        if case .finishMetadata(_, let value, _) = part { usage = value }
    }
    #expect(usage?.outputTokens == 77)
    #expect(usage?.outputTextTokens == 5)
    #expect(usage?.outputReasoningTokens == 72)
}

@Test func cohereStreamingLogprobs() async throws {
    for name in ["text", "logprobs", "logprobs-reasoning"] {
        let chunks = String(decoding: try cohereFixture(name + ".chunks", ext: "txt"), as: UTF8.self).split(separator: "\n")
        let events = try chunks.map { try decodeJSONBody(Data($0.utf8)) }
        let http = RecordingTransport(response: sseResponse(chunks.map { "data: \($0)\n\n" }.joined()))
        let model = try cohereClient(http).languageModel("command-r-plus-08-2024")
        let options: [String: JSONValue] = name == "text" ? [:] : ["cohere": ["logprobs": true]]
        var metadata: [String: JSONValue] = [:]
        var text = "", reasoning = ""
        for try await part in model.stream(.init(messages: [.user("Hello")], providerOptions: options)) {
            switch part {
            case .textDeltaPart(_, let delta, _): text += delta
            case .reasoningDeltaPart(_, let delta, _): reasoning += delta
            case .finishMetadata(_, let usage, let info):
                metadata = info
                #expect(usage?.rawValue == events.last?["delta"]?["usage"])
            case .error(let message, _): Issue.record("Unexpected stream error \(message)")
            default: break
            }
        }
        if name == "text" {
            #expect(metadata == ["cohere": ["billedUnits": ["inputTokens": 12, "outputTokens": 7]]])
        } else {
            #expect(try await recorded(http)["logprobs"] == true)
            let probabilities = try #require(metadata["cohere"]?["logprobs"]?.arrayValue)
            #expect(probabilities == events.compactMap { $0["logprobs"] })
            #expect(probabilities.compactMap { $0["text"]?.stringValue }.joined() == reasoning + text)
            if name == "logprobs-reasoning" { #expect(text == "4") }
            else { #expect(metadata["cohere"]?["billedUnits"] == ["inputTokens": 3, "outputTokens": 8]) }
        }
    }
}

@Test func cohereMixedEmbeddings() async throws {
    let image: JSONValue = ["type": "image_url", "image_url": ["url": "data:image/png;base64,aW1hZ2U="]]
    let text: JSONValue = ["type": "text", "text": "sunny day at the beach"]
    let values = ["sunny day at the beach", "rainy day in the city"]
    let http = RecordingTransport(response: AIHTTPResponse(statusCode: 200, headers: [:], body: try cohereFixture("embedding-image")))
    let model = try cohereClient(http).embeddingModel("embed-v4.0")
    await #expect(throws: AIError.invalidArgument(argument: "providerOptions",
        message: "The number of providerOptions.cohere.content entries (1) must match the number of values (2).")) {
        _ = try await model.embed(.init(values: values, providerOptions: ["cohere": ["content": [[image]]]]))
    }
    #expect(await http.requests().isEmpty)
    _ = try await model.embed(.init(values: [values[0]], providerOptions: ["cohere": ["inputType": "search_document", "content": [[image]]]]))
    let expected: JSONValue = [
        "model": "embed-v4.0", "embedding_types": ["float"], "input_type": "search_document", "inputs": [["content": [text, image]]]
    ]
    #expect(try await recorded(http) == expected)
    let result = try await model.embed(.init(values: values, providerOptions: ["cohere": ["content": [[image], .null]]]))
    let inputs: JSONValue = [["content": [text, image]], ["content": [["type": "text", "text": "rainy day in the city"]]]]
    #expect(try await recorded(http)["inputs"] == inputs)
    #expect(result.embeddings.count == 2)
    #expect(result.usage?.totalTokens == 338)
    let transformer = try #require(model.providerOptionsTransformer)
    let sliced = try await transformer(.init(
        providerOptions: ["cohere": ["inputType": "search_document", "content": [[image], .null, [image]]]],
        values: ["value 0", "value 1", "value 2"], startIndex: 1, endIndex: 3))
    #expect(sliced == ["cohere": ["inputType": "search_document", "content": [.null, [image]]]])
    let v3 = RecordingTransport(response: AIHTTPResponse(statusCode: 200, headers: [:], body: try cohereFixture("embedding-image-v3")))
    let imageOnly = try await cohereClient(v3).embeddingModel("embed-english-v3.0").embed(.init(
        values: [""], providerOptions: ["cohere": ["inputType": "image", "content": [[image]]]]))
    #expect(try await recorded(v3)["inputs"] == [["content": [image]]])
    #expect(try await recorded(v3)["input_type"] == "image")
    #expect(imageOnly.embeddings == [[0.017044067, -0.026504517, 0.017959595, -0.04385376, -0.028686523]])
    #expect(imageOnly.usage?.totalTokens == 0)
}

@Test func cohereRerankingSpans() async throws {
    let documents = [
        "Carson City is the capital city of the American state of Nevada.",
        "The Commonwealth of the Northern Mariana Islands is a group of islands in the Pacific Ocean. Its capital is Saipan.",
        "Capitalization or capitalisation in English grammar is the use of a capital letter at the start of a word. English usage varies from capitalization in other languages.",
        "Washington, D.C. (also known as simply Washington or D.C., and officially as the District of Columbia) is the capital of the United States. It is a federal district.",
        "Capital gains are profits from the sale of an asset such as stocks or real estate. In the United States, long-term capital gains are taxed at lower rates than ordinary income."
    ]
    let cases: [(JSONValue, JSONValue?)] = [
        ([:], nil), (["relevantSpans": [:]], ["mode": "enabled"]),
        (["relevantSpans": ["threshold": 0.1, "maxSpans": 3]], ["mode": "enabled", "threshold": 0.1, "max_spans": 3])
    ]
    for (options, expected) in cases {
        let fixture = expected == nil ? "reranking.1" : "reranking-relevant-spans.1"
        let http = RecordingTransport(response: AIHTTPResponse(statusCode: 200, headers: [:], body: try cohereFixture(fixture)))
        let result = try await cohereClient(http).rerankingModel("rerank-v5.0-pro").rerank(
            .init(query: "What is the capital of the United States?", documents: documents, topK: 3, providerOptions: ["cohere": options]))
        #expect(try await recorded(http)["relevant_spans"] == expected)
        if expected == nil { #expect(result.providerMetadata.isEmpty) }
        else {
            let spans: JSONValue = [
                ["index": 3, "spans": [["start": 0, "end": 139, "score": 0.9983893], ["start": 139, "end": 165, "score": 0.35565758]]],
                ["index": 0, "spans": [["start": 0, "end": 64, "score": 0.29988983]]],
                ["index": 4, "spans": []]
            ]
            #expect(result.providerMetadata == ["cohere": ["relevantSpans": spans]])
        }
    }
}

@Test func cohereChatAndTranscriptionCapabilities() throws {
    #expect(cohereModelCapabilities("command-r-08-2024")?.endpoints["chat"]?.capabilities["sampling"]?["logprobs"] == true)
    #expect(cohereModelCapabilities("command-a-03-2025")?.endpoints["chat"]?.capabilities["sampling"]?["logprobs"] == false)
    do {
        let actual = try #require(cohereModelCapabilities("command-a-03-2025")?.endpoints["chat"]?.providerOptions)
        let expected = #"""
        {
          "thinking": {
            "description": "Enable or disable reasoning and set its token budget.",
            "support": false
          },
          "safetyMode": {
            "description": "Safety instruction that is inserted into the prompt.",
            "support": {
              "condition": "'OFF' is not supported."
            }
          },
          "citationOptions": {
            "description": "How citations are generated for documents.",
            "support": true
          },
          "strictTools": {
            "description": "Force tool calls to follow the tool definitions strictly.",
            "support": true
          },
          "logprobs": {
            "description": "Return the log probabilities of the generated tokens.",
            "support": false
          },
          "priority": {
            "description": "Request processing priority.",
            "support": true
          }
        }
        """#
        #expect(try decodeJSONBody(JSONEncoder().encode(actual)) == decodeJSONBody(Data(expected.utf8)))
    }
    do {
        let actual = try #require(cohereModelCapabilities("cohere-transcribe-2.0")?.endpoints)
        let expected = #"""
        {
          "transcription": {
            "operation": "transcription",
            "capabilities": {
              "transcription": true,
              "streaming": false,
              "duration": true,
              "segments": false,
              "language": {
                "condition": "Returned when a language code is requested. A language detected with 'auto' is not reported."
              },
              "languageDetection": true,
              "wordTimestamps": true,
              "cleanTranscripts": true
            },
            "providerOptions": {
              "language": {
                "description": "Input audio language in ISO-639-1 format, or 'auto' to detect it.",
                "support": true
              },
              "temperature": {
                "description": "Sampling temperature, between zero and one.",
                "support": true
              },
              "transcriptMode": {
                "description": "Verbatim transcript, or a clean one without disfluencies.",
                "support": true
              }
            }
          }
        }
        """#
        #expect(try decodeJSONBody(JSONEncoder().encode(actual)) == decodeJSONBody(Data(expected.utf8)))
    }
    do {
        let actual = try #require(cohereModelCapabilities("cohere-transcribe-03-2026")?.endpoints)
        let expected = #"""
        {
          "transcription": {
            "operation": "transcription",
            "capabilities": {
              "transcription": true,
              "streaming": false,
              "duration": false,
              "segments": false,
              "language": false,
              "languageDetection": false,
              "wordTimestamps": false,
              "cleanTranscripts": false
            },
            "providerOptions": {
              "language": {
                "description": "Input audio language in ISO-639-1 format, or 'auto' to detect it.",
                "support": {
                  "condition": "Required: the model does not detect the language automatically."
                }
              },
              "temperature": {
                "description": "Sampling temperature, between zero and one.",
                "support": true
              },
              "transcriptMode": {
                "description": "Verbatim transcript, or a clean one without disfluencies.",
                "support": {
                  "condition": "Only 'verbatim' is supported."
                }
              }
            }
          }
        }
        """#
        #expect(try decodeJSONBody(JSONEncoder().encode(actual)) == decodeJSONBody(Data(expected.utf8)))
    }
}
