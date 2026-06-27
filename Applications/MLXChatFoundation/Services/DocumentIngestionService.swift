import Foundation
import UniformTypeIdentifiers

struct DocumentIngestionService {
    private let csv = CSVIngestionService()
    private let pdf = PDFIngestionService()
    private let text = TextIngestionService()

    static let supportedExtensions: Set<String> = ["csv", "pdf", "txt", "text", "md", "markdown", "json"]

    func ingest(url: URL) throws -> IngestedDocument {
        let access = url.startAccessingSecurityScopedResource()
        defer {
            if access {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let type = UTType(filenameExtension: url.pathExtension.lowercased())
        let pathExtension = url.pathExtension.lowercased()
        if type == .commaSeparatedText || pathExtension == "csv" {
            return try csv.ingest(url: url)
        }
        if type == .pdf || pathExtension == "pdf" {
            return try pdf.ingest(url: url)
        }
        if Self.supportedExtensions.contains(pathExtension) {
            return try text.ingest(url: url)
        }

        throw CocoaError(.fileReadUnsupportedScheme)
    }
}
