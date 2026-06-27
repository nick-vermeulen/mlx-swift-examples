import Foundation
import PDFKit

struct PDFIngestionService {
    func ingest(url: URL) throws -> IngestedDocument {
        guard let pdf = PDFDocument(url: url) else {
            throw CocoaError(.fileReadCorruptFile)
        }

        let documentID = UUID()
        let fileName = url.lastPathComponent
        let chunker = DocumentChunker(targetWordCount: 1_000)
        var sections: [DocumentSection] = []
        var warnings: [String] = []

        for pageIndex in 0..<pdf.pageCount {
            guard let page = pdf.page(at: pageIndex) else { continue }
            let pageNumber = pageIndex + 1
            let text = page.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            if text.isEmpty {
                warnings.append("Page \(pageNumber) has no extractable text and may be scanned or image-only.")
            }

            let chunks = chunker.chunks(
                for: text,
                documentID: documentID,
                documentName: fileName,
                kind: .pdf,
                title: "Page \(pageNumber)",
                locationPrefix: "page \(pageNumber)"
            )

            sections.append(
                DocumentSection(
                    id: UUID(),
                    title: "Page \(pageNumber)",
                    location: "page \(pageNumber)",
                    text: text,
                    chunks: chunks
                )
            )
        }

        return IngestedDocument(
            id: documentID,
            sourceURL: url,
            displayName: fileName,
            kind: .pdf,
            importedAt: .now,
            metadata: metadata(from: pdf),
            sections: sections,
            columnProfiles: [],
            warnings: warnings
        )
    }

    private func metadata(from pdf: PDFDocument) -> [String: String] {
        var result: [String: String] = ["Pages": "\(pdf.pageCount)"]
        if let attributes = pdf.documentAttributes {
            for key in [
                PDFDocumentAttribute.titleAttribute,
                PDFDocumentAttribute.authorAttribute,
                PDFDocumentAttribute.subjectAttribute,
                PDFDocumentAttribute.creatorAttribute,
            ] {
                if let value = attributes[key] as? String, !value.isEmpty {
                    result[key.rawValue] = value
                }
            }
        }
        return result
    }
}
