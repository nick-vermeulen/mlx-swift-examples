import MLXLMCommon

struct LMModel: Identifiable {
    let name: String
    let configuration: ModelConfiguration
    let type: ModelType

    enum ModelType {
        case llm
        case vlm
    }

    var id: String { name }

    var displayName: String {
        type == .vlm ? "\(name) (Vision)" : name
    }
}

extension LMModel: Hashable {
    static func == (lhs: LMModel, rhs: LMModel) -> Bool {
        lhs.name == rhs.name
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(name)
    }
}
