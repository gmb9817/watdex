import SwiftUI
import WatchKit

struct SettingsView: View {
    @EnvironmentObject private var model: WatchModel
    @EnvironmentObject private var nav: Navigation

    var body: some View {
        SheetPage(title: "기기 설정") {
            MenuRow(title: "배터리 절약", detail: model.saver ? "켬" : "끔", symbol: "leaf", color: model.saver ? .watMint : .muted) {
                model.saver.toggle()
            }.accessibilityValue(model.saver ? "켬" : "끔")
            MenuRow(title: "대화 권한", detail: model.access, symbol: "lock.shield") { nav.show(.access) }
            MenuRow(title: "기기 연결", detail: model.configured(model.provider) ? model.provider.label : "연결 안 됨", symbol: "link") {
                nav.show(.configure)
            }
            MenuRow(title: "노트북 도구", symbol: "laptopcomputer") { nav.show(.tools) }
            MenuRow(title: "실행 정보", symbol: "info.circle") { nav.show(.about) }
            Explanation("화면, 소리, Bluetooth는 Apple Watch의 설정 앱에서 변경하세요.")
        }
    }
}

struct AccessView: View {
    @EnvironmentObject private var model: WatchModel
    @EnvironmentObject private var nav: Navigation
    var body: some View {
        SheetPage(title: "대화 권한") {
            Explanation(model.access + " 사용 중", .watMint)
            Explanation("읽기 전용 대화는 도구를 사용하지 않아요.")
            Explanation("전체 접근을 켜면 AI가 이 앱의 워치 파일을 읽고 만들거나 덮어쓸 수 있어요. 파일 내용이 모델에 전송되며 저장 전 추가 확인은 없어요.", .warning)
            if model.filesAllowed { Explanation("읽기 전용으로 바꾸면 파일 권한이 있는 진행 중인 대화가 중지돼요.") }
            Explanation("노트북 작업 권한은 그대로예요. 파일 화면에서 편집한 내용은 직접 적용해야 저장돼요.")
            ActionButton(model.filesAllowed ? "읽기 전용" : "전체 접근 허용", "lock.shield",
                         tint: model.filesAllowed ? .watMint : .warning) {
                model.filesAllowed.toggle()
                nav.back()
            }
        }
    }
}

struct AboutView: View {
    var body: some View {
        SheetPage(title: "실행 정보") {
            EmptyState(symbol: "terminal", title: "Watdex", detail: "Apple Watch · 1.0")
            Explanation("watchOS " + WKInterfaceDevice.current().systemVersion)
            Explanation("기록과 파일은 이 워치에 보관돼요. 앱 삭제 전 중요한 내용을 옮겨 주세요.")
            Explanation("답장에는 최근 문답 최대 12개를 함께 보내요. 배터리 절약을 켜면 실시간 답변을 덜 자주 갱신해요.")
            Explanation("워치에서 시스템 명령은 실행하지 않아요.")
        }
    }
}

struct ConnectionView: View {
    @EnvironmentObject private var model: WatchModel
    @EnvironmentObject private var nav: Navigation
    var body: some View {
        SheetPage(title: "기기 연결") {
            Explanation("새 대화에 쓸 방식을 선택하세요.", .watMint)
            MenuRow(title: "노트북 Codex", detail: model.connection?.host ?? "ChatGPT 로그인", symbol: "laptopcomputer") {
                nav.show(model.connection == nil ? .pair : .login)
            }
            Explanation("Mac이나 PC에서 Watdex를 실행해 두세요.")
            MenuRow(title: "워치 단독", detail: model.hasKey ? model.model : "개인 API 키", symbol: "applewatch") {
                nav.show(.api)
            }
            Explanation("노트북 없이 사용해요. OpenAI API 요금이 별도로 부과돼요.")
            if model.configured(model.provider) { Explanation("현재 · \(model.provider.label)", .watMint) }
        }
    }
}

struct PairView: View {
    @EnvironmentObject private var model: WatchModel
    @EnvironmentObject private var nav: Navigation
    @State private var host = ""
    @State private var pin: String?
    @State private var code = ""
    @State private var busy = false
    @State private var failure: String?

    var body: some View {
        SheetPage(title: "노트북 연결") {
            if let pin {
                Explanation(host)
                Text(Connection.shortPin(pin)).font(.system(.headline, design: .monospaced))
                    .minimumScaleFactor(0.72).lineLimit(1).foregroundStyle(Color.watMint).privacySensitive()
                Explanation("노트북과 위 지문이 같을 때만 6자리 코드를 입력하세요.")
                SecureField("연결 코드", text: $code).privacySensitive().disabled(busy)
                if let failure { Explanation(failure, .warning) }
                if busy { ProgressView() }
                else {
                    ActionButton("지문 확인 · 연결", "link") { connect(pin) }
                        .disabled(code.count != 6 || !code.allSatisfy(\.isNumber))
                    ActionButton("주소 변경", tint: .panel) { self.pin = nil; code = ""; failure = nil }
                }
            } else {
                Explanation("같은 Wi-Fi에서 Mac의 Watdex.command를 열고 표시된 IP 주소를 입력하세요.")
                TextField("192.168.0.10", text: $host).autocorrectionDisabled().disabled(busy)
                if let failure { Explanation(failure, .warning) }
                if busy { ProgressView() }
                else { ActionButton("주소 확인", "arrow.right") { discover() }.disabled(host.isEmpty) }
                Explanation("이미 등록된 워치가 있다면 컴퓨터에서 --pair로 다시 실행하세요.")
            }
        }.onAppear { if host.isEmpty { host = model.connection?.host ?? "" } }
    }

    private func discover() {
        busy = true
        failure = nil
        let address = host.filter { !$0.isWhitespace }
        host = address
        Task {
            defer { busy = false }
            do {
                let value = try await Bridge.discover(address)
                if let previous = model.connection,
                   let verified = try? await Bridge.reconnect(previous, host: address, pin: value) {
                    guard nav.path.last == .pair, model.connection == previous else { return }
                    try model.pair(verified)
                    done()
                    return
                }
                pin = value
            } catch { failure = error.userMessage }
        }
    }

    private func connect(_ pin: String) {
        busy = true
        failure = nil
        Task {
            defer { busy = false }
            do {
                try await model.pair(Bridge.pair(host: host, pin: pin, code: code))
                code = ""
                done()
            } catch { failure = error.userMessage }
        }
    }

    private func done() {
        guard nav.path.last == .pair else { return }
        nav.back()
        if nav.path.last != .login { nav.show(.login) }
    }
}

struct LoginView: View {
    @EnvironmentObject private var nav: Navigation
    @EnvironmentObject private var model: WatchModel
    @State private var account: Account?
    @State private var failure: String?
    @State private var forgetting = false

    var body: some View {
        SheetPage(title: "ChatGPT 로그인") {
            if let device = model.connection {
                Explanation(device.host + " · Codex", .watMint)
                if let failure { Explanation(failure, .warning) }
                if model.checking { ProgressView() }
                else if account?.loggedIn == true {
                    Explanation("노트북의 로그인 계정을 사용해요.")
                    ActionButton("워치 대화", "checkmark") {
                        model.provider = .bridge
                        nav.path = [.history]
                    }
                    ActionButton("노트북 작업", tint: .panel) { nav.path = [.laptop] }
                } else if let account, account.validLogin, let url = account.verificationUrl, let code = account.userCode {
                    Explanation("휴대폰에서 아래 주소를 열고 직접 입력하세요.")
                    Text(verbatim: url.absoluteString).font(.footnote).fixedSize(horizontal: false, vertical: true)
                    Text(verbatim: code).font(.system(.title3, design: .monospaced).bold()).privacySensitive()
                        .foregroundStyle(Color.watMint).lineLimit(1).minimumScaleFactor(0.65)
                    Explanation("노트북의 Codex에 로그인돼요. 코드는 공유하지 마세요.")
                    ActionButton("로그인 확인") { Task { await check() } }
                    ActionButton("코드 다시 받기", tint: .panel) { Task { await check(true) } }
                } else {
                    if account?.loggedIn == false {
                        Explanation("컴퓨터의 Codex에 로그인하려면 기기 코드를 받으세요.")
                        ActionButton("코드 받기", "key") { Task { await check(true) } }
                    }
                    ActionButton("다시 확인", "arrow.clockwise", tint: .panel) { Task { await check() } }
                }
                MenuRow(title: "다시 연결", detail: "주소 · 기기 변경", symbol: "link") { nav.show(.pair) }
                ActionButton("연결 삭제", tint: .panel) { forgetting = true }
            } else {
                ActionButton("노트북 연결", "link") { nav.show(.pair) }
            }
        }
        .task { if model.connection != nil { await check() } }
        .alert("연결 삭제", isPresented: $forgetting) {
            Button("삭제", role: .destructive) {
                do { try model.forget(.bridge); nav.back() } catch { failure = error.userMessage }
            }
            Button("취소", role: .cancel) {}
        } message: { Text("이 워치의 연결 정보를 지워요. 노트북은 로그인된 상태로 남아요.") }
    }

    private func check(_ login: Bool = false) async {
        failure = nil
        do {
            let state = try await model.check(startLogin: login)
            if !state.loggedIn && !login && account?.validLogin == true {
                failure = "승인 후 다시 확인하세요."
            } else { account = state }
        } catch { failure = error.userMessage }
    }
}

struct APISettingsView: View {
    @EnvironmentObject private var model: WatchModel
    @EnvironmentObject private var nav: Navigation
    @State private var key = ""
    @State private var name = ""
    @State private var failure: String?
    @State private var forgetting = false
    var body: some View {
        SheetPage(title: "워치 단독") {
            Explanation("개인 OpenAI API 키를 이 워치의 키체인에 저장해요. ChatGPT 구독과 별도로 과금돼요.")
            SecureField(model.hasKey ? "키 변경 (선택)" : "sk-…", text: $key).privacySensitive()
            Explanation("모델", .watMint)
            TextField("모델 이름", text: $name).autocorrectionDisabled()
            if let failure { Explanation(failure, .warning) }
            ActionButton("저장 및 사용", "checkmark") {
                do {
                    try model.setKey(key, model: name)
                    key = ""
                    nav.path = [.history]
                } catch { failure = error.userMessage }
            }.disabled((!model.hasKey && key.isEmpty) || name.isEmpty)
            if model.hasKey {
                ActionButton("키 삭제", tint: .panel) { forgetting = true }
            }
            Explanation("키는 api.openai.com에만 보내요. iPhone의 Apple Watch 키보드로 붙여넣을 수 있어요.")
        }.onAppear { name = model.model }
        .alert("API 키를 삭제할까요?", isPresented: $forgetting) {
            Button("삭제", role: .destructive) {
                do { try model.forget(.api); nav.back() } catch { failure = error.userMessage }
            }
            Button("취소", role: .cancel) {}
        }
    }
}
