import Foundation

struct AMLProject: Identifiable, Hashable {
    let id: UUID
    var name: String
    var sourceFolder: URL
    var importedAt: Date
    var documents: [IngestedDocument]
    var metadata: [String: String]
    var warnings: [String]

    var displaySummary: String {
        let warningText = warnings.isEmpty ? "No import warnings" : "\(warnings.count) warning(s)"
        return "\(documents.count) file(s) imported • \(warningText)"
    }
}

struct AMLTemplateContext: Hashable {
    var entityName: String = ""
    var entityType: String = "LEGAL_ENTITY"
    var existingProfile: String = ""
    var classification: String = ""
    var complianceJSON: String = ""
    var profileJSON: String = ""
    var companyNumber: String = ""
    var iban: String = ""
    var vaspName: String = ""

    func values(chunk: String, text: String, excerptContext: String, profileGuidance: AMLProfileGenerationGuidance?) -> [String: String] {
        [
            "entityName": entityName,
            "entityType": entityType,
            "existingProfile": existingProfile,
            "classification": classification,
            "chunk": chunk,
            "text": text,
            "complianceJSON": complianceJSON,
            "profileJSON": profileJSON,
            "excerptContext": excerptContext,
            "reportTemplate": profileGuidance?.reportTemplate ?? "",
            "uboRules": profileGuidance?.uboDeterminationRules ?? "",
            "fewShotExample": profileGuidance?.fewShotExample ?? "",
        ]
    }
}

struct AMLPromptGuidanceCatalog: Codable {
    struct Metadata: Codable {
        let currentVersion: String
        let description: String
    }

    struct Version: Codable {
        let version: String
        let file: String
        let lastUpdated: String
        let summary: String
    }

    let metadata: Metadata
    let versions: [Version]
}

struct AMLPromptGuidanceTemplate: Codable, Hashable {
    let systemInstructions: String
    let promptTemplate: String?
}

struct GuideAIReviewGuidance: Codable, Hashable {
    let systemInstructions: String
    let promptTemplate: String
    let whitelistedFieldPaths: [String]
}

struct AMLProfileGenerationGuidance: Codable, Hashable {
    let systemInstructions: String
    let promptTemplate: String
    let reportTemplate: String
    let uboDeterminationRules: String
    let fewShotExample: String
}

struct AMLPromptOptionProfile: Codable, Hashable {
    let sampling: String?
    let temperature: Double?
    let maxTokens: Int?
}

struct AMLPromptGuidanceConfig: Codable, Hashable {
    struct Metadata: Codable, Hashable {
        let version: String
        let lastUpdated: String
        let description: String
        let usageNotes: String
    }

    let metadata: Metadata
    let documentProcessingPerson: AMLPromptGuidanceTemplate
    let documentProcessingCorporate: AMLPromptGuidanceTemplate
    let documentClassification: AMLPromptGuidanceTemplate
    let documentVerification: AMLPromptGuidanceTemplate
    let relationshipExtraction: AMLPromptGuidanceTemplate
    let linkedInExtraction: AMLPromptGuidanceTemplate
    let guideAIReview: GuideAIReviewGuidance
    let amlProfileGeneration: AMLProfileGenerationGuidance?
    let invoiceExtraction: AMLPromptGuidanceTemplate
    let promptOptions: AMLPromptOptionProfile?
}

struct AMLPipelineDefaults: Codable, Hashable {
    struct Metadata: Codable, Hashable {
        let version: String
        let lastUpdated: String
        let description: String
    }

    struct Rules: Codable, Hashable {
        let ownershipThreshold: Double
        let pillarTwoRevenueThresholdEUR: Double
        let esrRelevantActivities: [String]
        let jerseyThreeTierEnabled: Bool
    }

    struct Chunking: Codable, Hashable {
        let targetTokensPerChunk: Int
        let overflowStrategy: String
    }

    let metadata: Metadata
    let documentOrder: [String]
    let enabledValidators: [String: Bool]
    let rules: Rules
    let chunking: Chunking
    let featureFlags: [String: Bool]
}

struct RegistryExtractionGuidance: Codable, Hashable {
    struct Global: Codable, Hashable {
        let schemaReference: String?
        let primaryTargetEntity: String?
        let appleIntelligenceSystemPromptTemplate: String?
        let globalMappingRules: [String: AMLFlexibleJSONValue]?
    }

    struct Entry: Codable, Hashable {
        let targetEntityType: String?
        let prioritySchemaFields: [String]?
        let registrySpecificPromptAddendum: String?
        let keyMappingHints: [String: String]?
        let knownVisibleSections: [String]?
    }

    struct Registry: Codable, Hashable {
        let isoCode: String
        let jurisdiction: String
        let name: String
        let tags: [String]
        let officialSite: String
        let searchUrl: String
        let apiAvailable: Bool
        let notes: String?
        let linkedRegulatorySource: String?
        let extractionGuidance: Entry?
    }

    struct RegulatorySource: Codable, Hashable {
        let sourceId: String?
        let sourceType: String?
        let isoCode: String?
        let jurisdiction: String?
        let name: String
        let tags: [String]
        let officialSite: String?
        let searchUrl: String?
        let apiAvailable: Bool?
        let notes: String?
        let extractionGuidance: Entry?
    }

    struct Metadata: Codable, Hashable {
        let version: String
        let lastUpdated: String
        let description: String
        let usageNotes: String
    }

    let metadata: Metadata
    let registries: [Registry]
    let extractionGuidance: Global?
    let regulatoryAndListedSources: [RegulatorySource]?
}

enum AMLFlexibleJSONValue: Codable, Hashable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case array([AMLFlexibleJSONValue])
    case object([String: AMLFlexibleJSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([AMLFlexibleJSONValue].self) {
            self = .array(value)
        } else {
            self = .object(try container.decode([String: AMLFlexibleJSONValue].self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        case .array(let value): try container.encode(value)
        case .object(let value): try container.encode(value)
        case .null: try container.encodeNil()
        }
    }
}
