import Foundation

final class AMLGuidanceStore {
    static let shared = AMLGuidanceStore()

    private(set) var catalog: AMLPromptGuidanceCatalog?
    private(set) var config: AMLPromptGuidanceConfig?
    private(set) var registryGuidance: RegistryExtractionGuidance?
    private(set) var pipelineDefaults: AMLPipelineDefaults?
    private let decoder = JSONDecoder()

    init(resourceRoot: URL? = nil) {
        load(resourceRoot: resourceRoot)
    }

    func load(resourceRoot: URL? = nil) {
        catalog = decode(AMLPromptGuidanceCatalog.self, named: "AI-Guidance-Catalog", resourceRoot: resourceRoot)
        config = decode(AMLPromptGuidanceConfig.self, named: "AI-Guidance-V1_0", resourceRoot: resourceRoot)
        registryGuidance = decode(RegistryExtractionGuidance.self, named: "V1.6", resourceRoot: resourceRoot)
        pipelineDefaults = decode(AMLPipelineDefaults.self, named: "Pipeline-Config-Default", resourceRoot: resourceRoot)
    }

    var templates: [PromptTemplate] {
        guard let config else { return fallbackTemplates }
        let profile = config.amlProfileGeneration
        let temperature = config.promptOptions?.temperature ?? 0.0
        let maxTokens = config.promptOptions?.maxTokens ?? 900

        return [
            template(
                id: "aml-source-of-wealth-person",
                title: "AML Source of Wealth Person",
                guidance: config.documentProcessingPerson,
                bodyFallback: "",
                expectedOutput: .extractionResult,
                temperature: temperature,
                maxTokens: maxTokens
            ),
            template(
                id: "aml-corporate-document-processing",
                title: "AML Corporate Document Processing",
                guidance: config.documentProcessingCorporate,
                bodyFallback: "",
                expectedOutput: .extractionResult,
                temperature: temperature,
                maxTokens: maxTokens
            ),
            template(
                id: "aml-document-classification",
                title: "AML Document Classification",
                guidance: config.documentClassification,
                bodyFallback: "",
                expectedOutput: .classificationLabels,
                temperature: 0.0,
                maxTokens: 700
            ),
            template(
                id: "aml-document-verification",
                title: "AML Document Verification",
                guidance: config.documentVerification,
                bodyFallback: "",
                expectedOutput: .extractionResult,
                temperature: temperature,
                maxTokens: maxTokens
            ),
            template(
                id: "aml-relationship-extraction",
                title: "AML Relationship Extraction",
                guidance: config.relationshipExtraction,
                bodyFallback: "",
                expectedOutput: .extractionResult,
                temperature: temperature,
                maxTokens: maxTokens
            ),
            template(
                id: "aml-linkedin-extraction",
                title: "AML LinkedIn Extraction",
                guidance: config.linkedInExtraction,
                bodyFallback: "",
                expectedOutput: .extractionResult,
                temperature: temperature,
                maxTokens: maxTokens
            ),
            PromptTemplate(
                id: "aml-guide-ai-review",
                title: "AML Guide AI Review",
                category: .aml,
                instructions: config.guideAIReview.systemInstructions,
                body: config.guideAIReview.promptTemplate + "\n\nWhitelisted paths:\n" + config.guideAIReview.whitelistedFieldPaths.joined(separator: "\n"),
                expectedOutput: .amlGuideReview,
                compatibleProviders: [.mlx, .foundation],
                requiresDocumentContext: true,
                maximumResponseTokens: 1_200,
                temperature: 0.0,
                evaluationRubric: "Checks conservative proposals, source-grounded rationales, and whitelist compliance."
            ),
            PromptTemplate(
                id: "aml-profile-generation",
                title: "AML Profile Generation",
                category: .aml,
                instructions: profile?.systemInstructions ?? "Generate an AML/KYC profile draft from supplied context.",
                body: profile?.promptTemplate ?? "Generate an AML/KYC profile draft for {{entityName}} using {{excerptContext}}.",
                expectedOutput: .amlProfileReport,
                compatibleProviders: [.mlx, .foundation],
                requiresDocumentContext: true,
                maximumResponseTokens: 1_600,
                temperature: 0.0,
                evaluationRubric: "Checks OpenKYCAML alignment, UBO terminology, missing-evidence handling, and report completeness."
            ),
            template(
                id: "aml-invoice-extraction",
                title: "AML Invoice Extraction",
                guidance: config.invoiceExtraction,
                bodyFallback: "",
                expectedOutput: .extractionResult,
                temperature: temperature,
                maxTokens: maxTokens
            ),
            PromptTemplate(
                id: "aml-registry-openkycaml-extraction",
                title: "Registry/OpenKYCAML Extraction",
                category: .aml,
                instructions: registryGuidance?.extractionGuidance?.appleIntelligenceSystemPromptTemplate
                    ?? "You are an expert KYB/KYC extractor. Return one valid JSON object only.",
                body: "Build a registry extraction prompt from the active project context and selected registry guidance.",
                expectedOutput: .extractionResult,
                compatibleProviders: [.mlx, .foundation],
                requiresDocumentContext: true,
                maximumResponseTokens: 1_200,
                temperature: 0.0,
                evaluationRubric: "Checks OpenKYCAML field alignment, registry addenda, and JSON-only constraints."
            ),
        ]
    }

    var defaultRegistry: RegistryExtractionGuidance.Registry? {
        registryGuidance?.registries.first
    }

    var defaultLinkedSource: RegistryExtractionGuidance.RegulatorySource? {
        guard let linked = defaultRegistry?.linkedRegulatorySource else { return nil }
        return registryGuidance?.regulatoryAndListedSources?.first { $0.sourceId == linked }
    }

    var fallbackTemplates: [PromptTemplate] {
        [
            PromptTemplate(
                id: "aml-document-classification",
                title: "AML Document Classification",
                category: .aml,
                instructions: "You classify documents for a KYC/AML compliance system.",
                body: "Classify this KYC/AML document using OpenKYCAML document type codes and extract a concise summary: {{text}}",
                expectedOutput: .classificationLabels,
                compatibleProviders: [.mlx, .foundation],
                requiresDocumentContext: true,
                maximumResponseTokens: 700,
                temperature: 0.0,
                evaluationRubric: nil
            )
        ]
    }

    private func template(
        id: String,
        title: String,
        guidance: AMLPromptGuidanceTemplate,
        bodyFallback: String,
        expectedOutput: ExpectedOutput,
        temperature: Double,
        maxTokens: Int
    ) -> PromptTemplate {
        PromptTemplate(
            id: id,
            title: title,
            category: .aml,
            instructions: guidance.systemInstructions,
            body: guidance.promptTemplate ?? bodyFallback,
            expectedOutput: expectedOutput,
            compatibleProviders: [.mlx, .foundation],
            requiresDocumentContext: true,
            maximumResponseTokens: maxTokens,
            temperature: temperature,
            evaluationRubric: "Checks source grounding, conservative extraction, and AML/KYC schema alignment."
        )
    }

    private func decode<T: Decodable>(_ type: T.Type, named name: String, resourceRoot: URL?) -> T? {
        if let resourceRoot {
            let url = resourceRoot.appendingPathComponent("\(name).json")
            if let data = try? Data(contentsOf: url) {
                return try? decoder.decode(T.self, from: data)
            }
        }

        for bundle in [Bundle.main, Bundle(for: BundleMarker.self)] {
            if let url = bundle.url(forResource: name, withExtension: "json", subdirectory: "AML")
                ?? bundle.url(forResource: name, withExtension: "json", subdirectory: "Resources/AML")
                ?? bundle.url(forResource: name, withExtension: "json"),
               let data = try? Data(contentsOf: url) {
                return try? decoder.decode(T.self, from: data)
            }
        }

        let sourceTreeURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources/AML/\(name).json")
        if let data = try? Data(contentsOf: sourceTreeURL) {
            return try? decoder.decode(T.self, from: data)
        }

        return nil
    }
}

private final class BundleMarker {}
