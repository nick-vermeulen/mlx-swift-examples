import SwiftUI
import UniformTypeIdentifiers

struct WorkbenchView: View {
    @Bindable var viewModel: WorkbenchViewModel
    @State private var isImporting = false
    @State private var isImportingAMLProject = false

    var body: some View {
        NavigationSplitView {
            SidebarView(
                viewModel: viewModel,
                isImporting: $isImporting,
                isImportingAMLProject: $isImportingAMLProject
            )
                .navigationTitle("MLXChatFoundation")
        } content: {
            OutputView(viewModel: viewModel)
                .navigationTitle(viewModel.selectedTemplate.title)
        } detail: {
            InspectorView(viewModel: viewModel)
                .navigationTitle("Prompt")
        }
        .fileImporter(
            isPresented: $isImporting,
            allowedContentTypes: [.commaSeparatedText, .pdf, .plainText, .text, .json],
            allowsMultipleSelection: true,
            onCompletion: viewModel.ingest
        )
        .fileImporter(
            isPresented: $isImportingAMLProject,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false,
            onCompletion: viewModel.ingestAMLProject
        )
    }
}

private struct SidebarView: View {
    @Bindable var viewModel: WorkbenchViewModel
    @Binding var isImporting: Bool
    @Binding var isImportingAMLProject: Bool

    var body: some View {
        List {
            Section("Provider") {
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
            }

            Section("Documents") {
                Button {
                    isImporting = true
                } label: {
                    Label("Import Files", systemImage: "doc.badge.plus")
                }

                Button {
                    isImportingAMLProject = true
                } label: {
                    Label("Import AML Project", systemImage: "folder.badge.plus")
                }

                ForEach(viewModel.documents) { document in
                    Button {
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

            Section("Prompt Catalog") {
                ForEach(viewModel.compatibleTemplates) { template in
                    Button {
                        viewModel.selectedTemplate = template
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(template.title)
                                Text(template.category.rawValue)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if viewModel.selectedTemplate.id == template.id {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            }

            if !viewModel.amlProjects.isEmpty {
                Section("AML Projects") {
                    ForEach(viewModel.amlProjects) { project in
                        Button {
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
        }
    }
}

private struct OutputView: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                TextField("Ask a question over the selected context", text: $viewModel.question, axis: .vertical)
                    .textFieldStyle(.roundedBorder)

                HStack {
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

                    if let metrics = viewModel.metrics {
                        Text("\(metrics.outputTokens) output tokens • \(metrics.tokensPerSecond, specifier: "%.1f") tok/s")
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
                Text(viewModel.output.isEmpty ? "Run a prompt to see local model output here." : viewModel.output)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .font(.body.monospaced())
                    .padding()
            }

            Divider()

            RunHistoryView(records: viewModel.runHistory)
                .frame(minHeight: 140, maxHeight: 220)
        }
    }
}

private struct InspectorView: View {
    @Bindable var viewModel: WorkbenchViewModel

    var body: some View {
        let assembly = viewModel.promptPreview

        List {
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
                            Button {
                                viewModel.toggleChunk(chunk.id)
                            } label: {
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: chunk.isIncluded ? "checkmark.square.fill" : "square")
                                        .foregroundStyle(chunk.isIncluded ? .blue : .secondary)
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
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    Text("Import a CSV or PDF to select context chunks.")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Prompt Preview") {
                Text("~\(assembly.estimatedTokens) prompt tokens")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if !assembly.warnings.isEmpty {
                    ForEach(assembly.warnings, id: \.self) { warning in
                        Label(warning, systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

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

private struct RunHistoryView: View {
    let records: [RunRecord]

    var body: some View {
        List(records) { record in
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(record.templateTitle)
                        .font(.headline)
                    Spacer()
                    Text(record.provider.rawValue)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(record.startedAt.formatted(date: .abbreviated, time: .standard))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let error = record.error {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                } else {
                    Text(record.output)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
        }
    }
}

#Preview {
    WorkbenchView(viewModel: WorkbenchViewModel())
}
