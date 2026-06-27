# MLXChatFoundation

MLXChatFoundation is a local-model workbench for comparing MLX language models and Apple Foundation Models over the same CSV/PDF context.

## Capabilities

- Import local CSV and PDF files.
- Normalize files into document summaries, sections, chunks, token estimates, and extraction warnings.
- Select chunks before generation so prompts stay inside provider-specific context budgets.
- Run the same prompt templates against MLX or Foundation Models.
- Preview the assembled prompt before execution.
- Record local run history with provider, model, prompt, selected chunks, output, errors, and metrics.

## Retrieval Roadmap

The first version uses deterministic chunk selection plus keyword/metadata tools. Full semantic retrieval should build on the existing `Tools/embedder-tool` and `MLXEmbedders` support once this workbench is stable.
