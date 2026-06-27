import Foundation

struct GenerationRequest {
    var assembly: PromptAssembly
    var template: PromptTemplate
    var question: String
    var documents: [IngestedDocument]
}

struct GenerationEvent {
    enum Kind {
        case replace
        case append
    }

    var text: String
    var kind: Kind
    var metrics: GenerationMetrics?
}

protocol GenerationProvider {
    var kind: ProviderKind { get }
    var displayName: String { get }
    var selectedModelName: String { get }
    var availabilityMessage: String { get }

    func generate(request: GenerationRequest) async throws -> AsyncThrowingStream<GenerationEvent, Error>
}
