import Foundation

struct WatchError: LocalizedError, Equatable {
    let message: String
    var errorDescription: String? { message }
    init(_ message: String) { self.message = message }

    static func server(_ code: String?) -> Self {
        switch code {
        case "code": return Self("연결 코드가 맞지 않아요.")
        case "expired": return Self("코드가 만료됐어요. 컴퓨터에서 --pair로 다시 실행하세요.")
        case "pair", "denied": return Self("기기 설정에서 노트북을 다시 연결하세요.")
        case "login": return Self("기기 설정에서 ChatGPT 로그인을 확인하세요.")
        case "isolation": return Self("대화 권한을 확인할 수 없어요. Codex CLI 버전을 확인하세요.")
        case "missing": return Self("서버에 결과가 없어요. 자동으로 다시 보내지 않았어요.")
        case "busy", "wait": return Self("잠시 후 다시 시도하세요.")
        case "refresh": return Self("노트북 목록을 새로고침한 뒤 다시 선택하세요.")
        case "audio": return Self("노트북에서 소리를 재생할 수 없어요.")
        case "duplicate": return Self("이미 보낸 지시예요. 노트북에서 확인하세요.")
        case "cancelled": return Self("작업을 중지했어요.")
        case "timeout": return Self("작업 시간이 초과됐어요.")
        case "size", "tooLong": return Self("메시지가 너무 길어요.")
        case "failed": return Self("답변이 중단됐어요. 노트북의 Codex 상태를 확인하세요.")
        default: return Self("Codex에 연결할 수 없어요. 노트북과 로그인을 확인하세요.")
        }
    }
}

enum Provider: String, Codable {
    case bridge, api
    var label: String { self == .bridge ? "노트북 Codex" : "워치 단독 · API" }
}

struct Exchange: Identifiable, Codable, Equatable {
    enum State: String, Codable { case pending, complete, interrupted }
    var id = UUID()
    let question: String
    var answer = ""
    var state: State = .pending
    var failure: String?
    var files = false
    var date = Date()
}

struct Conversation: Identifiable, Codable, Equatable {
    var id = UUID()
    let provider: Provider
    var turns: [Exchange] = []
    var name: String?
    var title: String {
        if let name, !name.isEmpty { return name }
        let s = turns.first?.question.split(whereSeparator: \.isWhitespace).joined(separator: " ") ?? ""
        return s.count > 38 ? String(s.prefix(37)) + "…" : s
    }
    var updated: Date { turns.last?.date ?? .distantPast }
    var pending: Bool { turns.last?.state == .pending }
    // Keep the complete transcript locally. Only recent successful exchanges leave the watch.
    var context: [History] {
        var items = [History]()
        var budget = 36_000
        for turn in turns.reversed() where turn.state == .complete {
            let question = String(turn.question.prefix(2400))
            let answer = String(turn.answer.prefix(6000))
            budget -= question.utf8.count + answer.utf8.count
            guard budget >= 0, items.count < 12 else { break }
            items.append(History(question: question, answer: answer))
        }
        return items.reversed()
    }
}

struct History: Codable {
    let question, answer: String
}

struct Prompt: Codable {
    let id: UUID
    let mode: String
    let question: String
    let history: [History]
    var document: String?

    init(_ chat: Conversation, turn: Exchange) {
        id = turn.id
        mode = turn.files ? "files" : "chat"
        question = turn.question
        history = chat.context
    }
    init(edit text: String, instruction: String) {
        id = UUID()
        mode = "edit"
        question = instruction
        history = []
        document = text
    }
}

struct ToolCall: Decodable {
    let id, name, arguments: String
}

struct ToolResult: Codable {
    let id: String
    let output: String
    let success: Bool
}

extension Data.WritingOptions {
    #if os(watchOS) && !targetEnvironment(simulator)
    // A reply may arrive after the watch locks. Permit a new archive write, but no
    // reopening a closed transcript or document until the watch is unlocked.
    static let transcriptProtection = Self.completeFileProtectionUnlessOpen
    static let documentProtection = Self.completeFileProtection
    #else
    // A locked development Mac can keep running XCTest and the watch simulator.
    static let transcriptProtection = Self.completeFileProtectionUntilFirstUserAuthentication
    static let documentProtection = Self.completeFileProtectionUntilFirstUserAuthentication
    #endif
}

struct Archive {
    let directory: URL

    func load(onFailure: () -> Void = {}) throws -> [Conversation] {
        let fs = FileManager.default
        try fs.createDirectory(at: directory, withIntermediateDirectories: true)
        let entries = try fs.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        var chats: [Conversation] = []
        for url in entries where url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url),
                  let chat = try? JSONDecoder().decode(Conversation.self, from: data),
                  chat.id.uuidString == url.deletingPathExtension().lastPathComponent,
                  !chat.turns.isEmpty else {
                onFailure()
                continue
            }
            chats.append(chat)
        }
        return chats.sorted { $0.updated > $1.updated }
    }

    func save(_ chat: Conversation) throws {
        guard !chat.turns.isEmpty else { return }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(chat).write(to: path(chat.id), options: [.atomic, .transcriptProtection])
    }

    func delete(_ id: UUID) throws { try FileManager.default.removeItem(at: path(id)) }

    private func path(_ id: UUID) -> URL {
        directory.appendingPathComponent(id.uuidString + ".json")
    }
}

enum VoiceCommand: Equatable {
    case battery, time, status, bell, help
    init(_ phrase: String) {
        let s = phrase.lowercased().replacingOccurrences(of: "[^가-힣a-z0-9]", with: "", options: .regularExpression)
        func matches(_ pattern: String) -> Bool { s.range(of: pattern, options: .regularExpression) != nil }
        if matches("말아|말고|마$|마라|마세요|안해|취소|그만|하지|꺼줘|끄기|중지|금지|중단|싫어|않|안돼|아니") {
            self = .help
        } else if matches("^(헤이)?(왓덱스야?|와트덱스야?|watdex야?)?(내)?(노트북|pc|피씨|피시|컴퓨터|신호음|벨|맥북)(을|를|에서)?(찾아|찾기|어디있어|어딨어|울려|소리내|소리울려|벨울려|신호음울려)(줘|주세요|봐)?$") {
            self = .bell
        } else if matches("배터리|밧데리|충전량") { self = .battery }
        else if matches("몇시|시간|날짜|며칠") { self = .time }
        else if matches("컴퓨터|노트북|맥북|pc|피시|피씨|상태|메모리|램|연결") { self = .status }
        else { self = .help }
    }
}

func age(_ date: Date, now: Date = Date()) -> String {
    let minutes = max(0, Int(now.timeIntervalSince(date) / 60))
    if minutes == 0 { return "방금" }
    if minutes < 60 { return "\(minutes)분 전" }
    if minutes < 1440 { return "\(minutes / 60)시간 전" }
    return "\(minutes / 1440)일 전"
}

func safeLink(_ url: URL) -> Bool {
    ["https", "http"].contains(url.scheme?.lowercased()) && url.host?.isEmpty == false &&
        url.user == nil && url.password == nil
}
