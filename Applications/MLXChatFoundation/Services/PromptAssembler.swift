import Foundation

struct PromptAssembler {
    func assemble(
        template: PromptTemplate,
        question: String,
        documents: [IngestedDocument],
        provider: ProviderKind,
        amlContext: AMLTemplateContext? = nil
    ) -> PromptAssembly {
        let amlContext = template.category == .aml ? amlContext : nil
        let tokenLimit = provider == .foundation ? 3_400 : 12_000
        let selectedChunks = documents
            .flatMap(\.chunks)
            .filter(\.isIncluded)

        var warnings: [String] = documents.flatMap(\.warnings)
        var contextBlocks: [String] = []
        var usedChunks: [DocumentChunk] = []
        var tokenTotal = TokenEstimator.estimate(template.instructions + template.body + question)

        for document in documents {
            let summaryBlock = """
            Source summary: \(document.displayName)
            \(document.summary)
            """
            let summaryTokens = TokenEstimator.estimate(summaryBlock)
            if tokenTotal + summaryTokens < tokenLimit {
                contextBlocks.append(summaryBlock)
                tokenTotal += summaryTokens
            }
        }

        for chunk in selectedChunks {
            let block = """
            Source: \(chunk.documentName)
            Location: \(chunk.location)
            \(chunk.text)
            """
            let blockTokens = TokenEstimator.estimate(block)
            if tokenTotal + blockTokens <= tokenLimit {
                contextBlocks.append(block)
                usedChunks.append(chunk)
                tokenTotal += blockTokens
            } else {
                warnings.append("Omitted \(chunk.documentName) \(chunk.location) because it would exceed the \(provider.rawValue) context budget.")
            }
        }

        if template.requiresDocumentContext && usedChunks.isEmpty {
            warnings.append("This template expects document context, but no chunks are selected within budget.")
        }

        if provider == .foundation && tokenTotal > 3_000 {
            warnings.append("Foundation Models context is close to the documented 4,096-token session limit.")
        }

        let excerptContext = contextBlocks.isEmpty ? "No document context selected." : contextBlocks.joined(separator: "\n\n---\n\n")
        let selectedText = selectedChunks.map(\.text).joined(separator: "\n\n---\n\n")
        let amlGuidance = AMLGuidanceStore.shared
        let renderer = AMLTemplateRenderer()
        let resolvedInstructions = amlContext.map {
            renderer.render(
                template.instructions,
                values: $0.values(
                    chunk: selectedText,
                    text: selectedText,
                    excerptContext: excerptContext,
                    profileGuidance: amlGuidance.config?.amlProfileGeneration
                )
            )
        } ?? template.instructions

        let resolvedBody: String
        if template.id == "aml-registry-openkycaml-extraction",
           let amlContext,
           let guidance = amlGuidance.registryGuidance,
           let registry = amlGuidance.defaultRegistry {
            resolvedBody = RegistryExtractionPromptBuilder().buildPrompt(
                pageText: selectedText.isEmpty ? excerptContext : selectedText,
                registry: registry,
                source: amlGuidance.defaultLinkedSource,
                guidance: guidance,
                context: amlContext
            )
        } else if let amlContext {
            resolvedBody = renderer.render(
                template.body,
                values: amlContext.values(
                    chunk: selectedText,
                    text: selectedText,
                    excerptContext: excerptContext,
                    profileGuidance: amlGuidance.config?.amlProfileGeneration
                )
            )
        } else {
            resolvedBody = template.body.replacingOccurrences(
                of: "{{question}}",
                with: question.isEmpty ? "What are the most important findings?" : question
            )
        }

        let prompt = """
        Task:
        \(resolvedBody)

        Local context:
        \(excerptContext)

        Output target: \(template.expectedOutput.rawValue)
        """

        return PromptAssembly(
            instructions: resolvedInstructions,
            prompt: prompt,
            selectedChunks: usedChunks,
            estimatedTokens: tokenTotal,
            warnings: warnings
        )
    }
}
