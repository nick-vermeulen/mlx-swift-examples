import Foundation

enum DocumentKind: String, CaseIterable, Identifiable {
    case csv = "CSV"
    case pdf = "PDF"
    case text = "Text"

    var id: String { rawValue }
}

struct IngestedDocument: Identifiable, Hashable {
    let id: UUID
    var sourceURL: URL
    var displayName: String
    var kind: DocumentKind
    var importedAt: Date
    var metadata: [String: String]
    var sections: [DocumentSection]
    var columnProfiles: [CSVColumnProfile]
    var warnings: [String]

    var chunks: [DocumentChunk] {
        sections.flatMap(\.chunks)
    }

    var estimatedTokens: Int {
        chunks.reduce(0) { $0 + $1.estimatedTokens }
    }

    var summary: String {
        var lines = [
            "\(displayName) (\(kind.rawValue))",
            "\(sections.count) section(s), \(chunks.count) chunk(s), about \(estimatedTokens) tokens",
        ]

        if !columnProfiles.isEmpty {
            let profileText = columnProfiles
                .prefix(8)
                .map { "\($0.name): \($0.nonEmptyCount)/\($0.totalCount) populated" }
                .joined(separator: "; ")
            lines.append("Columns: \(profileText)")
        }

        if !warnings.isEmpty {
            lines.append("Warnings: \(warnings.joined(separator: "; "))")
        }

        return lines.joined(separator: "\n")
    }
}

struct DocumentSection: Identifiable, Hashable {
    let id: UUID
    var title: String
    var location: String
    var text: String
    var chunks: [DocumentChunk]
}

struct DocumentChunk: Identifiable, Hashable {
    let id: String
    var documentID: UUID
    var documentName: String
    var kind: DocumentKind
    var title: String
    var location: String
    var text: String
    var estimatedTokens: Int
    var isIncluded: Bool

    var excerpt: String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 240 else { return trimmed }
        return String(trimmed.prefix(240)) + "..."
    }
}

struct CSVColumnProfile: Identifiable, Hashable {
    var id: String { name }
    var name: String
    var totalCount: Int
    var nonEmptyCount: Int
    var emptyCount: Int
    var uniqueSampleValues: [String]
    var inferredKind: String
}

struct PromptAssembly: Hashable {
    var instructions: String
    var prompt: String
    var selectedChunks: [DocumentChunk]
    var estimatedTokens: Int
    var warnings: [String]

    var fullText: String {
        [instructions, prompt]
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: "\n\n")
    }
}

enum TokenEstimator {
    static func estimate(_ text: String) -> Int {
        max(1, Int(ceil(Double(text.count) / 3.7)))
    }
}
