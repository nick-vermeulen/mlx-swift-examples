import Foundation

struct DocumentChunker {
    var targetWordCount: Int

    init(targetWordCount: Int = 1_350) {
        self.targetWordCount = targetWordCount
    }

    func chunks(
        for text: String,
        documentID: UUID,
        documentName: String,
        kind: DocumentKind,
        title: String,
        locationPrefix: String
    ) -> [DocumentChunk] {
        let words = text.split { $0.isWhitespace }.map(String.init)
        guard !words.isEmpty else { return [] }

        var result: [DocumentChunk] = []
        var start = 0
        var index = 1

        while start < words.count {
            let end = min(start + targetWordCount, words.count)
            let chunkText = words[start..<end].joined(separator: " ")
            let location = words.count <= targetWordCount
                ? locationPrefix
                : "\(locationPrefix), chunk \(index)"
            result.append(
                DocumentChunk(
                    id: "\(documentID.uuidString)-\(locationPrefix)-\(index)",
                    documentID: documentID,
                    documentName: documentName,
                    kind: kind,
                    title: title,
                    location: location,
                    text: chunkText,
                    estimatedTokens: TokenEstimator.estimate(chunkText),
                    isIncluded: result.count < 4
                )
            )
            start = end
            index += 1
        }

        return result
    }
}
