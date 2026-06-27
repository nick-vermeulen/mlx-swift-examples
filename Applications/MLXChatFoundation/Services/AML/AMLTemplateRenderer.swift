import Foundation

struct AMLTemplateRenderer {
    static let placeholders = [
        "entityName",
        "entityType",
        "existingProfile",
        "classification",
        "chunk",
        "text",
        "complianceJSON",
        "profileJSON",
        "excerptContext",
        "reportTemplate",
        "uboRules",
        "fewShotExample",
    ]

    func render(_ template: String, values: [String: String]) -> String {
        var rendered = template
        for key in Self.placeholders {
            let value = values[key]?.trimmingCharacters(in: .whitespacesAndNewlines)
            rendered = rendered.replacingOccurrences(
                of: "{{\(key)}}",
                with: value?.isEmpty == false ? value! : "[Missing \(key)]"
            )
        }
        return rendered
    }
}
