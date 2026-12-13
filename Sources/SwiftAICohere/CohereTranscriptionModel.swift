import Foundation
import SwiftAIProvider
import SwiftAITransport
import SwiftAIProviderUtilities

/// Cohere's synchronous Transcribe endpoint. Word timings are independent of segments.
public struct CohereTranscriptionModel: TranscriptionModel {
    public let providerID = "cohere.transcription"
    public let modelID: String
    let http: AIProviderHTTPClient
    var now: @Sendable () -> Date = { Date() }

    public init(modelID: String, http: AIProviderHTTPClient) {
        self.modelID = modelID
        self.http = http
    }

    public func transcribe(_ request: AudioTranscriptionRequest) async throws -> TranscriptionResult {
        let timestamp = now()
        let options = request.providerOptions["cohere"] ?? .null
        guard options == .null || options.objectValue != nil,
              options["language"] == nil || options["language"]?.stringValue != nil,
              options["temperature"] == nil || (0...1).contains(options["temperature"]?.doubleValue ?? -1),
              options["transcriptMode"] == nil || ["clean", "verbatim"].contains(options["transcriptMode"]?.stringValue ?? "") else {
            throw AIError.invalidArgument(argument: "providerOptions", message: "Invalid Cohere transcription options.")
        }
        let capabilities = cohereModelCapabilities(modelID)?.endpoints["transcription"]?.capabilities
        let detects = capabilities?["languageDetection"] != false
        guard let language = options["language"]?.stringValue ?? request.language ?? (detects ? "auto" : nil) else {
            throw AIError.invalidArgument(argument: "providerOptions",
                message: "providerOptions.cohere.language is required for \(modelID), which does not detect the language of the audio.")
        }
        var warnings: [AIWarning] = []
        if request.timestampGranularities?.contains(.segment) == true {
            warnings.append(.init(type: "unsupported", feature: "timestampGranularities",
                message: "Cohere transcription does not provide segment timestamps."))
        }
        let wantsWords = request.timestampGranularities?.contains(.word) == true
        let wordsEnabled = wantsWords && capabilities?["wordTimestamps"] != false
        if wantsWords && !wordsEnabled {
            warnings.append(.init(type: "unsupported", feature: "timestampGranularities",
                message: "\(modelID) does not support word timestamps."))
        }
        var form = MultipartFormData()
        form.appendField(name: "model", value: modelID)
        form.appendField(name: "language", value: language)
        if let value = options["temperature"], let number = jsonScalarString(value) {
            form.appendField(name: "temperature", value: number)
        }
        if let mode = options["transcriptMode"]?.stringValue { form.appendField(name: "transcript_mode", value: mode) }
        if wordsEnabled || capabilities?["duration"] == true {
            form.appendField(name: "response_format", value: "verbose_json")
        }
        if wordsEnabled { form.appendField(name: "timestamp_granularities[]", value: "word") }
        // Cohere rejects fields after the file.
        form.appendFile(name: "file", fileName: "audio.\(mediaTypeToExtension(request.mimeType))",
            mimeType: request.mimeType, data: request.audio)
        let call = try http.rawRequest(path: "/audio/transcriptions", modelID: modelID, body: form.finalize(),
            contentType: "multipart/form-data; boundary=\(form.boundary)", headers: request.headers, abortSignal: request.abortSignal)
        let response = try await http.transport.send(call)
        guard (200..<300).contains(response.statusCode) else {
            var error = AIAPICallError(provider: providerID, url: call.url.absoluteString, statusCode: response.statusCode,
                responseHeaders: response.headers, responseBody: response.bodyText)
            error.message = (try? response.jsonValue())?["message"]?.stringValue
            throw AIError.apiCall(error)
        }
        struct Payload: Decodable {
            struct Word: Decodable {
                let word: String
                let start, end: Double
            }
            let text: String
            let duration: Double?
            let language: String?
            let words: [Word]?
        }
        guard let value = try? JSONDecoder().decode(Payload.self, from: response.body) else {
            throw AIError.invalidResponse(provider: providerID, message: "Invalid Cohere transcription response.")
        }
        let raw = try response.jsonValue()
        let words = value.words?.map { TranscriptionSegment(text: $0.word, startSecond: $0.start, endSecond: $0.end) }
        return TranscriptionResult(
            text: value.text, rawValue: raw, language: value.language == "auto" ? nil : value.language,
            durationInSeconds: value.duration, warnings: warnings,
            responseMetadata: .init(timestamp: timestamp, modelID: modelID, headers: response.headers, body: raw),
            words: words?.isEmpty == false ? words : nil
        )
    }
}
