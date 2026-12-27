import SwiftUI
import WatchKit

struct LaptopView: View {
    @EnvironmentObject private var model: WatchModel
    @EnvironmentObject private var nav: Navigation
    @State private var items = [LaptopThread]()
    @State private var loading = false
    @State private var failure: String?

    var body: some View {
        VStack(spacing: 4) {
            Heading(title: "노트북", symbol: "arrow.clockwise", hint: "작업 새로고침") { Task { await refresh() } }
            ScrollView {
                LazyVStack(spacing: 4) {
                    if loading { ProgressView("작업 불러오는 중") }
                    else if model.bridge == nil {
                        EmptyState(symbol: "laptopcomputer", title: "노트북 연결", detail: "최근 Codex 작업을 이어가세요.")
                        ActionButton("기기 연결", "link") { nav.show(.pair) }
                    } else if let failure {
                        Explanation(failure, .warning)
                        ActionButton("연결 확인", tint: .panel) { nav.show(.login) }
                    } else if items.isEmpty { EmptyState(symbol: "tray", title: "최근 작업 없음") }
                    else {
                        ForEach(items) { item in
                            MenuRow(title: item.title, detail: age(Date(timeIntervalSince1970: item.updated)), symbol: "bubble.left") {
                                nav.show(.task(item))
                            }
                        }
                    }
                }
            }
            ActionButton("PC 상태", "laptopcomputer", tint: .panel) { nav.show(.tools) }
        }.task { if items.isEmpty { await refresh() } }
    }

    private func refresh() async {
        guard let bridge = model.bridge, !loading else { return }
        loading = true
        failure = nil
        defer { loading = false }
        do {
            let response: LaptopList = try await bridge.post("v2/recent")
            items = response.items
        } catch { failure = error.userMessage }
    }
}

struct LaptopTaskView: View {
    let item: LaptopThread
    @EnvironmentObject private var model: WatchModel
    @State private var detail: LaptopDetail?
    @State private var failure: String?
    @State private var loading = false
    @State private var draft: Draft?
    @State private var queued = false
    @State private var uncertain = false

    var body: some View {
        VStack(spacing: 4) {
            Heading(title: "노트북 작업", symbol: "arrow.clockwise", hint: "작업 새로고침") { Task { await read() } }
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text(verbatim: item.title).font(.headline)
                    if let failure { Explanation(failure, .warning) }
                    if queued { Explanation("대기열에 추가했어요. 실행 여부는 노트북에서 확인하세요.", .watMint) }
                    if uncertain { Explanation("중복 전송을 막기 위해 노트북의 대기열을 확인하세요.", .warning) }
                    if loading { ProgressView() }
                    else if let detail {
                        Explanation(detail.stateLabel, .watMint)
                        Text(verbatim: detail.summary.isEmpty ? "저장된 답변이 없어요." : detail.summary)
                        ForEach(detail.previous.indices, id: \.self) { i in
                            Divider()
                            Explanation(detail.previous[i].question, .watMint)
                            Text(verbatim: detail.previous[i].answer).font(.footnote)
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            if detail != nil && !loading && !uncertain && failure == nil {
                HStack(spacing: 6) {
                    ActionButton("답장", "mic") { dictate { draft = Draft(text: $0) } }
                    RoundAction(symbol: "keyboard", title: "키보드 입력") { draft = Draft() }
                }
            }
        }.task { await read() }
        .sheet(item: $draft) { entry in
            Composer(entry, title: "노트북 답장", target: "\(item.title)\n노트북의 작업 권한으로 실행될 수 있어요.",
                     button: "대기열 추가", limit: 450) { value in
                guard let bridge = model.bridge else { throw WatchError.server("pair") }
                guard !value.unicodeScalars.contains(where: { $0.value < 32 }) else { throw WatchError("한 줄로 입력하세요.") }
                guard !uncertain else { throw WatchError("노트북에서 전송 상태를 먼저 확인하세요.") }
                do {
                    let receipt: Receipt = try await bridge.post("v2/queue", [
                        "message": value, "confirmed": true, "ref": item.ref, "requestId": entry.id.uuidString
                    ])
                    guard receipt.queued == true else { throw WatchError.server("failed") }
                    queued = true
                } catch {
                    uncertain = true
                    throw WatchError("\(error.userMessage) 대기열을 확인한 뒤 다시 시도하세요.")
                }
            }
        }
    }

    private func read() async {
        guard let bridge = model.bridge, !loading else { return }
        loading = true
        failure = nil
        defer { loading = false }
        do { detail = try await bridge.post("v2/read", ["ref": item.ref]) }
        catch { failure = error.userMessage }
    }
}

struct ToolsView: View {
    @EnvironmentObject private var nav: Navigation
    @EnvironmentObject private var model: WatchModel
    @State private var status: LaptopStatus?
    @State private var response: String?
    @State private var loading = false
    @State private var ring = false

    var body: some View {
        VStack(spacing: 4) {
            Heading(title: "PC 상태", symbol: "arrow.clockwise", hint: "상태 확인") { Task { await check() } }
            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    if let response { Explanation(response, .watMint) }
                    if loading { ProgressView() }
                    if let status {
                        Text("메모리 \(status.ram)%").font(.headline)
                        Explanation("부팅 후 \(status.minutes / 60)시간 \(status.minutes % 60)분")
                    }
                    if model.bridge != nil {
                        MenuRow(title: "노트북 찾기", symbol: "speaker.wave.2") { ring = true }
                    } else { ActionButton("노트북 연결", "link") { nav.show(.pair) } }
                    Explanation("“워치 배터리”, “지금 몇 시야”, “노트북 상태”, “노트북 찾아줘”")
                }
            }
            ActionButton("말하기", "mic") { dictate { handle(VoiceCommand($0)) } }
        }
        .task { await check() }
        .alert("노트북 찾기", isPresented: $ring) {
            Button("신호음 재생") { Task { await play() } }
            Button("취소", role: .cancel) {}
        } message: { Text("현재 노트북 음량으로 소리를 재생할까요?") }
    }

    private func handle(_ command: VoiceCommand) {
        switch command {
        case .bell: if model.bridge != nil { ring = true } else { response = "노트북을 연결하세요." }
        case .battery:
            let watch = WKInterfaceDevice.current()
            watch.isBatteryMonitoringEnabled = true
            let level = Int((watch.batteryLevel * 100).rounded())
            watch.isBatteryMonitoringEnabled = false
            response = level < 0 ? "배터리를 확인할 수 없어요." : "워치 배터리 \(level)%"
        case .time:
            response = Date().formatted(.dateTime.locale(Locale(identifier: "ko_KR")).month().day().weekday().hour().minute())
        case .status: Task { await check() }
        case .help: response = "아래 명령 중 하나를 말해 보세요."
        }
    }

    private func check() async {
        guard let bridge = model.bridge else { response = "연결 안 됨"; return }
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            status = try await bridge.post("status")
            response = "노트북 연결됨"
        } catch { status = nil; response = error.userMessage }
    }

    private func play() async {
        guard let bridge = model.bridge else { return }
        do {
            let result: Receipt = try await bridge.post("bell", ["confirmed": true])
            response = result.bell == true ? "신호음을 재생했어요." : "재생할 수 없어요."
        } catch { response = error.userMessage }
    }
}
