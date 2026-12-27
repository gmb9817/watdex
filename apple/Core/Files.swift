import Foundation
import CryptoKit

struct WatchFile: Equatable, Identifiable {
    var id: String { name }
    let name, text, revision: String

    static func validate(_ text: String) throws {
        guard text.count <= 2400, text.utf8.count <= 8192, !text.contains("\0") else {
            throw WatchError("일반 텍스트만 2,400자, 8KB까지 저장할 수 있어요.")
        }
    }
}

// All file operations run serially on the watch. Callers only receive names and opaque revisions.
struct FileShelf {
    let directory: URL
    private let fs = FileManager.default
    private let changed = WatchError("파일이 바뀌었어요. 다시 열어 확인하세요.")

    static func allowed(_ name: String) -> Bool {
        let pattern = #"(?i)\A[\p{L}\p{N}_-][\p{L}\p{N}_. -]{0,79}\.(md|txt|json|py|js|kt|css|html|csv|xml|yaml|yml|sh|java|ts|log|toml|swift)\z"#
        return name.utf8.count <= 240 && name.range(of: pattern, options: .regularExpression) != nil
    }

    private func location(_ name: String) throws -> URL {
        guard Self.allowed(name) else { throw WatchError("파일 이름과 확장자를 확인하세요. 예) 메모.md") }
        try fs.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory.appendingPathComponent(name, isDirectory: false)
    }

    func names() throws -> [String] {
        try fs.createDirectory(at: directory, withIntermediateDirectories: true)
        return try fs.contentsOfDirectory(atPath: directory.path).filter { name in
            guard Self.allowed(name), let attrs = try? fs.attributesOfItem(atPath: location(name).path) else { return false }
            return attrs[.type] as? FileAttributeType == .typeRegular
        }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    func read(_ name: String) throws -> WatchFile {
        let url = try location(name)
        let attrs = try fs.attributesOfItem(atPath: url.path)
        guard attrs[.type] as? FileAttributeType == .typeRegular, let size = attrs[.size] as? NSNumber,
              size.intValue <= 8192 else { throw WatchError("8KB 이하의 일반 파일만 열 수 있어요.") }
        let data = try Data(contentsOf: url)
        guard data.count <= 8192, let text = String(data: data, encoding: .utf8), !text.contains("\0") else {
            throw WatchError("UTF-8 텍스트 파일만 열 수 있어요.")
        }
        let stamp = "\(attrs[.systemFileNumber] ?? "")-\(attrs[.modificationDate] ?? "")"
        let revision = Data(SHA256.hash(data: data + Data(stamp.utf8))).base64EncodedString()
        return WatchFile(name: name, text: text, revision: revision)
    }

    @discardableResult
    func save(name: String, text: String, revision: String) throws -> WatchFile {
        let url = try location(name)
        try WatchFile.validate(text)
        let data = Data(text.utf8)
        if revision == "new" {
            guard !fs.fileExists(atPath: url.path) else { throw WatchError("같은 이름의 파일이 있어요.") }
            try data.write(to: url, options: [.withoutOverwriting, .documentProtection])
        } else {
            guard try read(name).revision == revision else { throw changed }
            try data.write(to: url, options: [.atomic, .documentProtection])
        }
        let saved = try read(name)
        guard saved.text.utf8.elementsEqual(text.utf8) else { throw WatchError("저장 결과를 확인하세요.") }
        return saved
    }

    func delete(_ snapshot: WatchFile) throws {
        guard try read(snapshot.name).revision == snapshot.revision else { throw changed }
        try fs.removeItem(at: location(snapshot.name))
    }

    func perform(_ call: ToolCall, permitted: Bool) -> ToolResult {
        do {
            guard permitted, let input = try JSONSerialization.jsonObject(with: Data(call.arguments.utf8)) as? [String: String] else {
                throw WatchError("파일 접근이 허용되지 않았어요.")
            }
            let output: [String: Any]
            switch call.name {
            case "list_watch_files":
                output = ["files": Array(try names().prefix(100))]
            case "read_watch_file":
                let file = try read(input["name"] ?? "")
                output = ["content": file.text, "revision": file.revision]
            case "write_watch_file":
                guard let name = input["name"], let text = input["content"], let revision = input["revision"] else {
                    throw WatchError("파일 이름, 내용, 버전이 필요해요.")
                }
                let file = try save(name: name, text: text, revision: revision)
                output = ["saved": name, "revision": file.revision]
            default: throw WatchError("지원하지 않는 작업이에요.")
            }
            let json = try JSONSerialization.data(withJSONObject: output)
            return ToolResult(id: call.id, output: String(decoding: json, as: UTF8.self), success: true)
        } catch {
            return ToolResult(id: call.id, output: (error as? WatchError)?.message ?? "파일 이름과 상태를 확인하세요.", success: false)
        }
    }
}
