import Foundation

struct AMLProjectIngestionService {
    private let ingestion = DocumentIngestionService()

    func ingest(folderURL: URL) throws -> AMLProject {
        let access = folderURL.startAccessingSecurityScopedResource()
        defer {
            if access {
                folderURL.stopAccessingSecurityScopedResource()
            }
        }

        let fileManager = FileManager.default
        let keys: [URLResourceKey] = [.isRegularFileKey, .isDirectoryKey, .isHiddenKey]
        guard let enumerator = fileManager.enumerator(
            at: folderURL,
            includingPropertiesForKeys: keys,
            options: [.skipsPackageDescendants]
        ) else {
            throw CocoaError(.fileReadUnknown)
        }

        var documents: [IngestedDocument] = []
        var warnings: [String] = []
        var skipped = 0

        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: Set(keys))
            if values?.isHidden == true || values?.isDirectory == true {
                continue
            }
            guard values?.isRegularFile == true else { continue }

            let ext = url.pathExtension.lowercased()
            guard DocumentIngestionService.supportedExtensions.contains(ext) else {
                skipped += 1
                continue
            }

            do {
                documents.append(try ingestion.ingest(url: url))
            } catch {
                warnings.append("Could not import \(url.lastPathComponent): \(error.localizedDescription)")
            }
        }

        documents.sort { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
        if skipped > 0 {
            warnings.append("Skipped \(skipped) unsupported file(s).")
        }

        return AMLProject(
            id: UUID(),
            name: folderURL.lastPathComponent,
            sourceFolder: folderURL,
            importedAt: .now,
            documents: documents,
            metadata: metadata(for: folderURL, documents: documents),
            warnings: warnings
        )
    }

    private func metadata(for folderURL: URL, documents: [IngestedDocument]) -> [String: String] {
        var result: [String: String] = [
            "Folder": folderURL.path,
            "Files": "\(documents.count)",
        ]

        let extensions = Dictionary(grouping: documents.map { $0.sourceURL.pathExtension.lowercased() }, by: { $0 })
            .mapValues(\.count)
            .sorted { $0.key < $1.key }
            .map { "\($0.key): \($0.value)" }
            .joined(separator: ", ")
        if !extensions.isEmpty {
            result["Extensions"] = extensions
        }

        if let configFile = documents.first(where: { $0.displayName.localizedCaseInsensitiveContains("config") }) {
            result["Detected config"] = configFile.displayName
        }
        if let profileFile = documents.first(where: { $0.displayName.localizedCaseInsensitiveContains("profile") }) {
            result["Detected profile"] = profileFile.displayName
        }
        if let complianceFile = documents.first(where: { $0.displayName.localizedCaseInsensitiveContains("compliance") }) {
            result["Detected compliance"] = complianceFile.displayName
        }

        return result
    }
}
