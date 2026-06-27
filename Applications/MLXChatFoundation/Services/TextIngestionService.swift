import Foundation

struct TextIngestionService {
    func ingest(url: URL) throws -> IngestedDocument {
        let data = try Data(contentsOf: url)
        guard let content = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .utf16)
            ?? String(data: data, encoding: .isoLatin1)
        else {
            throw CocoaError(.fileReadCorruptFile)
        }

        let documentID = UUID()
        let fileName = url.lastPathComponent
        let kind: DocumentKind = url.pathExtension.lowercased() == "json" ? .text : .text
        let title = title(for: url)
        let chunks = DocumentChunker(targetWordCount: 900).chunks(
            for: content,
            documentID: documentID,
            documentName: fileName,
            kind: kind,
            title: title,
            locationPrefix: "text"
        )

        return IngestedDocument(
            id: documentID,
            sourceURL: url,
            displayName: fileName,
            kind: kind,
            importedAt: .now,
            metadata: [
                "Characters": "\(content.count)",
                "Extension": url.pathExtension.lowercased(),
            ],
            sections: [
                DocumentSection(
                    id: UUID(),
                    title: title,
                    location: "text",
                    text: content,
                    chunks: chunks
                )
            ],
            columnProfiles: [],
            warnings: content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? ["Text file is empty."] : []
        )
    }

    private func title(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "json":
            return "JSON content"
        case "md", "markdown":
            return "Markdown content"
        default:
            return "Text content"
        }
    }
}
