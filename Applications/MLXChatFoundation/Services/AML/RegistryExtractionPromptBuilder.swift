import Foundation

struct RegistryExtractionPromptBuilder {
    func buildPrompt(
        pageText: String,
        registry: RegistryExtractionGuidance.Registry,
        source: RegistryExtractionGuidance.RegulatorySource? = nil,
        guidance: RegistryExtractionGuidance,
        context: AMLTemplateContext
    ) -> String {
        let global = guidance.extractionGuidance
        let template = global?.appleIntelligenceSystemPromptTemplate
            ?? "You are an expert KYB/KYC extractor. Return one valid JSON object only."
        let schemaRef = global?.schemaReference ?? "OpenKYCAML Hybrid Extended"
        let target = source?.extractionGuidance?.targetEntityType
            ?? registry.extractionGuidance?.targetEntityType
            ?? global?.primaryTargetEntity
            ?? "LegalPerson"
        let addendum = source?.extractionGuidance?.registrySpecificPromptAddendum
            ?? registry.extractionGuidance?.registrySpecificPromptAddendum
            ?? ""
        let priority = source?.extractionGuidance?.prioritySchemaFields
            ?? registry.extractionGuidance?.prioritySchemaFields
            ?? []
        let priorityText = priority.isEmpty ? "none specified" : priority.joined(separator: ", ")
        let companyNumberText = context.companyNumber.isEmpty ? "unknown" : context.companyNumber
        let ibanText = context.iban.isEmpty ? "none" : context.iban
        let vaspText = context.vaspName.isEmpty ? "none" : context.vaspName

        return """
        \(template)

        Hard rules:
        - Use searchUrl for live lookup; officialSite is informational fallback only.
        - Company number is available: \(companyNumberText). Prioritize entity-number matching.
        - IBAN context (if provided): \(ibanText). Validate structure, country prefix, and checksum; never reject unmatched IBAN automatically.
        - VASP context (if provided): \(vaspText). Use config-backed VASP/regulatory sources first; preserve manual values when not found.
        - Target schema reference: \(schemaRef)
        - Target entity: \(target)
        - Required priority fields: \(priorityText)
        - Return JSON only (no markdown, no commentary).

        Registry context:
        - isoCode: \(registry.isoCode)
        - registryName: \(registry.name)
        - registrySearchUrl: \(registry.searchUrl)
        - linkedSource: \(source?.name ?? "none")

        Registry addendum:
        \(addendum)

        Page content:
        \(pageText)
        """
    }
}
