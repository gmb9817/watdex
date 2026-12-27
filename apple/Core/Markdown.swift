import Foundation

enum Block: Equatable {
    case text(String)
    case heading(Int, String)
    case code(String, String)
    case quote(String)
    case row([String])
    case divider

    static func parse(_ source: String) -> [Block] {
        let lines = source.components(separatedBy: "\n")
        var blocks = [Block]()
        var i = 0
        while i < lines.count {
            let raw = lines[i]
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            i += 1
            if line.isEmpty { continue }
            if line.hasPrefix("```") || line.hasPrefix("~~~") {
                let fence = String(line.prefix(3))
                let language = String(line.dropFirst(3).prefix(20))
                let start = i
                while i < lines.count && !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(fence) { i += 1 }
                blocks.append(.code(language, lines[start..<i].joined(separator: "\n")))
                i += 1
            } else if line.contains("|"), i < lines.count, lines[i].contains("|"),
                      cells(lines[i]).allSatisfy({ $0.range(of: #"^:?-{3,}:?$"#, options: .regularExpression) != nil }) {
                let headers = cells(line)
                i += 1
                while i < lines.count && lines[i].contains("|") {
                    let values = cells(lines[i])
                    blocks.append(.row(values.enumerated().map { index, value in
                        let label = index < headers.count ? headers[index] : ""
                        return label.isEmpty ? value : "**\(label)**  \(value)"
                    }))
                    i += 1
                }
            } else if ["---", "___", "***"].contains(line) {
                blocks.append(.divider)
            } else if line.hasPrefix(">") {
                blocks.append(.quote(line.dropFirst().trimmingCharacters(in: .whitespaces)))
            } else if line.hasPrefix("#"), let space = line.firstIndex(of: " "),
                      line[..<space].allSatisfy({ $0 == "#" }) {
                blocks.append(.heading(line[..<space].count, String(line[line.index(after: space)...])))
            } else if ["* ", "- ", "+ "].contains(String(line.prefix(2))) {
                blocks.append(.text("•  " + line.dropFirst(2)))
            } else {
                blocks.append(.text(line))
            }
        }
        return blocks
    }

    static func cells(_ line: String) -> [String] {
        var text = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.first == "|" { text.removeFirst() }
        if text.last == "|" && !text.hasSuffix("\\|") { text.removeLast() }
        var result = [String]()
        var field = ""
        var code = false
        for char in text {
            if char == "`" { code.toggle() }
            if char == "|", !code {
                if field.last == "\\" { field.removeLast(); field.append("|") }
                else { result.append(field.trimmingCharacters(in: .whitespaces)); field = "" }
            } else { field.append(char) }
        }
        result.append(field.trimmingCharacters(in: .whitespaces))
        return result
    }

    static func inline(_ source: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: source, options: options)) ?? AttributedString(source)
    }
}
