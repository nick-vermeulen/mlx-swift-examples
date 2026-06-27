import Foundation

enum PromptCategory: String, CaseIterable, Identifiable {
    case summarize = "Summarize"
    case extract = "Extract"
    case classify = "Classify"
    case compare = "Compare"
    case questionAnswering = "Ask"
    case json = "Structured"
    case tools = "Tools"
    case aml = "AML"

    var id: String { rawValue }
}

enum ProviderKind: String, CaseIterable, Identifiable {
    case mlx = "MLX"
    case foundation = "Foundation"

    var id: String { rawValue }
}

enum ExpectedOutput: String, CaseIterable, Identifiable {
    case text = "Text"
    case documentSummary = "Document Summary"
    case csvInsightReport = "CSV Insight Report"
    case extractionResult = "Extraction Result"
    case classificationLabels = "Classification Labels"
    case actionItems = "Action Items"
    case amlGuideReview = "AML Guide Review"
    case amlProfileReport = "AML Profile Report"

    var id: String { rawValue }
}

struct PromptTemplate: Identifiable, Hashable {
    let id: String
    var title: String
    var category: PromptCategory
    var instructions: String
    var body: String
    var expectedOutput: ExpectedOutput
    var compatibleProviders: Set<ProviderKind>
    var requiresDocumentContext: Bool
    var maximumResponseTokens: Int
    var temperature: Double
    var evaluationRubric: String?
}

enum PromptCatalog {
    static var templates: [PromptTemplate] {
        baseTemplates + AMLGuidanceStore.shared.templates
    }

    static let baseTemplates: [PromptTemplate] = [
        PromptTemplate(
            id: "summarize-document",
            title: "Document Summary",
            category: .summarize,
            instructions: "You summarize local documents faithfully. Use only the supplied context and call out uncertainty.",
            body: "Summarize the selected document context. Include the core facts, notable numbers, and any extraction caveats.",
            expectedOutput: .documentSummary,
            compatibleProviders: [.mlx, .foundation],
            requiresDocumentContext: true,
            maximumResponseTokens: 700,
            temperature: 0.3,
            evaluationRubric: "Checks factual grounding, coverage of source caveats, and concise structure."
        ),
        PromptTemplate(
            id: "csv-insights",
            title: "CSV Insight Report",
            category: .extract,
            instructions: "You analyze CSV samples and column profiles. Distinguish observed facts from hypotheses.",
            body: "Create an insight report for the selected CSV context. Identify important columns, patterns, missing data, and follow-up questions.",
            expectedOutput: .csvInsightReport,
            compatibleProviders: [.mlx, .foundation],
            requiresDocumentContext: true,
            maximumResponseTokens: 900,
            temperature: 0.2,
            evaluationRubric: "Checks whether the model uses row samples and column profiles without inventing unseen values."
        ),
        PromptTemplate(
            id: "extract-actions",
            title: "Extract Action Items",
            category: .extract,
            instructions: "You extract concrete tasks from local context. Preserve owners, dates, and source locations when present.",
            body: "Extract action items from the selected context. If no owner or date is present, mark it as unspecified.",
            expectedOutput: .actionItems,
            compatibleProviders: [.mlx, .foundation],
            requiresDocumentContext: true,
            maximumResponseTokens: 650,
            temperature: 0.1,
            evaluationRubric: "Checks precision, source traceability, and no invented owners."
        ),
        PromptTemplate(
            id: "classify-context",
            title: "Classify Selected Context",
            category: .classify,
            instructions: "You classify document excerpts into a small set of useful business labels.",
            body: "Classify each selected chunk as one or more of: financial, legal, product, operations, customer, engineering, risk, other. Explain each label briefly.",
            expectedOutput: .classificationLabels,
            compatibleProviders: [.mlx, .foundation],
            requiresDocumentContext: true,
            maximumResponseTokens: 500,
            temperature: 0.0,
            evaluationRubric: "Checks stable labels and source-grounded rationales."
        ),
        PromptTemplate(
            id: "compare-excerpts",
            title: "Compare Excerpts",
            category: .compare,
            instructions: "You compare excerpts and identify differences, contradictions, and common themes.",
            body: "Compare the selected chunks. Highlight agreements, conflicts, missing information, and the most useful next prompt.",
            expectedOutput: .text,
            compatibleProviders: [.mlx, .foundation],
            requiresDocumentContext: true,
            maximumResponseTokens: 700,
            temperature: 0.25,
            evaluationRubric: "Checks whether all selected chunks are considered."
        ),
        PromptTemplate(
            id: "ask-context",
            title: "Ask Over Context",
            category: .questionAnswering,
            instructions: "You answer questions using only the selected local context. Cite chunk locations inline.",
            body: "Answer this question using the selected context:\n\n{{question}}",
            expectedOutput: .text,
            compatibleProviders: [.mlx, .foundation],
            requiresDocumentContext: true,
            maximumResponseTokens: 700,
            temperature: 0.2,
            evaluationRubric: "Checks answer relevance and chunk-location citations."
        ),
        PromptTemplate(
            id: "structured-json",
            title: "Structured Local Brief",
            category: .json,
            instructions: "You produce a structured local brief. Keep values short and source-grounded.",
            body: "Create a structured brief with keys: title, summary, keyFacts, risks, openQuestions, sourceLocations.",
            expectedOutput: .extractionResult,
            compatibleProviders: [.mlx, .foundation],
            requiresDocumentContext: true,
            maximumResponseTokens: 800,
            temperature: 0.15,
            evaluationRubric: "Checks parseable structure and source-grounding."
        ),
        PromptTemplate(
            id: "tool-search",
            title: "Tool Search Demo",
            category: .tools,
            instructions: "You can use local document tools conceptually. Ask for exact excerpts when helpful.",
            body: "Use local document search behavior to find the most relevant chunks for this question, then answer from those chunks:\n\n{{question}}",
            expectedOutput: .text,
            compatibleProviders: [.mlx, .foundation],
            requiresDocumentContext: false,
            maximumResponseTokens: 700,
            temperature: 0.25,
            evaluationRubric: "Checks whether tool results improve context selection."
        ),
    ]
}
