import SwiftUI
import UniformTypeIdentifiers

struct WorkbenchView: View {
    private enum ImportMode {
        case documents
        case amlProject

        var allowedContentTypes: [UTType] {
            switch self {
            case .documents:
                Self.supportedDocumentContentTypes
            case .amlProject:
                [.folder]
            }
        }

        var allowsMultipleSelection: Bool {
            switch self {
            case .documents:
                true
            case .amlProject:
                false
            }
        }

        private static let supportedDocumentContentTypes: [UTType] = [
            .commaSeparatedText,
            .pdf,
            .plainText,
            .text,
            .json,
            UTType(filenameExtension: "md") ?? .text,
            UTType(filenameExtension: "markdown") ?? .text,
        ]
    }

    @Bindable var viewModel: WorkbenchViewModel
    @State private var importMode: ImportMode?
    @State private var showsInspector = true

    private var isImporterPresented: Binding<Bool> {
        Binding(
            get: { importMode != nil },
            set: { _ in }
        )
    }

    var body: some View {
        NavigationSplitView {
            SidebarView(viewModel: viewModel)
                .navigationTitle("Workbench")
        } detail: {
            OutputView(viewModel: viewModel)
                .navigationTitle(viewModel.selectedTemplate.title)
        }
        .inspector(isPresented: $showsInspector) {
            InspectorView(viewModel: viewModel)
                .navigationTitle("Inspector")
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    importMode = .documents
                } label: {
                    Label("Import Files", systemImage: "doc.badge.plus")
                }

                Button {
                    importMode = .amlProject
                } label: {
                    Label("Import AML Project", systemImage: "folder.badge.plus")
                }

                Button {
                    showsInspector.toggle()
                } label: {
                    Label("Inspector", systemImage: "sidebar.right")
                }

                Button {
                    viewModel.generate()
                } label: {
                    Label(
                        viewModel.isGenerating ? "Stop" : "Run",
                        systemImage: viewModel.isGenerating ? "stop.fill" : "play.fill"
                    )
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .fileImporter(
            isPresented: isImporterPresented,
            allowedContentTypes: importMode?.allowedContentTypes ?? ImportMode.documents.allowedContentTypes,
            allowsMultipleSelection: importMode?.allowsMultipleSelection ?? true
        ) { result in
            switch importMode {
            case .documents:
                viewModel.ingest(result)
            case .amlProject:
                viewModel.ingestAMLProject(result)
            case nil:
                break
            }
            importMode = nil
        }
    }
}

private struct SidebarView: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        List {
            Section("Documents") {
                if viewModel.documents.isEmpty {
                    EmptySidebarRow(
                        title: "No Documents",
                        message: "Use the toolbar to import CSV, PDF, text, or JSON files."
                    )
                } else {
                    ForEach(viewModel.documents) { document in
                        SidebarSelectionButton(
                            isSelected: viewModel.selectedDocument?.id == document.id
                        ) {
                            viewModel.selectedDocument = document
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(document.displayName)
                                    .font(.headline)
                                Text("\(document.kind.rawValue) • \(document.chunks.count) chunk(s)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section("Templates") {
                ForEach(viewModel.compatibleTemplates) { template in
                    SidebarSelectionButton(
                        isSelected: viewModel.selectedTemplate.id == template.id
                    ) {
                        viewModel.selectedTemplate = template
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(template.title)
                            Text(template.category.rawValue)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }

            if !viewModel.amlProjects.isEmpty {
                Section("AML Projects") {
                    ForEach(viewModel.amlProjects) { project in
                        SidebarSelectionButton(
                            isSelected: viewModel.selectedAMLProject?.id == project.id
                        ) {
                            viewModel.selectedAMLProject = project
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(project.name)
                                    .font(.headline)
                                Text(project.displaySummary)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            Section("Recent Runs") {
                if viewModel.runHistory.isEmpty {
                    EmptySidebarRow(
                        title: "No Runs",
                        message: "Run a template to record provider, output, and metrics."
                    )
                } else {
                    ForEach(viewModel.runHistory.prefix(8)) { record in
                        RunHistoryRow(record: record)
                    }
                }
            }
        }
    }
}

private struct OutputView: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                TextField("Ask a question over the selected context", text: $viewModel.question, axis: .vertical)
                    .textFieldStyle(.roundedBorder)

                HStack(spacing: 12) {
                    Button {
                        viewModel.generate()
                    } label: {
                        Label(
                            viewModel.isGenerating ? "Stop" : "Run",
                            systemImage: viewModel.isGenerating ? "stop.fill" : "play.fill"
                        )
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)

                    Text(viewModel.selectedProvider.rawValue)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let metrics = viewModel.metrics {
                        Text("\(metrics.outputTokens) output tokens")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text("\(metrics.tokensPerSecond, specifier: "%.1f") tok/s")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()
                }

                if let error = viewModel.errorMessage {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .padding()

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    OutputHeader(viewModel: viewModel)

                    Text(viewModel.output.isEmpty ? "Run a prompt to see local model output here." : viewModel.output)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .font(.body.monospaced())
                        .foregroundStyle(viewModel.output.isEmpty ? .secondary : .primary)
                }
                .padding()
            }
        }
    }
}

private struct InspectorView: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        let assembly = viewModel.promptPreview

        List {
            Section("Run Configuration") {
                Picker("Provider", selection: $viewModel.selectedProvider) {
                    ForEach(ProviderKind.allCases) { provider in
                        Text(provider.rawValue).tag(provider)
                    }
                }
                .pickerStyle(.segmented)

                if viewModel.selectedProvider == .mlx {
                    Picker("MLX Model", selection: $viewModel.selectedMLXModel) {
                        ForEach(MLXProvider.availableModels) { model in
                            Text(model.displayName).tag(model)
                        }
                    }
                }

                Text(viewModel.currentProviderMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                LabeledContent("Prompt Tokens", value: "~\(assembly.estimatedTokens)")

                if !assembly.warnings.isEmpty {
                    ForEach(assembly.warnings, id: \.self) { warning in
                        Label(warning, systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
            }

            if viewModel.selectedTemplate.category == .aml {
                AMLContextSection(viewModel: viewModel)
            }

            Section("Selected Context") {
                if let document = viewModel.selectedDocument {
                    HStack {
                        Button("Include All") {
                            viewModel.selectAllChunks(in: document.id, included: true)
                        }
                        Button("Clear") {
                            viewModel.selectAllChunks(in: document.id, included: false)
                        }
                    }

                    ForEach(document.sections) { section in
                        ForEach(section.chunks) { chunk in
                            Toggle(isOn: Binding(
                                get: { chunk.isIncluded },
                                set: { _ in viewModel.toggleChunk(chunk.id) }
                            )) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(chunk.location)
                                        .font(.headline)
                                    Text(chunk.excerpt)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(4)
                                    Text("~\(chunk.estimatedTokens) tokens")
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                            .toggleStyle(.checkbox)
                        }
                    }
                } else {
                    ContentUnavailableView(
                        "No Context",
                        systemImage: "doc.text.magnifyingglass",
                        description: Text("Import a document to select chunks for the prompt.")
                    )
                        .foregroundStyle(.secondary)
                }
            }

            Section("Prompt Preview") {
                Text(assembly.fullText)
                    .font(.caption.monospaced())
                    .textSelection(.enabled)
            }
        }
    }
}

private struct AMLContextSection: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        Section("AML Context") {
            if let project = viewModel.selectedAMLProject {
                VStack(alignment: .leading, spacing: 4) {
                    Text(project.name)
                        .font(.headline)
                    Text(project.sourceFolder.path)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    if !project.warnings.isEmpty {
                        ForEach(project.warnings, id: \.self) { warning in
                            Label(warning, systemImage: "exclamationmark.triangle")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                }
            } else {
                Text("Import an AML project folder to prefill context.")
                    .foregroundStyle(.secondary)
            }

            TextField("Entity name", text: $viewModel.amlContext.entityName)
            TextField("Entity type", text: $viewModel.amlContext.entityType)
            TextField("Classification", text: $viewModel.amlContext.classification)
            TextField("Company number", text: $viewModel.amlContext.companyNumber)
            TextField("IBAN", text: $viewModel.amlContext.iban)
            TextField("VASP name", text: $viewModel.amlContext.vaspName)

            VStack(alignment: .leading, spacing: 6) {
                Text("Compliance JSON")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextEditor(text: $viewModel.amlContext.complianceJSON)
                    .font(.caption.monospaced())
                    .frame(minHeight: 80)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("AI Profile JSON")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                TextEditor(text: $viewModel.amlContext.profileJSON)
                    .font(.caption.monospaced())
                    .frame(minHeight: 80)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Template Variables")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(AMLTemplateRenderer.placeholders.map { "{{\($0)}}" }.joined(separator: " "))
                    .font(.caption2.monospaced())
                    .textSelection(.enabled)
            }
        }
    }
}

private struct OutputHeader: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Output")
                .font(.headline)
            HStack(spacing: 8) {
                Text(viewModel.selectedTemplate.expectedOutput.rawValue)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let document = viewModel.selectedDocument {
                    Text(document.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }
}

private struct RunHistoryRow: View {
    let record: RunRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(record.templateTitle)
                    .font(.headline)
                    .lineLimit(1)
                Spacer()
                Text(record.provider.rawValue)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(record.startedAt.formatted(date: .abbreviated, time: .shortened))
                .font(.caption)
                .foregroundStyle(.secondary)
            if let error = record.error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .lineLimit(2)
            } else {
                Text(record.output)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }
}

private struct SidebarSelectionButton<Label: View>: View {
    var isSelected: Bool
    var action: () -> Void
    @ViewBuilder var label: () -> Label

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                label()
                Spacer()
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct EmptySidebarRow: View {
    var title: String
    var message: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.secondary)
            Text(message)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

#Preview {
    WorkbenchView(viewModel: WorkbenchViewModel())
}
