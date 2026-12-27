import XCTest
@testable import WatdexCore

final class CoreTests: XCTestCase {
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    private var shelf: FileShelf { FileShelf(directory: root.appendingPathComponent("Files")) }

    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: root.path) { try FileManager.default.removeItem(at: root) }
    }

    func testNamesAndTextBounds() throws {
        for value in ["../note.md", "a/b.txt", ".key", "evil.md\n", "a.txt/../b.md", "a.plist", "x\u{0}.txt", ".secret.txt", "x\\file.txt"] {
            XCTAssertFalse(FileShelf.allowed(value), value)
        }
        for value in ["요약 2026.md", "run.txt", "Hello.swift", "hello_World.TXT", "file.test.json"] {
            XCTAssertTrue(FileShelf.allowed(value), value)
        }
        try WatchFile.validate(String(repeating: "한", count: 2400))
        XCTAssertThrowsError(try WatchFile.validate("text\u{0}"))
        XCTAssertThrowsError(try WatchFile.validate(String(repeating: "a", count: 2401)))
        XCTAssertThrowsError(try WatchFile.validate(String(repeating: "🧭", count: 2100)))
    }

    func testDocumentConflictsAndEmptyFiles() throws {
        let file = try shelf.save(name: "새 메모.md", text: "", revision: "new")
        XCTAssertEqual(try shelf.names(), [file.name])
        XCTAssertThrowsError(try shelf.save(name: file.name, text: "should fail", revision: "new"))
        let latest = try shelf.save(name: file.name, text: "저장했어요", revision: file.revision)
        XCTAssertNotEqual(latest.revision, file.revision)
        XCTAssertThrowsError(try shelf.save(name: file.name, text: "", revision: file.revision))
        XCTAssertThrowsError(try shelf.delete(file))
        XCTAssertEqual(try shelf.read(latest.name), latest)
        try shelf.delete(latest)
        XCTAssertEqual(try shelf.names(), [])
    }

    func testRejectSymlinksOversizedAndBinaryFiles() throws {
        let manager = FileManager.default
        _ = try shelf.names()
        let outside = root.appendingPathComponent("private")
        try Data("sensitive".utf8).write(to: outside)
        let link = shelf.directory.appendingPathComponent("link.md")
        try manager.createSymbolicLink(at: link, withDestinationURL: outside)
        XCTAssertEqual(try shelf.names(), [])
        XCTAssertThrowsError(try shelf.read("link.md"))
        XCTAssertThrowsError(try shelf.save(name: "link.md", text: "replace", revision: "new"))
        XCTAssertEqual(try String(contentsOf: outside, encoding: .utf8), "sensitive")
        let invalid = shelf.directory.appendingPathComponent("invalid.md")
        for bytes in [Data(repeating: 65, count: 8193), Data([255]), Data([0])] {
            try bytes.write(to: invalid)
            XCTAssertThrowsError(try shelf.read("invalid.md"))
        }
    }

    func testAccessControlAndFileToolResults() throws {
        let write = ToolCall(id: "a", name: "write_watch_file", arguments: #"{"name":"run.txt","content":"5.2km","revision":"new"}"#)
        XCTAssertFalse(shelf.perform(write, permitted: false).success)
        XCTAssertTrue(try shelf.names().isEmpty)
        XCTAssertTrue(shelf.perform(write, permitted: true).success)
        XCTAssertFalse(shelf.perform(write, permitted: true).success)
        let read = ToolCall(id: "b", name: "read_watch_file", arguments: #"{"name":"run.txt"}"#)
        XCTAssertTrue(shelf.perform(read, permitted: true).output.contains("5.2km"))
        XCTAssertFalse(shelf.perform(read, permitted: false).success)
        for tool in ["exec", "shell", "delete_watch_file", "unlink"] {
            XCTAssertFalse(shelf.perform(ToolCall(id: "c", name: tool, arguments: "{}"), permitted: true).success)
        }
        XCTAssertEqual(try shelf.read("run.txt").text, "5.2km")
    }

    func testTranscriptStorageAndContext() throws {
        let archive = Archive(directory: root.appendingPathComponent("Chats"))
        var chat = Conversation(provider: .bridge)
        try archive.save(chat)
        XCTAssertTrue(try archive.load().isEmpty)
        for i in 1...15 {
            chat.turns.append(Exchange(question: " Q   \(i)\n", answer: "A\(i)", state: .complete))
        }
        chat.turns.append(Exchange(question: "failed", answer: "incomplete", state: .interrupted))
        chat.turns.append(Exchange(question: "pending"))
        XCTAssertEqual(chat.title, "Q 1")
        XCTAssertEqual(chat.context.count, 12)
        XCTAssertEqual(chat.context.first?.answer, "A4")
        XCTAssertEqual(chat.context.last?.answer, "A15")
        try archive.save(chat)
        XCTAssertEqual(try archive.load(), [chat])
        try shelf.save(name: "run.txt", text: "5.2 km", revision: "new")
        try archive.delete(chat.id)
        XCTAssertTrue(try archive.load().isEmpty)
        XCTAssertEqual(try shelf.names(), ["run.txt"])
    }

    func testCorruptedEntryDoesNotHideOtherChats() throws {
        let archive = Archive(directory: root)
        let valid = Conversation(provider: .api, turns: [Exchange(question: "OK", state: .complete)])
        try archive.save(valid)
        let invalid = root.appendingPathComponent(UUID().uuidString + ".json")
        try Data("broken".utf8).write(to: invalid)
        var failed = false
        let chats = try archive.load { failed = true }
        XCTAssertTrue(failed)
        XCTAssertEqual(chats, [valid])
        XCTAssertTrue(FileManager.default.fileExists(atPath: invalid.path))
    }

    @MainActor func testRelaunchDoesNotResubmit() async throws {
        let archive = Archive(directory: root.appendingPathComponent("Chats"))
        var remote = Conversation(provider: .bridge)
        remote.turns = [Exchange(question: "작업")]
        var direct = Conversation(provider: .api)
        direct.turns = [Exchange(question: "질문", answer: "부분 응답")]
        try archive.save(remote)
        try archive.save(direct)
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        let model = WatchModel(directory: root, defaults: defaults, loadCredentials: false)
        XCTAssertTrue(model.saver)
        XCTAssertFalse(model.filesAllowed)
        XCTAssertTrue(model.disconnected.contains(remote.id))
        XCTAssertThrowsError(try model.delete(remote))
        XCTAssertEqual(model.chat(direct.id)?.turns.last?.state, .interrupted)
        XCTAssertEqual(model.chat(direct.id)?.turns.last?.answer, "부분 응답")
        model.stop(remote.id)
        XCTAssertFalse(model.disconnected.contains(remote.id))
        XCTAssertThrowsError(try model.delete(remote))
        try model.delete(XCTUnwrap(model.chat(remote.id)))
        XCTAssertNil(model.chat(remote.id))
        XCTAssertThrowsError(try model.send("   ", to: UUID(), source: .api))
        XCTAssertThrowsError(try model.send("hello", to: UUID(), source: .bridge))
    }

    @MainActor func testRevokingFileAccessStopsPendingFileTurnsOnly() throws {
        let archive = Archive(directory: root.appendingPathComponent("Chats"))
        let reading = Conversation(provider: .bridge, turns: [Exchange(question: "read", answer: "partial", files: true)])
        let writing = Conversation(provider: .bridge, turns: [Exchange(question: "write", files: true)])
        let plain = Conversation(provider: .bridge, turns: [Exchange(question: "hello")])
        for chat in [reading, writing, plain] { try archive.save(chat) }
        let defaults = UserDefaults(suiteName: UUID().uuidString)!
        defaults.set(true, forKey: "fileAccess")
        let model = WatchModel(directory: root, defaults: defaults, loadCredentials: false)
        XCTAssertEqual(model.disconnected, [reading.id, writing.id, plain.id])
        model.filesAllowed = false
        XCTAssertEqual(model.disconnected, [plain.id])
        XCTAssertEqual(model.chat(reading.id)?.turns.last?.answer, "partial")
        XCTAssertEqual(model.chat(reading.id)?.turns.last?.state, .interrupted)
        XCTAssertEqual(model.chat(writing.id)?.turns.last?.state, .interrupted)
        XCTAssertTrue(model.chat(plain.id)?.pending == true)
        let reopened = WatchModel(directory: root, defaults: defaults, loadCredentials: false)
        XCTAssertEqual(reopened.disconnected, [plain.id])
        XCTAssertFalse(reopened.filesAllowed)
    }

    func testMarkdownAndLinks() {
        let lines = ["## 제목", "- 하나", "> 인용", "이름 | 기록", "--- | :---:", "월 | 5.2 km", "화 | \u{60}a|b\u{60}",
                     "---", "\u{60}\u{60}\u{60}swift", "let a = 1", "\u{60}\u{60}\u{60}"]
        XCTAssertEqual(Block.parse(lines.joined(separator: "\n")), [
            .heading(2,"제목"), .text("•  하나"), .quote("인용"),
            .row(["**이름**  월","**기록**  5.2 km"]), .row(["**이름**  화","**기록**  \u{60}a|b\u{60}"]),
            .divider, .code("swift", "let a = 1")])
        XCTAssertEqual(String(Block.inline("**굵게** _기울임_").characters), "굵게 기울임")
        XCTAssertTrue(safeLink(URL(string: "https://example.com/path")!))
        for url in ["file:///tmp/a.txt", "data:text/html,hi", "tel:1234", "https://a:b@example.com"] {
            XCTAssertFalse(safeLink(URL(string: url)!))
        }
    }

    func testVoiceCommandsAndNegation() {
        for phrase in ["왓덱스야 노트북 찾아줘", "Watdex PC 찾아줘", "신호음 울려 줘", "내 맥북 찾아봐"] {
            XCTAssertEqual(VoiceCommand(phrase), .bell)
        }
        for phrase in ["노트북 찾아주지 마", "찾지 마", "노트북 찾아줘 취소", "재생", ""] {
            XCTAssertEqual(VoiceCommand(phrase), .help)
        }
        XCTAssertEqual(VoiceCommand("컴퓨터 메모리"), .status)
        XCTAssertEqual(VoiceCommand("워치 배터리"), .battery)
        XCTAssertEqual(VoiceCommand("지금 몇 시야?"), .time)
        XCTAssertEqual(age(Date(timeIntervalSince1970: 0), now: Date(timeIntervalSince1970: 120)), "2분 전")
    }

    func testConnectionBounds() {
        for host in ["192.168.0.1", "10.0.1.32", "172.31.10.2"] { XCTAssertTrue(Connection.validHost(host)) }
        for host in ["192.168.0.1/other","192.168.0.1@evil.com","8.8.8.8","172.32.0.1","1.1.1.1","10.0.0.01","10.1.1.999"] {
            XCTAssertFalse(Connection.validHost(host))
        }
        XCTAssertTrue(Account(loggedIn: false, verificationUrl: URL(string: "https://auth.openai.com/activate"), userCode: "value").validLogin)
        XCTAssertFalse(Account(loggedIn: false, verificationUrl: URL(string: "https://auth.openai.com.example.com"), userCode: "value").validLogin)
    }

    func testAPIOnlyIncludesToolsWhenAllowed() throws {
        let client = Responses(key: "test", model: Responses.defaultModel)
        for mode in ["chat", "files", "edit"] {
            let request = try client.request(mode: mode, input: [["role":"user", "content":"hi"]])
            XCTAssertEqual(request.url?.absoluteString, "https://api.openai.com/v1/responses")
            let body = try JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? Responses.Object
            XCTAssertEqual(body?["store"] as? Bool, false)
            XCTAssertEqual(body?["stream"] as? Bool, true)
            XCTAssertEqual(body?["tools"] != nil, mode == "files")
        }
    }

    func testStreamingRequiresCompletedEvent() throws {
        var stream = Responses.Stream()
        try stream.consume("event: response.output_text.delta")
        try stream.consume(#"data: {"type":"response.output_text.delta","delta":"안녕"}"#)
        XCTAssertEqual(stream.text, "안녕")
        XCTAssertThrowsError(try stream.completed())
        XCTAssertThrowsError(try stream.consume(#"data: {"type":"response.incomplete"}"#))
        try stream.consume(#"data: {"type":"response.completed","response":{"status":"completed","output":[{"type":"message","content":[{"text":"안녕하세요"}]}]}}"#)
        XCTAssertEqual(try stream.completed().count, 1)
        XCTAssertEqual(stream.text, "안녕하세요")
    }
}
