import Foundation
import HuggingFace
import MLX
import MLXHuggingFace
import MLXLLM
import MLXLMCommon
import MLXVLM
import Tokenizers

final class MLXProvider: GenerationProvider {
    static let availableModels: [LMModel] = [
        LMModel(name: "llama3.2:1b", configuration: LLMRegistry.llama3_2_1B_4bit, type: .llm),
        LMModel(name: "qwen2.5:1.5b", configuration: LLMRegistry.qwen2_5_1_5b, type: .llm),
        LMModel(name: "smolLM:135m", configuration: LLMRegistry.smolLM_135M_4bit, type: .llm),
        LMModel(name: "qwen3:0.6b", configuration: LLMRegistry.qwen3_0_6b_4bit, type: .llm),
        LMModel(name: "qwen3:1.7b", configuration: LLMRegistry.qwen3_1_7b_4bit, type: .llm),
        LMModel(name: "qwen3:4b", configuration: LLMRegistry.qwen3_4b_4bit, type: .llm),
        LMModel(name: "qwen3:8b", configuration: LLMRegistry.qwen3_8b_4bit, type: .llm),
        LMModel(name: "qwen2.5VL:3b", configuration: VLMRegistry.qwen2_5VL3BInstruct4Bit, type: .vlm),
        LMModel(name: "qwen2VL:2b", configuration: VLMRegistry.qwen2VL2BInstruct4Bit, type: .vlm),
        LMModel(name: "smolVLM", configuration: VLMRegistry.smolvlminstruct4bit, type: .vlm),
        LMModel(name: "gemma4:E2B", configuration: VLMRegistry.gemma4_E2B_it_4bit, type: .vlm),
        LMModel(name: "gemma4:E4B", configuration: VLMRegistry.gemma4_E4B_it_4bit, type: .vlm),
        LMModel(name: "acereason:7B", configuration: LLMRegistry.acereason_7b_4bit, type: .llm),
        LMModel(name: "gemma3n:E2B", configuration: LLMRegistry.gemma3n_E2B_it_lm_4bit, type: .llm),
        LMModel(name: "gemma3n:E4B", configuration: LLMRegistry.gemma3n_E4B_it_lm_4bit, type: .llm),
    ]

    var selectedModel: LMModel
    private let modelCache = NSCache<NSString, ModelContainer>()

    init(selectedModel: LMModel = MLXProvider.availableModels.first!) {
        self.selectedModel = selectedModel
    }

    var kind: ProviderKind { .mlx }
    var displayName: String { "MLX" }
    var selectedModelName: String { selectedModel.displayName }
    var availabilityMessage: String { "Available. Model downloads happen on first use." }

    func generate(request: GenerationRequest) async throws -> AsyncThrowingStream<GenerationEvent, Error> {
        let container = try await load(model: selectedModel)
        let prompt = request.assembly.fullText
        let maxTokens = request.template.maximumResponseTokens
        let temperature = Float(request.template.temperature)
        let promptTokens = TokenEstimator.estimate(prompt)
        let start = Date()

        return AsyncThrowingStream { continuation in
            Task {
                do {
                    let instructions = request.assembly.instructions
                    let prompt = request.assembly.prompt

                    let stream = try await container.perform { (context: ModelContext) in
                        let userInput = UserInput(chat: [
                            .system(instructions),
                            .user(prompt),
                        ])
                        let lmInput = try await context.processor.prepare(input: userInput)
                        let parameters = GenerateParameters(
                            maxTokens: maxTokens,
                            temperature: temperature
                        )
                        return try MLXLMCommon.generate(
                            input: lmInput,
                            parameters: parameters,
                            context: context
                        )
                    }

                    var outputTokens = 0
                    for await generation in stream {
                        switch generation {
                        case .chunk(let chunk):
                            outputTokens += TokenEstimator.estimate(chunk)
                            continuation.yield(
                                GenerationEvent(text: chunk, kind: .append, metrics: nil)
                            )
                        case .info(let info):
                            let seconds = Date().timeIntervalSince(start)
                            continuation.yield(
                                GenerationEvent(
                                    text: "",
                                    kind: .append,
                                    metrics: GenerationMetrics(
                                        promptTokens: promptTokens,
                                        outputTokens: outputTokens,
                                        totalSeconds: seconds,
                                        tokensPerSecond: info.tokensPerSecond,
                                        timeToFirstToken: nil
                                    )
                                )
                            )
                        case .toolCall:
                            continuation.yield(
                                GenerationEvent(
                                    text: "\n[MLX requested a tool call. Native tool execution is not enabled for this provider in v1.]\n",
                                    kind: .append,
                                    metrics: nil
                                )
                            )
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    private func load(model: LMModel) async throws -> ModelContainer {
        Memory.cacheLimit = 20 * 1024 * 1024

        if let container = modelCache.object(forKey: model.name as NSString) {
            return container
        }

        let factory: any ModelFactory = switch model.type {
        case .llm:
            LLMModelFactory.shared
        case .vlm:
            VLMModelFactory.shared
        }

        let container = try await factory.loadContainer(
            from: #hubDownloader(),
            using: #huggingFaceTokenizerLoader(),
            configuration: model.configuration
        )
        modelCache.setObject(container, forKey: model.name as NSString)
        return container
    }
}
