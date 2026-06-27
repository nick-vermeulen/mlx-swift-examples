import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

final class FoundationModelsProvider: GenerationProvider {
    var kind: ProviderKind { .foundation }
    var displayName: String { "Apple Foundation Models" }
    var selectedModelName: String { "SystemLanguageModel.default" }

    var availabilityMessage: String {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return "Available"
            case .unavailable(.deviceNotEligible):
                return "Unavailable: this device is not eligible for Apple Intelligence."
            case .unavailable(.appleIntelligenceNotEnabled):
                return "Unavailable: Apple Intelligence is not enabled."
            case .unavailable(.modelNotReady):
                return "Unavailable: the system model is not ready."
            @unknown default:
                return "Unavailable: unknown Foundation Models availability."
            }
        }
        return "Foundation Models requires iOS/macOS/visionOS 26 or newer."
        #else
        return "FoundationModels framework is not available in this SDK."
        #endif
    }

    func generate(request: GenerationRequest) async throws -> AsyncThrowingStream<GenerationEvent, Error> {
        #if canImport(FoundationModels)
        guard #available(iOS 26.0, macOS 26.0, visionOS 26.0, *) else {
            throw ProviderError.unavailable(availabilityMessage)
        }

        guard SystemLanguageModel.default.isAvailable else {
            throw ProviderError.unavailable(availabilityMessage)
        }

        let options = GenerationOptions(
            temperature: request.template.temperature,
            maximumResponseTokens: request.template.maximumResponseTokens
        )
        let tools: [any Tool] = [
            FoundationDocumentSearchTool(documents: request.documents),
            FoundationDocumentExcerptTool(documents: request.documents),
        ]
        let session = LanguageModelSession(
            model: .default,
            tools: tools,
            instructions: request.assembly.instructions
        )
        let prompt = request.assembly.prompt
        let promptTokens = request.assembly.estimatedTokens
        let start = Date()

        return AsyncThrowingStream { continuation in
            Task {
                do {
                    switch request.template.expectedOutput {
                    case .documentSummary:
                        let response = try await session.respond(
                            to: prompt,
                            generating: FoundationDocumentSummary.self,
                            options: options
                        )
                        continuation.yield(replaceEvent(response.content.generatedContent.jsonString, promptTokens: promptTokens, start: start))
                    case .csvInsightReport:
                        let response = try await session.respond(
                            to: prompt,
                            generating: FoundationCSVInsightReport.self,
                            options: options
                        )
                        continuation.yield(replaceEvent(response.content.generatedContent.jsonString, promptTokens: promptTokens, start: start))
                    case .actionItems:
                        let response = try await session.respond(
                            to: prompt,
                            generating: FoundationActionItems.self,
                            options: options
                        )
                        continuation.yield(replaceEvent(response.content.generatedContent.jsonString, promptTokens: promptTokens, start: start))
                    case .classificationLabels:
                        let response = try await session.respond(
                            to: prompt,
                            generating: FoundationClassificationLabels.self,
                            options: options
                        )
                        continuation.yield(replaceEvent(response.content.generatedContent.jsonString, promptTokens: promptTokens, start: start))
                    case .amlGuideReview:
                        let response = try await session.respond(
                            to: prompt,
                            generating: FoundationAMLGuideReview.self,
                            options: options
                        )
                        continuation.yield(replaceEvent(response.content.generatedContent.jsonString, promptTokens: promptTokens, start: start))
                    case .amlProfileReport:
                        let response = try await session.respond(
                            to: prompt,
                            generating: FoundationAMLProfileReport.self,
                            options: options
                        )
                        continuation.yield(replaceEvent(response.content.generatedContent.jsonString, promptTokens: promptTokens, start: start))
                    default:
                        let stream = session.streamResponse(to: prompt, options: options)
                        var previous = ""
                        for try await snapshot in stream {
                            let text = snapshot.content
                            if text.hasPrefix(previous) {
                                let delta = String(text.dropFirst(previous.count))
                                continuation.yield(GenerationEvent(text: delta, kind: .append, metrics: nil))
                            } else {
                                continuation.yield(GenerationEvent(text: text, kind: .replace, metrics: nil))
                            }
                            previous = text
                        }
                        continuation.yield(replaceEvent(previous, promptTokens: promptTokens, start: start))
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
        #else
        throw ProviderError.unavailable(availabilityMessage)
        #endif
    }

    enum ProviderError: LocalizedError {
        case unavailable(String)

        var errorDescription: String? {
            switch self {
            case .unavailable(let message):
                message
            }
        }
    }

    private func replaceEvent(
        _ text: String,
        promptTokens: Int,
        start: Date
    ) -> GenerationEvent {
        let seconds = Date().timeIntervalSince(start)
        let outputTokens = TokenEstimator.estimate(text)
        return GenerationEvent(
            text: text,
            kind: .replace,
            metrics: GenerationMetrics(
                promptTokens: promptTokens,
                outputTokens: outputTokens,
                totalSeconds: seconds,
                tokensPerSecond: seconds > 0 ? Double(outputTokens) / seconds : 0,
                timeToFirstToken: nil
            )
        )
    }
}
