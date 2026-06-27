import Foundation

struct GenerationMetrics: Hashable {
    var promptTokens: Int
    var outputTokens: Int
    var totalSeconds: TimeInterval
    var tokensPerSecond: Double
    var timeToFirstToken: TimeInterval?
}

struct RunRecord: Identifiable, Hashable {
    let id: UUID
    var startedAt: Date
    var provider: ProviderKind
    var modelName: String
    var templateTitle: String
    var promptPreview: String
    var output: String
    var selectedChunkLocations: [String]
    var metrics: GenerationMetrics?
    var error: String?
}
