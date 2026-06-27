import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable(description: "Grounded summary of an ingested local document")
struct FoundationDocumentSummary {
    @Guide(description: "Short title for the summary")
    var title: String

    @Guide(description: "Three to five sentence summary")
    var summary: String

    @Guide(description: "Important source-grounded facts", .maximumCount(8))
    var keyFacts: [String]

    @Guide(description: "Warnings, caveats, or missing information", .maximumCount(5))
    var caveats: [String]
}

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable(description: "CSV insight report")
struct FoundationCSVInsightReport {
    var overview: String

    @Guide(description: "Important column observations", .maximumCount(8))
    var columnFindings: [String]

    @Guide(description: "Potential data quality issues", .maximumCount(8))
    var dataQualityIssues: [String]

    @Guide(description: "Useful follow-up questions", .maximumCount(5))
    var followUpQuestions: [String]
}

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable(description: "Extracted action item")
struct FoundationActionItem {
    var task: String
    var owner: String
    var dueDate: String
    var sourceLocation: String
}

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable(description: "Action items extracted from document context")
struct FoundationActionItems {
    @Guide(description: "Extracted tasks", .maximumCount(12))
    var items: [FoundationActionItem]
}

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable(description: "Classification labels for selected context")
struct FoundationClassificationLabels {
    @Guide(description: "Labels with short explanations", .maximumCount(12))
    var labels: [String]
}

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable(description: "AML field proposal")
struct FoundationAMLFieldProposal {
    @Guide(description: "Whitelisted field path to update")
    var path: String

    @Guide(description: "Proposed value as a short string")
    var proposedValue: String

    @Guide(description: "Source-grounded rationale")
    var rationale: String

    @Guide(description: "Source excerpt or location that supports the proposal")
    var evidence: String
}

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable(description: "Conservative AML guide review result")
struct FoundationAMLGuideReview {
    var overallRisk: String
    var summary: String

    @Guide(description: "Concrete concerns or follow-up actions", .maximumCount(10))
    var concernsAndActions: [String]

    @Guide(description: "High-confidence whitelisted field proposals", .maximumCount(12))
    var fieldProposals: [FoundationAMLFieldProposal]
}

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable(description: "AML profile and human-readable report envelope")
struct FoundationAMLProfileReport {
    var overallRiskRating: String
    var executiveSummary: String
    var humanReadableReport: String

    @Guide(description: "OpenKYCAML field updates or profile facts", .maximumCount(16))
    var fieldUpdates: [String]

    @Guide(description: "Missing evidence or unresolved review gaps", .maximumCount(12))
    var evidenceGaps: [String]
}
#endif
