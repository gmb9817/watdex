import Foundation
import Combine

@MainActor
final class WatchModel: ObservableObject {
    @Published private(set) var chats: [Conversation] = []
    @Published private(set) var names: [String] = []
    @Published private(set) var connection: Connection?
    @Published private(set) var hasKey = false
    @Published var notice: String?
    @Published var provider: Provider { didSet { defaults.set(provider.rawValue, forKey: "provider") } }
    @Published var saver: Bool { didSet { defaults.set(saver, forKey: "saver") } }
    @Published var filesAllowed: Bool {
        didSet {
            defaults.set(filesAllowed, forKey: "fileAccess")
            if oldValue && !filesAllowed { stopFileTurns() }
        }
    }
    @Published var model: String { didSet { defaults.set(model, forKey: "model") } }
    @Published private(set) var loggedIn: Bool?
    @Published private(set) var checking = false
    @Published private(set) var disconnected: Set<UUID> = []
    private let defaults: UserDefaults
    private let archive: Archive
    let shelf: FileShelf
    private var tasks: [UUID: Task<Void, Never>] = [:]
    private(set) var bridge: Bridge?
    private var active = true
    private var apiKey: String?
    private var toolCache = [UUID: [String: ToolResult]]()
    var onComplete: (() -> Void)?

    init(directory: URL = URL.applicationSupportDirectory, defaults: UserDefaults = .standard, loadCredentials: Bool = true) {
        self.defaults = defaults
        self.provider = Provider(rawValue: defaults.string(forKey: "provider") ?? "") ?? .bridge
        self.saver = defaults.object(forKey: "saver") as? Bool ?? true
        self.filesAllowed = defaults.bool(forKey: "fileAccess")
        self.model = defaults.string(forKey: "model") ?? Responses.defaultModel
        self.shelf = FileShelf(directory: directory.appendingPathComponent("Files"))
        self.archive = Archive(directory: directory.appendingPathComponent("Chats"))
        if loadCredentials {
            self.connection = Vault.get("computer")
            self.apiKey = Vault.get("openai")
            hasKey = apiKey != nil
            if let connection { bridge = Bridge(connection) }
        }
        do {
            chats = try archive.load { notice = "손상된 대화를 건너뛰었어요." }
            for i in chats.indices where chats[i].pending {
                let id = chats[i].id
                if chats[i].provider == .bridge {
                    disconnected.insert(id)
                } else {
                    let j = chats[i].turns.count - 1
                    chats[i].turns[j].state = .interrupted
                    chats[i].turns[j].failure = "앱이 종료되어 답변이 중단됐어요."
                    try archive.save(chats[i])
                }
            }
        } catch { notice = "저장한 대화 일부를 읽지 못했어요." }
        if !filesAllowed { stopFileTurns() }
        refreshFiles()
    }

    func configured(_ source: Provider) -> Bool { source == .api ? hasKey : connection != nil }
    var access: String { filesAllowed ? "전체 접근" : "읽기 전용" }

    func pair(_ device: Connection) throws {
        try Vault.save("computer", device)
        if connection?.pin != device.pin || connection?.token != device.token {
            stopTurns(using: .bridge, reason: "노트북 연결이 바뀌어 작업을 중지했어요.")
        }
        connection = device
        bridge = Bridge(device)
        loggedIn = nil
        provider = .bridge
    }

    func setKey(_ key: String, model: String) throws {
        let id = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, id.count < 128, !id.contains(where: \.isWhitespace) else { throw WatchError("모델 이름을 확인하세요.") }
        if !key.isEmpty {
            let value = key.trimmingCharacters(in: .whitespacesAndNewlines)
            guard value.hasPrefix("sk-"), value.count >= 20, value.count <= 1024, !value.contains(where: \.isWhitespace) else {
                throw WatchError("개인 OpenAI API 키를 확인하세요.")
            }
            try Vault.save("openai", value)
            if value != apiKey { stopTurns(using: .api, reason: "API 키가 바뀌어 작업을 중지했어요.") }
            apiKey = value
            hasKey = true
        }
        guard hasKey else { throw WatchError("API 키를 입력하세요.") }
        self.model = id
        provider = .api
    }

    func forget(_ source: Provider) throws {
        stopTurns(using: source, reason: "연결을 삭제해 작업을 중지했어요.")
        if source == .bridge {
            try Vault.remove("computer")
            bridge = nil
            connection = nil
            loggedIn = nil
        } else {
            try Vault.remove("openai")
            apiKey = nil
            hasKey = false
        }
        if provider == source { provider = connection == nil && hasKey ? .api : .bridge }
    }

    @discardableResult
    func check(startLogin: Bool = false) async throws -> Account {
        guard let bridge, !checking else { throw WatchError.server("busy") }
        checking = true
        defer { checking = false }
        let account: Account = try await bridge.post(startLogin ? "login" : "account")
        guard bridge === self.bridge else { throw CancellationError() }
        loggedIn = account.loggedIn
        return account
    }

    func setActive(_ value: Bool) {
        active = value
        if value {
            for id in disconnected where tasks[id] == nil && bridge != nil { recheck(id) }
        } else {
            for chat in chats where chat.pending { persist(chat) }
        }
    }

    func refreshFiles() {
        do { names = try shelf.names() }
        catch { notice = "워치 파일을 확인할 수 없어요." }
    }

    func chat(_ id: UUID) -> Conversation? { chats.first { $0.id == id } }

    func send(_ question: String, to id: UUID, source: Provider) throws {
        let message = question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !message.isEmpty, message.utf16.count <= 2400 else { throw WatchError("1~2,400자로 입력하세요.") }
        var chat = chat(id) ?? Conversation(id: id, provider: source)
        guard configured(chat.provider) else { throw WatchError("기기 설정에서 \(chat.provider.label) 연결을 확인하세요.") }
        guard !chat.pending, tasks[id] == nil else { throw WatchError.server("busy") }
        let turn = Exchange(question: message, files: filesAllowed)
        chat.turns.append(turn)
        try archive.save(chat)
        chats.removeAll { $0.id == id }
        chats.insert(chat, at: 0)
        run(chat, turn: turn, resume: false)
    }

    func delete(_ snapshot: Conversation) throws {
        guard !snapshot.pending, chat(snapshot.id) == snapshot else { throw WatchError("대화가 바뀌었어요. 다시 확인하세요.") }
        try archive.delete(snapshot.id)
        chats.removeAll { $0.id == snapshot.id }
    }

    func recheck(_ id: UUID) {
        guard tasks[id] == nil, let chat = chat(id), chat.provider == .bridge, let turn = chat.turns.last,
              turn.state == .pending, bridge != nil else { return }
        run(chat, turn: turn, resume: true)
    }

    private func stopFileTurns() {
        for chat in chats where chat.pending && chat.turns.last?.files == true {
            stop(chat.id, reason: "파일 권한을 꺼서 작업을 중지했어요.")
        }
    }

    private func stopTurns(using source: Provider, reason: String) {
        for chat in chats where chat.provider == source && chat.pending { stop(chat.id, reason: reason) }
    }

    func stop(_ id: UUID, reason: String = "작업을 중지했어요.") {
        guard let chat = chat(id), chat.pending, let turn = chat.turns.last else { return }
        tasks[id]?.cancel()
        if chat.provider == .bridge, let bridge { Task { await bridge.cancel(turn.id) } }
        finish(id, turn: turn.id, error: reason)
    }

    private func run(_ chat: Conversation, turn: Exchange, resume: Bool) {
        let id = chat.id
        disconnected.remove(id)
        let prompt = Prompt(chat, turn: turn)
        tasks[id] = Task {
            do {
                let answer = try await answer(prompt, source: chat.provider, chatID: id, resume: resume)
                try Task.checkCancellation()
                finish(id, turn: turn.id, text: answer)
            } catch {
                guard !Task.isCancelled else { return }
                if error is URLError, chat.provider == .bridge {
                    self.tasks[id] = nil
                    self.disconnected.insert(id)
                } else {
                    finish(id, turn: turn.id, error: error.userMessage)
                }
            }
        }
    }

    func edit(_ file: WatchFile, instruction: String, source: Provider) async throws -> String {
        let prompt = Prompt(edit: file.text, instruction: instruction)
        let editBridge = source == .bridge ? bridge : nil
        defer {
            if Task.isCancelled, let editBridge { Task { await editBridge.cancel(prompt.id) } }
        }
        let replacement = try await answer(prompt, source: source, chatID: nil, resume: false)
        try Task.checkCancellation()
        try WatchFile.validate(replacement)
        return replacement
    }

    private func answer(_ prompt: Prompt, source: Provider, chatID: UUID?, resume: Bool) async throws -> String {
        try Task.checkCancellation()
        let hooks = AnswerHooks(active: { self.active }, saver: { self.saver }, progress: { text in
            guard self.active, let id = chatID, let i = self.chats.firstIndex(where: { $0.id == id }),
                  self.chats[i].turns.last?.id == prompt.id, self.chats[i].pending else { return }
            let j = self.chats[i].turns.count - 1
            self.chats[i].turns[j].answer = text
        }, tool: { call in
            let permitted = self.filesAllowed && prompt.mode == "files" && !Task.isCancelled
            guard permitted else { return self.shelf.perform(call, permitted: false) }
            if let cached = self.toolCache[prompt.id]?[call.id] { return cached }
            let result = self.shelf.perform(call, permitted: permitted)
            self.toolCache[prompt.id, default: [:]][call.id] = result
            if result.success && call.name == "write_watch_file" { self.refreshFiles() }
            return result
        })
        switch source {
        case .api:
            guard let apiKey else { throw WatchError("API 키를 설정하세요.") }
            return try await Responses(key: apiKey, model: model).answer(prompt, hooks: hooks)
        case .bridge:
            guard let bridge else { throw WatchError.server("pair") }
            return try await bridge.answer(prompt, resume: resume, hooks: hooks)
        }
    }

    private func finish(_ id: UUID, turn: UUID, text: String? = nil, error: String? = nil) {
        guard let i = chats.firstIndex(where: { $0.id == id }), chats[i].pending, chats[i].turns.last?.id == turn else { return }
        let j = chats[i].turns.count - 1
        if let text { chats[i].turns[j].answer = text }
        chats[i].turns[j].state = error == nil ? .complete : .interrupted
        chats[i].turns[j].failure = error
        tasks[id] = nil
        toolCache[turn] = nil
        disconnected.remove(id)
        persist(chats[i])
        if active && error == nil { onComplete?() }
    }

    private func persist(_ chat: Conversation) {
        do { try archive.save(chat) } catch { notice = "대화 저장 실패. 워치 여유 공간을 확인하세요." }
    }
}

extension Error {
    var userMessage: String {
        if let e = self as? WatchError { return e.message }
        if self is URLError { return "연결이 끊겼어요. 네트워크와 노트북 상태를 확인하세요." }
        if self is CancellationError { return "작업을 중지했어요." }
        return "작업을 완료하지 못했어요. 다시 확인하세요."
    }
}

#if DEBUG && targetEnvironment(simulator)
extension WatchModel {
    static func sample() -> WatchModel {
        let prefs = UserDefaults(suiteName: "WatdexOfflinePreview")!
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let app = WatchModel(directory: temporary, defaults: prefs, loadCredentials: false)
        app.provider = .api
        app.hasKey = true
        app.filesAllowed = true
        app.chats = [("주간 리포트", 12.0), ("러닝 기록 요약", 300.0), ("워치 배터리", 7200.0)].map { topic, age in
            var chat = Conversation(provider: .api)
            chat.turns = [Exchange(question: topic, answer: "어떤 내용을 확인할까?", state: .complete, date: Date().addingTimeInterval(-age))]
            return chat
        }
        app.chats[0].turns[0].state = .pending
        app.chats[1].name = "러닝 기록 요약"
        app.chats[1].turns = [Exchange(question: "오늘 얼마나 달렸어?", answer: "## 오늘의 러닝\n\n**5.2 km** 달렸어.\n평균 페이스는 `5:40/km`야.", state: .complete, date: Date().addingTimeInterval(-300))]
        _ = try? app.shelf.save(name: "run.txt", text: "오늘의 러닝\n5.2 km · 5:40/km", revision: "new")
        for chat in app.chats { try? app.archive.save(chat) }
        app.refreshFiles()
        return app
    }
}
#endif
