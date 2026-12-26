import Foundation
import SwiftAIProvider
import SwiftAITransport
import Testing
@testable import SwiftAICohere

// Fixtures from @ai-sdk/cohere 4.0.97, revision 2c6308e770ace7cbce9d83e953e123571b5119ba.
func cohereFixture(_ name: String, ext: String = "json") throws -> Data {
    try Data(contentsOf: #require(Bundle.module.url(forResource: "cohere-" + name, withExtension: ext)))
}

private let transcribe2 = "cohere-transcribe-2.0"
private let legacy = "cohere-transcribe-03-2026"
private let audio = Data([1, 2, 3, 4])

private func transcribe(
    _ fixture: String, model: String = transcribe2, options: JSONValue = [:],
    timestamps: [TranscriptionTimestampGranularity]? = nil, mime: String = "audio/mpeg", data: Data = audio
) async throws -> (TranscriptionResult, String) {
    let bytes = try cohereFixture(fixture)
    let headers = ["content-type": "application/json", "x-debug-trace-id": "test-trace-id", "content-length": String(bytes.count)]
    let http = RecordingTransport(response: AIHTTPResponse(statusCode: 200, headers: headers, body: bytes))
    let provider = try AIProviders.cohere(configuration: .init(apiKey: "test-api-key",
        headers: ["Custom-Provider-Header": "provider-header-value"], transport: http))
    var instance = try #require(try provider.transcription(model) as? CohereTranscriptionModel)
    instance.now = { Date(timeIntervalSince1970: 0) }
    let result = try await instance.transcribe(.init(audio: data, mimeType: mime, providerOptions: ["cohere": options],
        headers: ["Custom-Request-Header": "request-header-value"], timestampGranularities: timestamps))
    let request = try #require(await http.requests().first)
    #expect(request.url.absoluteString == "https://api.cohere.com/v2/audio/transcriptions")
    #expect(request.method == "POST")
    #expect(request.headers["authorization"] == "Bearer test-api-key")
    #expect(request.headers["user-agent"]?.contains("ai-sdk-cohere/4.0.104") == true)
    #expect(request.headers["content-type"]?.hasPrefix("multipart/form-data; ") == true)
    let fields = Dictionary(uniqueKeysWithValues: request.headers.map { ($0.key.lowercased(), $0.value) })
    #expect(fields["custom-provider-header"] == "provider-header-value")
    #expect(fields["custom-request-header"] == "request-header-value")
    let body = try #require(request.body)
    #expect(body.range(of: audio) != nil)
    let form = String(decoding: body, as: UTF8.self)
    #expect(form.contains("name=\"model\"\r\n\r\n\(model)\r\n"))
    #expect(form.contains("filename=\"audio.\(mime == "audio/mpeg" ? "mp3" : "wav")\"\r\nContent-Type: \(mime)"))
    let raw = try decodeJSONBody(bytes)
    #expect(result.responseMetadata == AIResponseMetadata(timestamp: Date(timeIntervalSince1970: 0),
        modelID: model, headers: headers, body: raw))
    #expect(result.text == raw["text"]?.stringValue)
    #expect(result.segments.isEmpty)
    return (result, form)
}

@Test func cohereTranscribeWireAndUsage() async throws {
    let (result, body) = try await transcribe("transcription-verbose")
    #expect(body.contains("name=\"language\"\r\n\r\nauto"))
    #expect(body.contains("name=\"response_format\"\r\n\r\nverbose_json"))
    #expect(result.text == "Galileo was an American robotic space program that studied the planet Jupiter and its moons, as well as several other solar system bodies. Named after the Italian astronomer Galileo Galilei, the Galileo spacecraft consisted of an orbiter and an atmospheric entry probe. It was delivered into Earth orbit on October 18, 1989, by Space Shuttle Atlantis on the STS-34 mission, and arrived at Jupiter on December 7, 1995, after gravity assist flybys of Venus and Earth. And became the first spacecraft to orbit Jupiter.")
    #expect(result.durationInSeconds == 36.7125)
    #expect(result.words == nil)
    #expect(result.language == nil)
    #expect(result.warnings.isEmpty)
    let decoded = try #require(Data(base64Encoded: "AQIDBA=="))
    _ = try await transcribe("transcription-verbose", model: "cohere-transcribe-2.0-nano", mime: "audio/wav", data: decoded)
    let options: JSONValue = ["language": "en", "temperature": 0.2, "transcriptMode": "clean"]
    let (english, fields) = try await transcribe("transcription-language", options: options)
    #expect(english.language == "en")
    for (key, value) in [("language", "en"), ("temperature", "0.2"), ("transcript_mode", "clean"), ("response_format", "verbose_json")] {
        #expect(fields.contains("name=\"\(key)\"\r\n\r\n\(value)\r\n"))
    }
    let (_, multipart) = try await transcribe("transcription-word-timestamps", options: options, timestamps: [.word])
    let names = multipart.components(separatedBy: "form-data; name=\"").dropFirst().compactMap { $0.split(separator: "\"").first.map(String.init) }
    #expect(names == ["model", "language", "temperature", "transcript_mode", "response_format", "timestamp_granularities[]", "file"])
    _ = try await transcribe("transcription")
}

@Test func cohereWordTimestampGranularities() async throws {
    for model in [transcribe2, "custom-transcription-model"] {
        let (timed, fields) = try await transcribe("transcription-word-timestamps", model: model, timestamps: [.word])
        #expect(fields.contains("name=\"timestamp_granularities[]\"\r\n\r\nword"))
        #expect(fields.contains("name=\"response_format\"\r\n\r\nverbose_json"))
        #expect(timed.words?.count == 84)
        #expect(timed.durationInSeconds == 36.7125)
        #expect(timed.warnings.isEmpty)
        let words = try #require(timed.words)
        #expect(Array(words.prefix(3)) == [
            .init(text: "Galileo", startSecond: 0.16, endSecond: 0.72),
            .init(text: "was", startSecond: 0.72, endSecond: 0.88),
            .init(text: "an", startSecond: 0.88, endSecond: 0.96)
        ])
    }
    let (mixed, _) = try await transcribe("transcription-word-timestamps", timestamps: [.segment, .word])
    #expect(mixed.words?.count == 84)
    #expect(mixed.warnings == [.init(type: "unsupported", feature: "timestampGranularities",
        message: "Cohere transcription does not provide segment timestamps.")])
    let (empty, form) = try await transcribe("transcription-verbose", timestamps: [])
    #expect(!form.contains("timestamp_granularities[]"))
    #expect(empty.warnings.isEmpty)
}

@Test func cohereLegacyAndUnknownTranscription() async throws {
    let http = RecordingTransport(response: jsonResponse("{}"))
    let provider = try AIProviders.cohere(configuration: .init(apiKey: "test-api-key", transport: http))
    await #expect(throws: AIError.invalidArgument(argument: "providerOptions",
        message: "providerOptions.cohere.language is required for cohere-transcribe-03-2026, which does not detect the language of the audio.")) {
        _ = try await provider.transcription(legacy).transcribe(.init(audio: audio))
    }
    #expect(await http.requests().isEmpty)
    for model in [legacy, "custom-transcription-model"] {
        let options: JSONValue = model == legacy ? ["language": "en"] : [:]
        let (result, form) = try await transcribe("transcription", model: model, options: options)
        #expect(form.contains("name=\"language\"\r\n\r\n\(model == legacy ? "en" : "auto")"))
        #expect(!form.contains("response_format"))
        #expect(result.text.contains("Galileo was an American robotic space"))
        #expect(result.durationInSeconds == nil)
        #expect(result.language == nil)
        #expect(result.warnings.isEmpty)
    }
    let (result, form) = try await transcribe("transcription", model: legacy, options: ["language": "en"], timestamps: [.word])
    #expect(!form.contains("timestamp_granularities[]"))
    #expect(!form.contains("response_format"))
    #expect(result.warnings == [.init(type: "unsupported", feature: "timestampGranularities",
        message: "cohere-transcribe-03-2026 does not support word timestamps.")])
}

@Test func cohereTranscriptionError() async throws {
    let message = "invalid request: invalid value for 'file': unsupported file extension, supported file types are: flac, mp3, mpeg, mpga, ogg, wav (got: webm)"
    let raw: JSONValue = ["id": "9aae3b0e-5f82-465e-a1ba-3730088ab907", "message": .string(message)]
    let http = RecordingTransport(response: AIHTTPResponse(statusCode: 400, headers: [:], body: try encodeJSONBody(raw)))
    let p = try AIProviders.cohere(configuration: .init(apiKey: "test-api-key", transport: http))
    do {
        _ = try await p.transcription(transcribe2).transcribe(.init(audio: audio, mimeType: "audio/webm"))
        Issue.record("Expected Cohere error")
    } catch AIError.apiCall(let error) {
        #expect(error.statusCode == 400)
        #expect(error.message == message)
    }
}
