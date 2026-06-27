import Foundation
#if canImport(TabularData)
import TabularData
#endif

struct CSVIngestionService {
    struct ParsedCSV {
        var rows: [[String]]
        var warnings: [String]
    }

    func ingest(url: URL) throws -> IngestedDocument {
        let data = try Data(contentsOf: url)
        guard let content = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .utf16)
        else {
            throw CocoaError(.fileReadCorruptFile)
        }

        let parsed = parse(content)
        guard !parsed.rows.isEmpty else {
            throw CocoaError(.fileReadCorruptFile)
        }

        let documentID = UUID()
        let fileName = url.lastPathComponent
        let header = normalizedHeader(from: parsed.rows[0])
        let dataRows = Array(parsed.rows.dropFirst())
        let profiles = columnProfiles(header: header, rows: dataRows)
        let sectionText = makeCSVSummary(header: header, rows: dataRows, profiles: profiles)
        let chunks = DocumentChunker(targetWordCount: 450).chunks(
            for: sectionText,
            documentID: documentID,
            documentName: fileName,
            kind: .csv,
            title: "CSV profile and row samples",
            locationPrefix: "rows 1-\(max(dataRows.count, 1))"
        )

        return IngestedDocument(
            id: documentID,
            sourceURL: url,
            displayName: fileName,
            kind: .csv,
            importedAt: .now,
            metadata: [
                "Rows": "\(dataRows.count)",
                "Columns": "\(header.count)",
                "Parser": parserDescription,
            ],
            sections: [
                DocumentSection(
                    id: UUID(),
                    title: "CSV profile and row samples",
                    location: "rows 1-\(max(dataRows.count, 1))",
                    text: sectionText,
                    chunks: chunks
                )
            ],
            columnProfiles: profiles,
            warnings: parsed.warnings
        )
    }

    var parserDescription: String {
        #if canImport(TabularData)
        "Deterministic CSV parser with TabularData available for future profiling"
        #else
        "Deterministic CSV parser"
        #endif
    }

    func parse(_ content: String) -> ParsedCSV {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var inQuotes = false
        var iterator = Array(content).makeIterator()
        var warnings: [String] = []

        while let character = iterator.next() {
            if inQuotes {
                if character == "\"" {
                    if let next = iterator.next() {
                        if next == "\"" {
                            field.append("\"")
                        } else {
                            inQuotes = false
                            consume(character: next, row: &row, field: &field, rows: &rows)
                        }
                    } else {
                        inQuotes = false
                    }
                } else {
                    field.append(character)
                }
            } else if character == "\"" {
                inQuotes = true
            } else {
                consume(character: character, row: &row, field: &field, rows: &rows)
            }
        }

        if inQuotes {
            warnings.append("CSV ended while a quoted field was still open.")
        }

        if !field.isEmpty || !row.isEmpty {
            row.append(field)
            rows.append(row)
        }

        let width = rows.map(\.count).max() ?? 0
        rows = rows.map { row in
            row + Array(repeating: "", count: max(0, width - row.count))
        }

        return ParsedCSV(rows: rows, warnings: warnings)
    }

    private func consume(
        character: Character,
        row: inout [String],
        field: inout String,
        rows: inout [[String]]
    ) {
        switch character {
        case ",":
            row.append(field)
            field = ""
        case "\n":
            row.append(field)
            rows.append(row)
            row = []
            field = ""
        case "\r":
            break
        default:
            field.append(character)
        }
    }

    private func normalizedHeader(from row: [String]) -> [String] {
        row.enumerated().map { index, value in
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Column \(index + 1)" : trimmed
        }
    }

    private func columnProfiles(header: [String], rows: [[String]]) -> [CSVColumnProfile] {
        header.indices.map { columnIndex in
            let values = rows.map { row in
                columnIndex < row.count ? row[columnIndex].trimmingCharacters(in: .whitespacesAndNewlines) : ""
            }
            let nonEmpty = values.filter { !$0.isEmpty }
            let samples = Array(NSOrderedSet(array: nonEmpty).array.compactMap { $0 as? String }.prefix(5))

            return CSVColumnProfile(
                name: header[columnIndex],
                totalCount: values.count,
                nonEmptyCount: nonEmpty.count,
                emptyCount: values.count - nonEmpty.count,
                uniqueSampleValues: samples,
                inferredKind: inferKind(values: nonEmpty)
            )
        }
    }

    private func inferKind(values: [String]) -> String {
        guard !values.isEmpty else { return "empty" }
        let numericCount = values.filter { Double($0) != nil }.count
        if numericCount == values.count { return "number" }
        let dateFormatter = ISO8601DateFormatter()
        let dateCount = values.filter { dateFormatter.date(from: $0) != nil }.count
        if dateCount > 0 && dateCount == values.count { return "date" }
        return "text"
    }

    private func makeCSVSummary(
        header: [String],
        rows: [[String]],
        profiles: [CSVColumnProfile]
    ) -> String {
        var lines: [String] = [
            "CSV has \(rows.count) data row(s) and \(header.count) column(s).",
            "Headers: \(header.joined(separator: ", "))",
            "",
            "Column profiles:",
        ]

        lines.append(contentsOf: profiles.map { profile in
            "- \(profile.name): \(profile.inferredKind), \(profile.nonEmptyCount)/\(profile.totalCount) populated, samples: \(profile.uniqueSampleValues.joined(separator: " | "))"
        })

        lines.append("")
        lines.append("Sample rows:")
        for (offset, row) in rows.prefix(25).enumerated() {
            let cells = header.indices.map { index in
                "\(header[index])=\(index < row.count ? row[index] : "")"
            }
            lines.append("Row \(offset + 1): \(cells.joined(separator: "; "))")
        }

        if rows.count > 25 {
            lines.append("Omitted \(rows.count - 25) additional row(s) from the prompt sample.")
        }

        return lines.joined(separator: "\n")
    }
}
