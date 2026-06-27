import Foundation

enum LocalDocumentTools {
    static func search(documents: [IngestedDocument], query: String, limit: Int = 5) -> String {
        let terms = query
            .lowercased()
            .split { !$0.isLetter && !$0.isNumber }
            .map(String.init)
        guard !terms.isEmpty else { return "No query terms supplied." }

        let allChunks = documents.flatMap(\.chunks)
        let scored: [(chunk: DocumentChunk, score: Int)] = allChunks.map { chunk in
            let searchable = "\(chunk.documentName) \(chunk.title) \(chunk.location) \(chunk.text)"
                .lowercased()
            let score = terms.reduce(0) { partial, term in
                partial + (searchable.contains(term) ? 1 : 0)
            }
            return (chunk, score)
        }

        let matches = scored
            .filter { $0.score > 0 }
            .sorted { lhs, rhs in
                lhs.score == rhs.score
                    ? lhs.chunk.location < rhs.chunk.location
                    : lhs.score > rhs.score
            }
            .prefix(limit)

        guard !matches.isEmpty else { return "No local document chunks matched '\(query)'." }

        return matches.map { chunk, score in
            "[\(chunk.documentName), \(chunk.location), score \(score)]\n\(chunk.excerpt)"
        }.joined(separator: "\n\n")
    }

    static func excerpt(documents: [IngestedDocument], location: String) -> String {
        let normalized = location.lowercased()
        guard let chunk = documents
            .flatMap(\.chunks)
            .first(where: { $0.location.lowercased().contains(normalized) || normalized.contains($0.location.lowercased()) })
        else {
            return "No excerpt found for location '\(location)'."
        }
        return "[\(chunk.documentName), \(chunk.location)]\n\(chunk.text)"
    }

    static func csvColumnProfile(documents: [IngestedDocument], documentID: UUID) -> String {
        guard let document = documents.first(where: { $0.id == documentID }) else {
            return "Document not found."
        }
        guard !document.columnProfiles.isEmpty else {
            return "\(document.displayName) has no CSV column profile."
        }
        return document.columnProfiles.map { profile in
            "\(profile.name): \(profile.inferredKind), \(profile.nonEmptyCount)/\(profile.totalCount) populated, samples \(profile.uniqueSampleValues.joined(separator: " | "))"
        }.joined(separator: "\n")
    }
}
