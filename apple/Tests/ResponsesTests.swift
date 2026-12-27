import XCTest
@testable import WatdexCore

/// Simulates the two streaming HTTP exchanges around a tool call, without live credentials.
private final class APIStub: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        do {
            let body: Any
            if let stream = request.httpBodyStream {
                stream.open()
                defer { stream.close() }
                body = try JSONSerialization.jsonObject(with: stream)
            } else {
                body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data())
            }
            let params = try XCTUnwrap(body as? Responses.Object)
            let input = try XCTUnwrap(params["input"] as? [Responses.Object])
            let model = try XCTUnwrap(params["model"] as? String)
            let status = model == "quota" ? 429 : 200
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1",
                                           headerFields: ["Content-Type": "text/event-stream"])!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            if model == "partial" {
                send(#"{"type":"response.output_text.delta","delta":"첫 "}"#)
                send(#"{"type":"response.output_text.delta","delta":"문장"}"#)
            } else if input.last?["type"] as? String == "function_call_output" {
                XCTAssertEqual(input.last?["call_id"] as? String, "call_test")
                let value = try XCTUnwrap(input.last?["output"] as? String)
                let result = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String:String])
                XCTAssertEqual(result["saved"], "note.md")
                send(#"{"type":"response.output_text.delta","delta":"저장"}"#)
                send(#"{"type":"response.completed","response":{"status":"completed","output":[{"type":"message","content":[{"type":"output_text","text":"저장 완료"}]}]}}"#)
            } else {
                send(#"{"type":"response.completed","response":{"status":"completed","output":[{"type":"function_call","call_id":"call_test","name":"write_watch_file","arguments":"{\"name\":\"note.md\",\"revision\":\"new\",\"content\":\"메모\"}"}]}}"#)
            }
            client?.urlProtocolDidFinishLoading(self)
        } catch { client?.urlProtocol(self, didFailWithError: error) }
    }

    private func send(_ json: String) {
        let data = Data(("data: " + json + "\n\n").utf8)
        let pivot = data.count / 2
        client?.urlProtocol(self, didLoad: data.prefix(pivot))
        client?.urlProtocol(self, didLoad: data.suffix(from: pivot))
    }
}

final class ResponsesTests: XCTestCase {
    private func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [APIStub.self]
        return URLSession(configuration: config)
    }

    @MainActor func testFileRoundTripAndReadOnlyEnforcement() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let shelf = FileShelf(directory: dir)
        let api = Responses(key: "stub", model: "files")
        let hooks = AnswerHooks(active: { true }, saver: { true }, progress: { _ in }, tool: {
            shelf.perform($0, permitted: true)
        })
        let chat = Conversation(provider: .api)
        let question = Exchange(question: "메모 저장", files: true)
        let reply = try await api.answer(Prompt(chat, turn: question), hooks: hooks, session: session())
        XCTAssertEqual(reply, "저장 완료")
        let file = try shelf.read("note.md")
        XCTAssertEqual(file.text, "메모")
        try shelf.delete(file)
        for prompt in [Prompt(chat, turn: Exchange(question: "read only")), Prompt(edit: "a", instruction: "b")] {
            do {
                _ = try await api.answer(prompt, hooks: hooks, session: session())
                XCTFail("Tool call accepted")
            } catch { XCTAssertTrue(error is WatchError) }
        }
        XCTAssertTrue(try shelf.names().isEmpty)
    }

    @MainActor func testStreamCutAndQuotaError() async throws {
        var progress = ""
        let hooks = AnswerHooks(active: { true }, saver: { true }, progress: { progress = $0 }, tool: { _ in
            XCTFail("Unexpected file access")
            return ToolResult(id: "", output: "", success: false)
        })
        let prompt = Prompt(Conversation(provider: .api), turn: Exchange(question: "hello"))
        for model in ["partial", "quota"] {
            let api = Responses(key: "stub", model: model)
            do {
                _ = try await api.answer(prompt, hooks: hooks, session: session())
                XCTFail("Unfinished stream accepted")
            } catch {
                XCTAssertTrue(error.userMessage.contains(model == "partial" ? "끊겼어요" : "한도"))
            }
        }
        XCTAssertEqual(progress, "첫 문장")
    }
}
