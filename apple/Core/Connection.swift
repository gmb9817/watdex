import Foundation
import CryptoKit
import Security

struct Connection: Codable, Equatable {
    let host, pin, token: String

    static func validHost(_ host: String) -> Bool {
        // SwiftPM exercises the HTTPS bridge on the Mac in both build configurations.
        #if os(macOS) || (DEBUG && targetEnvironment(simulator))
        if host == "127.0.0.1" { return true }
        #endif
        let parts = host.components(separatedBy: ".")
        let ip = parts.compactMap { UInt8($0) }
        guard parts.count == 4, ip.count == 4, ip.map({ String($0) }) == parts else { return false }
        return ip[0] == 10 || (ip[0] == 192 && ip[1] == 168) || (ip[0] == 172 && (16...31).contains(ip[1]))
    }

    static func shortPin(_ pin: String) -> String {
        let hex = Array(pin.prefix(12).uppercased())
        return stride(from: 0, to: hex.count, by: 4).map { String(hex[$0..<min($0+4, hex.count)]) }.joined(separator: " ")
    }
}

enum Vault {
    private static func query(_ field: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: (Bundle.main.bundleIdentifier ?? "Watdex") + ".access",
         kSecAttrAccount as String: field]
    }

    static func get<T: Decodable>(_ field: String) -> T? {
        var request = query(field)
        request[kSecReturnData as String] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    static func save<T: Encodable>(_ field: String, _ value: T) throws {
        let request = query(field)
        let values: [String: Any] = [kSecValueData as String: try JSONEncoder().encode(value),
                                     kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly]
        var status = SecItemUpdate(request as CFDictionary, values as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(request.merging(values) { _, new in new } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw WatchError("워치 키체인에 저장하지 못했어요.") }
    }

    static func remove(_ field: String) throws {
        let status = SecItemDelete(query(field) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw WatchError("워치 키체인에서 삭제하지 못했어요.")
        }
    }
}

// Only the local bridge uses certificate pinning. Discovery cancels at the TLS handshake
// before sending any HTTP data. API requests always use the system trust store.
final class SessionGuard: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    let pin: String?
    private let lock = NSLock()
    private var observed: String?
    var fingerprint: String? { lock.withLock { observed } }

    init(pin: String? = nil) { self.pin = pin }

    func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.urlCache = nil
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        config.waitsForConnectivity = false
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard let pin else { return completionHandler(.performDefaultHandling, nil) }
        let challengeSpace = challenge.protectionSpace
        guard challengeSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challengeSpace.serverTrust,
              let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate], let leaf = chain.first else {
            return completionHandler(.cancelAuthenticationChallenge, nil)
        }
        let hash = SHA256.hash(data: SecCertificateCopyData(leaf) as Data).map { String(format: "%02x", $0) }.joined()
        lock.withLock { observed = hash }
        guard pin == hash else { return completionHandler(.cancelAuthenticationChallenge, nil) }
        completionHandler(.useCredential, URLCredential(trust: trust))
    }
}

struct Account: Decodable {
    let loggedIn: Bool
    var verificationUrl: URL?
    var userCode: String?
    var validLogin: Bool {
        guard let url = verificationUrl, safeLink(url), url.scheme == "https", url.port == nil,
              let host = url.host, ["auth.openai.com", "chatgpt.com"].contains(host),
              let code = userCode, !code.isEmpty else { return false }
        return true
    }
}

struct LaptopList: Decodable {
    let items: [LaptopThread]
}
struct LaptopThread: Decodable, Identifiable, Hashable {
    var id: String { ref }
    let ref, title: String
    let updated: TimeInterval
}

struct LaptopDetail: Decodable {
    let state, summary: String
    let previous: [History]
    var stateLabel: String {
        switch state {
        case "completed": return "완료"
        case "inProgress": return "작업 중"
        case "failed": return "실패"
        case "interrupted": return "중단"
        default: return "상태 미확인"
        }
    }
}
struct LaptopStatus: Decodable { let ram, minutes: Int }
struct Receipt: Decodable { var bell, queued: Bool? }

struct ProgressReply: Decodable {
    let revision: Int
    let text: String
    let done: Bool
    let error: String?
    let tool: ToolCall?
}

final class Bridge {
    private let connection: Connection
    private let delegate: SessionGuard
    private let session: URLSession
    private let port: Int

    init(_ connection: Connection, port: Int = 37842) {
        self.connection = connection
        self.port = port
        delegate = SessionGuard(pin: connection.pin)
        session = delegate.session()
    }

    deinit { session.invalidateAndCancel() }

    private static func endpoint(_ host: String, _ port: Int, _ route: String) throws -> URL {
        guard Connection.validHost(host), let url = URL(string: "https://\(host):\(port)/\(route)") else {
            throw WatchError("노트북의 사설 IP 주소를 입력하세요.")
        }
        return url
    }

    static func discover(_ host: String, port: Int = 37842) async throws -> String {
        let guardDelegate = SessionGuard(pin: "")
        let session = guardDelegate.session()
        defer { session.invalidateAndCancel() }
        let req = URLRequest(url: try endpoint(host, port, "probe"), timeoutInterval: 8)
        _ = try? await session.data(for: req)
        guard let fingerprint = guardDelegate.fingerprint else { throw WatchError("노트북의 주소, Wi-Fi와 Watdex 실행 여부를 확인하세요.") }
        return fingerprint
    }

    static func pair(host: String, pin: String, code: String, port: Int = 37842) async throws -> Connection {
        struct Token: Decodable { let token: String }
        let client = Bridge(Connection(host: host, pin: pin, token: ""), port: port)
        let reply: Token = try await client.post("pair", ["code": code])
        return Connection(host: host, pin: pin, token: reply.token)
    }

    static func reconnect(_ previous: Connection, host: String, pin: String, port: Int = 37842) async throws -> Connection {
        guard previous.pin == pin else { throw WatchError.server("pair") }
        let candidate = Connection(host: host, pin: pin, token: previous.token)
        let _: LaptopStatus = try await Bridge(candidate, port: port).post("status")
        return candidate
    }

    func post<T: Decodable>(_ route: String, _ body: [String: Any] = [:]) async throws -> T {
        try await request(route, data: JSONSerialization.data(withJSONObject: body))
    }

    private func request<T: Decodable>(_ route: String, data: Data) async throws -> T {
        let timeout: TimeInterval
        switch route {
        case "status", "pair", "bell", "start", "cancel": timeout = 10
        case "poll": timeout = 15
        default: timeout = 35
        }
        var req = URLRequest(url: try Self.endpoint(connection.host, port, route), timeoutInterval: timeout)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if route != "pair" { req.setValue("Bearer " + connection.token, forHTTPHeaderField: "Authorization") }
        req.httpBody = data
        let result: (Data, URLResponse)
        do { result = try await session.data(for: req) }
        catch {
            if let observed = delegate.fingerprint, observed != connection.pin {
                throw WatchError("노트북 인증서가 달라요. 연결을 확인하세요.")
            }
            throw error
        }
        guard (result.1 as? HTTPURLResponse)?.statusCode == 200 else {
            let error = try? JSONDecoder().decode([String: String].self, from: result.0)
            throw WatchError.server(error?["error"])
        }
        return try JSONDecoder().decode(T.self, from: result.0)
    }

    func cancel(_ id: UUID) async {
        let _: ProgressReply? = try? await post("cancel", ["id": id.uuidString])
    }

    struct Poll: Encodable {
        let id: UUID
        let after: Int?
        let result: ToolResult?
    }

    @MainActor func answer(_ prompt: Prompt, resume: Bool = false, hooks: AnswerHooks) async throws -> String {
        var revision: Int?
        var result: ToolResult?
        var attempts = 0
        var start = !resume
        while true {
            try Task.checkCancellation()
            if !start && !hooks.active() {
                try await Task.sleep(for: .milliseconds(700))
                continue
            }
            let reply: ProgressReply
            do {
                if start {
                    start = false
                    reply = try await request("start", data: JSONEncoder().encode(prompt))
                } else {
                    let poll = Poll(id: prompt.id, after: revision, result: result)
                    reply = try await request("poll", data: JSONEncoder().encode(poll))
                }
                attempts = 0
            } catch is URLError where attempts < 3 {
                // The server might have accepted the initial POST. Only query that exact id.
                attempts += 1
                try await Task.sleep(for: .seconds(attempts))
                continue
            }
            try Task.checkCancellation()
            if revision != reply.revision { hooks.progress(reply.text) }
            if let code = reply.error { throw WatchError.server(code) }
            if reply.done { return reply.text }
            revision = reply.revision
            result = reply.tool.map(hooks.tool)
            if result == nil { try await Task.sleep(for: .milliseconds(hooks.saver() ? 350 : 120)) }
        }
    }
}

@MainActor struct AnswerHooks {
    var active: () -> Bool
    var saver: () -> Bool
    var progress: (String) -> Void
    var tool: (ToolCall) -> ToolResult
}
