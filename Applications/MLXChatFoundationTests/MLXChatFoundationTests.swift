import XCTest
@testable import MLXChatFoundation

final class MLXChatFoundationTests: XCTestCase {
    private var amlResourceRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("MLXChatFoundation/Resources/AML")
            .standardizedFileURL
    }

    func testCSVParserHandlesQuotedCommasAndNewlines() {
        let parser = CSVIngestionService()
        let parsed = parser.parse("Name,Notes\nAlice,\"hello, world\"\nBob,\"line one\nline two\"\n")

        XCTAssertEqual(parsed.rows[0], ["Name", "Notes"])
        XCTAssertEqual(parsed.rows[1], ["Alice", "hello, world"])
        XCTAssertEqual(parsed.rows[2], ["Bob", "line one\nline two"])
        XCTAssertTrue(parsed.warnings.isEmpty)
    }

    func testChunkerCreatesDeterministicIncludedChunks() {
        let documentID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let text = (1...12).map { "word\($0)" }.joined(separator: " ")
        let chunks = DocumentChunker(targetWordCount: 5).chunks(
            for: text,
            documentID: documentID,
            documentName: "sample.txt",
            kind: .text,
            title: "Sample",
            locationPrefix: "page 1"
        )

        XCTAssertEqual(chunks.map(\.location), ["page 1, chunk 1", "page 1, chunk 2", "page 1, chunk 3"])
        XCTAssertEqual(chunks[0].id, "00000000-0000-0000-0000-000000000001-page 1-1")
        XCTAssertTrue(chunks.allSatisfy(\.isIncluded))
    }

    func testPromptAssemblerOmitsChunksBeyondFoundationBudget() {
        let documentID = UUID(uuidString: "00000000-0000-0000-0000-000000000002")!
        let longText = String(repeating: "important context ", count: 2_000)
        let chunks = [
            DocumentChunk(
                id: "first",
                documentID: documentID,
                documentName: "large.pdf",
                kind: .pdf,
                title: "Page 1",
                location: "page 1",
                text: longText,
                estimatedTokens: TokenEstimator.estimate(longText),
                isIncluded: true
            ),
            DocumentChunk(
                id: "second",
                documentID: documentID,
                documentName: "large.pdf",
                kind: .pdf,
                title: "Page 2",
                location: "page 2",
                text: longText,
                estimatedTokens: TokenEstimator.estimate(longText),
                isIncluded: true
            ),
        ]
        let document = IngestedDocument(
            id: documentID,
            sourceURL: URL(fileURLWithPath: "/tmp/large.pdf"),
            displayName: "large.pdf",
            kind: .pdf,
            importedAt: .now,
            metadata: [:],
            sections: [
                DocumentSection(
                    id: UUID(),
                    title: "Pages",
                    location: "pages 1-2",
                    text: longText,
                    chunks: chunks
                )
            ],
            columnProfiles: [],
            warnings: []
        )

        let assembly = PromptAssembler().assemble(
            template: PromptCatalog.templates[0],
            question: "Summarize this.",
            documents: [document],
            provider: .foundation
        )

        XCTAssertLessThanOrEqual(assembly.selectedChunks.count, 1)
        XCTAssertTrue(assembly.warnings.contains { $0.contains("exceed the Foundation context budget") })
    }

    func testLocalDocumentSearchRanksMatchingChunks() {
        let documentID = UUID(uuidString: "00000000-0000-0000-0000-000000000003")!
        let document = IngestedDocument(
            id: documentID,
            sourceURL: URL(fileURLWithPath: "/tmp/report.csv"),
            displayName: "report.csv",
            kind: .csv,
            importedAt: .now,
            metadata: [:],
            sections: [
                DocumentSection(
                    id: UUID(),
                    title: "Rows",
                    location: "rows 1-2",
                    text: "",
                    chunks: [
                        DocumentChunk(
                            id: "a",
                            documentID: documentID,
                            documentName: "report.csv",
                            kind: .csv,
                            title: "Rows",
                            location: "rows 1-1",
                            text: "revenue increased in Europe",
                            estimatedTokens: 10,
                            isIncluded: true
                        ),
                        DocumentChunk(
                            id: "b",
                            documentID: documentID,
                            documentName: "report.csv",
                            kind: .csv,
                            title: "Rows",
                            location: "rows 2-2",
                            text: "support tickets decreased",
                            estimatedTokens: 10,
                            isIncluded: true
                        ),
                    ]
                )
            ],
            columnProfiles: [],
            warnings: []
        )

        let result = LocalDocumentTools.search(documents: [document], query: "revenue Europe", limit: 1)

        XCTAssertTrue(result.contains("rows 1-1"))
        XCTAssertFalse(result.contains("rows 2-2"))
    }

    @MainActor
    func testWorkbenchImportsMultipleIndividualDocumentsAndSelectsLast() throws {
        let root = try makeTemporaryDirectory(named: "IndividualDocuments")
        let markdownURL = root.appendingPathComponent("profile.md")
        let jsonURL = root.appendingPathComponent("compliance.json")
        try "# Profile\n\nImportant onboarding notes.".write(to: markdownURL, atomically: true, encoding: .utf8)
        try #"{"risk":"low","status":"reviewed"}"#.write(to: jsonURL, atomically: true, encoding: .utf8)

        let viewModel = WorkbenchViewModel()
        viewModel.ingest(.success([markdownURL, jsonURL]))

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.documents.map(\.displayName), ["profile.md", "compliance.json"])
        XCTAssertEqual(viewModel.selectedDocument?.displayName, "compliance.json")
    }

    func testDocumentIngestionSupportsMarkdownAndJSONFiles() throws {
        let root = try makeTemporaryDirectory(named: "SupportedTextDocuments")
        let markdownURL = root.appendingPathComponent("notes.markdown")
        let jsonURL = root.appendingPathComponent("case.json")
        try "## Notes\nCustomer supplied registry details.".write(to: markdownURL, atomically: true, encoding: .utf8)
        try #"{"companyNumber":"12345"}"#.write(to: jsonURL, atomically: true, encoding: .utf8)

        let ingestion = DocumentIngestionService()
        let markdownDocument = try ingestion.ingest(url: markdownURL)
        let jsonDocument = try ingestion.ingest(url: jsonURL)

        XCTAssertEqual(markdownDocument.kind, .text)
        XCTAssertEqual(markdownDocument.metadata["Extension"], "markdown")
        XCTAssertEqual(markdownDocument.sections.first?.title, "Markdown content")
        XCTAssertEqual(jsonDocument.kind, .text)
        XCTAssertEqual(jsonDocument.metadata["Extension"], "json")
        XCTAssertEqual(jsonDocument.sections.first?.title, "JSON content")
    }

    func testAMLGudianceStoreDecodesSourceFixtures() {
        let store = AMLGuidanceStore(resourceRoot: amlResourceRoot)

        XCTAssertEqual(store.catalog?.metadata.currentVersion, "1.0")
        XCTAssertEqual(store.config?.metadata.version, "1.0")
        XCTAssertEqual(store.registryGuidance?.metadata.version, "1.6")
        XCTAssertEqual(store.pipelineDefaults?.documentOrder.first, "CERTIFICATE_OF_INCORPORATION")
        XCTAssertTrue(store.templates.contains { $0.id == "aml-profile-generation" })
    }

    func testAMLTemplateRendererReplacesKnownPlaceholdersAndMarksMissingValues() {
        let rendered = AMLTemplateRenderer().render(
            "Entity {{entityName}} type {{entityType}} text {{text}} profile {{profileJSON}}",
            values: [
                "entityName": "Acme Ltd",
                "entityType": "LEGAL_ENTITY",
                "text": "Certificate of incorporation",
            ]
        )

        XCTAssertTrue(rendered.contains("Acme Ltd"))
        XCTAssertTrue(rendered.contains("LEGAL_ENTITY"))
        XCTAssertTrue(rendered.contains("Certificate of incorporation"))
        XCTAssertTrue(rendered.contains("[Missing profileJSON]"))
    }

    func testRegistryExtractionPromptIncludesSourceRulesAndContext() throws {
        let store = AMLGuidanceStore(resourceRoot: amlResourceRoot)
        let guidance = try XCTUnwrap(store.registryGuidance)
        let registry = try XCTUnwrap(guidance.registries.first(where: { $0.isoCode == "GG" }) ?? guidance.registries.first)
        var context = AMLTemplateContext()
        context.companyNumber = "12345"
        context.iban = "GB82WEST12345698765432"
        context.vaspName = "Example VASP"

        let prompt = RegistryExtractionPromptBuilder().buildPrompt(
            pageText: "Registry page text",
            registry: registry,
            source: nil,
            guidance: guidance,
            context: context
        )

        XCTAssertTrue(prompt.contains("OpenKYCAML"))
        XCTAssertTrue(prompt.contains("Company number is available: 12345"))
        XCTAssertTrue(prompt.contains("IBAN context"))
        XCTAssertTrue(prompt.contains("Example VASP"))
        XCTAssertTrue(prompt.contains("Return JSON only"))
        XCTAssertTrue(prompt.contains(registry.name))
        XCTAssertTrue(prompt.contains("Registry page text"))
    }

    func testAMLProjectFolderImportGroupsSupportedFilesAndWarnsForUnsupportedFiles() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("AMLProject-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try "Compliance JSON".write(to: root.appendingPathComponent("compliance.json"), atomically: true, encoding: .utf8)
        try "Profile text".write(to: root.appendingPathComponent("profile.md"), atomically: true, encoding: .utf8)
        try "Ignored".write(to: root.appendingPathComponent("image.png"), atomically: true, encoding: .utf8)

        let project = try AMLProjectIngestionService().ingest(folderURL: root)

        XCTAssertEqual(project.documents.count, 2)
        XCTAssertTrue(project.metadata["Detected compliance"]?.contains("compliance.json") == true)
        XCTAssertTrue(project.metadata["Detected profile"]?.contains("profile.md") == true)
        XCTAssertTrue(project.warnings.contains { $0.contains("Skipped 1 unsupported") })
    }

    func testPromptAssemblerKeepsNonAMLTemplateQuestionReplacement() {
        let assembly = PromptAssembler().assemble(
            template: PromptCatalog.baseTemplates.first { $0.id == "ask-context" }!,
            question: "What changed?",
            documents: [],
            provider: .mlx,
            amlContext: AMLTemplateContext(entityName: "Should Not Render")
        )

        XCTAssertTrue(assembly.fullText.contains("What changed?"))
        XCTAssertFalse(assembly.fullText.contains("Should Not Render"))
    }

    private func makeTemporaryDirectory(named prefix: String) throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }
}
