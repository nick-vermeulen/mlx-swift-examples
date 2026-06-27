import Foundation
import Observation

@Observable
@MainActor
final class WorkbenchViewModel {
    var documents: [IngestedDocument] = []
    var selectedDocumentID: UUID?
    var selectedTemplate: PromptTemplate = PromptCatalog.templates[0]
    var selectedProvider: ProviderKind = .mlx
    var selectedMLXModel: LMModel = MLXProvider.availableModels.first!
    var question: String = "What are the most important findings?"
    var output: String = ""
    var runHistory: [RunRecord] = []
    var errorMessage: String?
    var isGenerating = false
    var metrics: GenerationMetrics?
    var amlProjects: [AMLProject] = []
    var selectedAMLProjectID: UUID?
    var amlContext = AMLTemplateContext()

    private let ingestion = DocumentIngestionService()
    private let amlProjectIngestion = AMLProjectIngestionService()
    private let assembler = PromptAssembler()
    private let mlxProvider = MLXProvider()
    private let foundationProvider = FoundationModelsProvider()
    private var generateTask: Task<Void, Never>?

    var selectedDocument: IngestedDocument? {
        get {
            documents.first { $0.id == selectedDocumentID } ?? documents.first
        }
        set {
            selectedDocumentID = newValue?.id
        }
    }

    var selectedAMLProject: AMLProject? {
        get {
            amlProjects.first { $0.id == selectedAMLProjectID } ?? amlProjects.first
        }
        set {
            selectedAMLProjectID = newValue?.id
        }
    }

    var currentProviderMessage: String {
        provider.availabilityMessage
    }

    var promptPreview: PromptAssembly {
        assembler.assemble(
            template: selectedTemplate,
            question: question,
            documents: documents,
            provider: selectedProvider,
            amlContext: selectedTemplate.category == .aml ? amlContext : nil
        )
    }

    var compatibleTemplates: [PromptTemplate] {
        PromptCatalog.templates.filter {
            $0.compatibleProviders.contains(selectedProvider)
        }
    }

    func ingest(_ result: Result<[URL], any Error>) {
        do {
            let urls = try result.get()
            for url in urls {
                let document = try ingestion.ingest(url: url)
                documents.append(document)
                selectedDocumentID = document.id
            }
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func ingestAMLProject(_ result: Result<[URL], any Error>) {
        do {
            guard let url = try result.get().first else { return }
            let project = try amlProjectIngestion.ingest(folderURL: url)
            amlProjects.insert(project, at: 0)
            selectedAMLProjectID = project.id
            documents.append(contentsOf: project.documents)
            selectedDocumentID = project.documents.first?.id ?? selectedDocumentID
            prefillAMLContext(from: project)
            errorMessage = project.warnings.first
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func toggleChunk(_ chunkID: String) {
        for documentIndex in documents.indices {
            for sectionIndex in documents[documentIndex].sections.indices {
                for chunkIndex in documents[documentIndex].sections[sectionIndex].chunks.indices {
                    if documents[documentIndex].sections[sectionIndex].chunks[chunkIndex].id == chunkID {
                        documents[documentIndex].sections[sectionIndex].chunks[chunkIndex].isIncluded.toggle()
                        return
                    }
                }
            }
        }
    }

    func selectAllChunks(in documentID: UUID, included: Bool) {
        guard let documentIndex = documents.firstIndex(where: { $0.id == documentID }) else { return }
        for sectionIndex in documents[documentIndex].sections.indices {
            for chunkIndex in documents[documentIndex].sections[sectionIndex].chunks.indices {
                documents[documentIndex].sections[sectionIndex].chunks[chunkIndex].isIncluded = included
            }
        }
    }

    func generate() {
        guard !isGenerating else {
            cancel()
            return
        }

        output = ""
        errorMessage = nil
        metrics = nil
        isGenerating = true

        let assembly = promptPreview
        let request = GenerationRequest(
            assembly: assembly,
            template: selectedTemplate,
            question: question,
            documents: documents
        )
        let provider = provider
        let providerKind = selectedProvider
        let modelName = provider.selectedModelName
        let templateTitle = selectedTemplate.title

        generateTask = Task { [weak self] in
            guard let self else { return }
            do {
                let stream = try await provider.generate(request: request)
                for try await event in stream {
                    if Task.isCancelled { return }
                    switch event.kind {
                    case .replace:
                        self.output = event.text
                    case .append:
                        self.output += event.text
                    }
                    if let metrics = event.metrics {
                        self.metrics = metrics
                    }
                }

                self.runHistory.insert(
                    RunRecord(
                        id: UUID(),
                        startedAt: .now,
                        provider: providerKind,
                        modelName: modelName,
                        templateTitle: templateTitle,
                        promptPreview: assembly.fullText,
                        output: self.output,
                        selectedChunkLocations: assembly.selectedChunks.map { "\($0.documentName) \($0.location)" },
                        metrics: self.metrics,
                        error: nil
                    ),
                    at: 0
                )
            } catch {
                self.errorMessage = error.localizedDescription
                self.runHistory.insert(
                    RunRecord(
                        id: UUID(),
                        startedAt: .now,
                        provider: providerKind,
                        modelName: modelName,
                        templateTitle: templateTitle,
                        promptPreview: assembly.fullText,
                        output: self.output,
                        selectedChunkLocations: assembly.selectedChunks.map { "\($0.documentName) \($0.location)" },
                        metrics: self.metrics,
                        error: error.localizedDescription
                    ),
                    at: 0
                )
            }

            self.isGenerating = false
            self.generateTask = nil
        }
    }

    func cancel() {
        generateTask?.cancel()
        generateTask = nil
        isGenerating = false
        output += output.isEmpty ? "[Cancelled]" : "\n[Cancelled]"
    }

    private var provider: GenerationProvider {
        switch selectedProvider {
        case .mlx:
            mlxProvider.selectedModel = selectedMLXModel
            return mlxProvider
        case .foundation:
            return foundationProvider
        }
    }

    private func prefillAMLContext(from project: AMLProject) {
        if amlContext.entityName.isEmpty {
            amlContext.entityName = project.name.replacingOccurrences(of: "_", with: " ")
        }

        if amlContext.complianceJSON.isEmpty,
           let compliance = project.documents.first(where: { $0.displayName.localizedCaseInsensitiveContains("compliance") }) {
            amlContext.complianceJSON = compliance.sections.first?.text ?? ""
        }

        if amlContext.profileJSON.isEmpty,
           let profile = project.documents.first(where: { $0.displayName.localizedCaseInsensitiveContains("profile") }) {
            amlContext.profileJSON = profile.sections.first?.text ?? ""
        }

        if amlContext.classification.isEmpty,
           let document = project.documents.first {
            amlContext.classification = document.sourceURL.deletingPathExtension().lastPathComponent
        }
    }
}
