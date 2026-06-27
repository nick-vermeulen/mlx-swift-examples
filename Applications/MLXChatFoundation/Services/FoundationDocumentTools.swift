import Foundation

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable
struct DocumentSearchArguments {
    @Guide(description: "Keyword or phrase to search for")
    var query: String

    @Guide(description: "Maximum number of chunk matches to return", .range(1...8))
    var limit: Int
}

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
struct FoundationDocumentSearchTool: Tool {
    let documents: [IngestedDocument]
    let name = "document_search"
    let description = "Search imported local document chunks by keyword and metadata."

    func call(arguments: DocumentSearchArguments) async throws -> String {
        LocalDocumentTools.search(documents: documents, query: arguments.query, limit: arguments.limit)
    }
}

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
@Generable
struct DocumentExcerptArguments {
    @Guide(description: "Source location such as page 2 or rows 1-25")
    var location: String
}

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
struct FoundationDocumentExcerptTool: Tool {
    let documents: [IngestedDocument]
    let name = "document_excerpt"
    let description = "Return a local document excerpt by page, row range, or chunk location."

    func call(arguments: DocumentExcerptArguments) async throws -> String {
        LocalDocumentTools.excerpt(documents: documents, location: arguments.location)
    }
}
#endif
