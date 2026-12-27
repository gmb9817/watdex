import XCTest
@testable import WatdexCore

final class BridgeTests: XCTestCase {
    struct ServerInfo: Decodable {
        let code, pin: String
        let port: Int
    }

    @MainActor
    func testPinnedHTTPSWithNode() async throws {
        let apple = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let helper = Process()
        helper.currentDirectoryURL = apple
        helper.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        helper.arguments = ["node", "-e", """
            const {createBridge} = require('./Bridge/server.cjs');
            const {server, code, pin} = createBridge({root:process.argv[1]});
            server.listen(0, '127.0.0.1', () => console.log(JSON.stringify({code,pin,port:server.address().port})));
            setTimeout(() => process.exit(1), 120000).unref();
            """, tmp.path]
        let pipe = Pipe()
        helper.standardOutput = pipe
        try helper.run()
        defer {
            if helper.isRunning { helper.terminate() }
            helper.waitUntilExit()
            try? FileManager.default.removeItem(at: tmp)
        }
        let server = try JSONDecoder().decode(ServerInfo.self, from: pipe.fileHandleForReading.availableData)
        let host = "127.0.0.1"
        let pin = try await Bridge.discover(host, port: server.port)
        XCTAssertEqual(pin, server.pin)
        do {
            _ = try await Bridge.pair(host: host, pin: "wrong", code: server.code, port: server.port)
            XCTFail("Unexpected certificate accepted")
        } catch { XCTAssertEqual(error as? WatchError, WatchError("노트북 인증서가 달라요. 연결을 확인하세요.")) }
        let connection = try await Bridge.pair(host: host, pin: pin, code: server.code, port: server.port)
        do {
            _ = try await Bridge.pair(host: host, pin: pin, code: server.code, port: server.port)
            XCTFail("Pairing code replayed")
        } catch { XCTAssertEqual(error as? WatchError, WatchError.server("expired")) }
        let bridge = Bridge(connection, port: server.port)
        let status: LaptopStatus = try await bridge.post("status")
        XCTAssertTrue((0...100).contains(status.ram))
        let moved = Connection(host: "192.168.1.15", pin: pin, token: connection.token)
        let verified = try await Bridge.reconnect(moved, host: host, pin: pin, port: server.port)
        XCTAssertEqual(verified, connection)
        for stale in [Connection(host: host, pin: "wrong", token: connection.token),
                      Connection(host: host, pin: pin, token: "revoked")] {
            do {
                _ = try await Bridge.reconnect(stale, host: host, pin: pin, port: server.port)
                XCTFail("Unverified address change accepted")
            } catch { XCTAssertEqual(error as? WatchError, WatchError.server("pair")) }
        }
        guard ProcessInfo.processInfo.environment["WATDEX_LIVE_TEST"] == "1" else { return }
        let account: Account = try await bridge.post("account")
        XCTAssertTrue(account.loggedIn)
        let shelf = FileShelf(directory: tmp.appendingPathComponent("files"))
        var calls = [String]()
        let hooks = AnswerHooks(active: { true }, saver: { true }, progress: { _ in }, tool: {
            calls.append($0.name)
            return shelf.perform($0, permitted: true)
        })
        let turn = Exchange(question: "Save exactly '5.2 km' without quotes to run.txt. Read it back to verify, then reply only with its content.", files: true)
        let prompt = Prompt(Conversation(provider: .bridge), turn: turn)
        let answer = try await bridge.answer(prompt, hooks: hooks)
        XCTAssertTrue(calls.contains("write_watch_file"))
        XCTAssertTrue(calls.contains("read_watch_file"))
        XCTAssertTrue(answer.contains("5.2 km"))
        XCTAssertEqual(try shelf.read("run.txt").text.trimmingCharacters(in: .whitespacesAndNewlines), "5.2 km")
        let saved = try await bridge.answer(prompt, resume: true, hooks: hooks)
        XCTAssertEqual(answer, saved)
        let before = try shelf.read("run.txt")
        let edit = Prompt(edit: before.text, instruction: "Replace 5.2 with 7.5")
        let proposal = try await bridge.answer(edit, hooks: hooks)
        XCTAssertTrue(proposal.contains("7.5"))
        XCTAssertEqual(try shelf.read("run.txt"), before)
    }
}
