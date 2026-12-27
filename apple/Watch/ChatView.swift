import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var model: WatchModel
    @EnvironmentObject private var nav: Navigation
    @State private var removing: Conversation?
    @State private var quick: Draft?
    @State private var count = 15
    @State private var refresh = Date()

    var body: some View {
        VStack(spacing: 4) {
            Heading(title: "대화 목록", symbol: "arrow.clockwise", hint: "목록 새로고침") {
                refresh = Date()
                count = 15
                for id in model.disconnected { model.recheck(id) }
            }
            ScrollView {
                LazyVStack(spacing: 4) {
                    if model.chats.isEmpty {
                        if model.configured(model.provider) {
                            EmptyState(symbol: "bubble.left", title: "저장된 대화가 없어요", detail: "새 대화로 시작하세요.")
                        } else {
                            EmptyState(symbol: "terminal", title: "대화 시작하기", detail: "노트북의 ChatGPT 로그인 또는 개인 API 키로 연결하세요.")
                        }
                    }
                    ForEach(model.chats.prefix(count)) { chat in
                        let live = chat.pending
                        let waiting = model.disconnected.contains(chat.id)
                        let failed = chat.turns.last?.state == .interrupted
                        let state = waiting ? "연결 대기" : (live ? "작업 중" : (failed ? "중단" : ""))
                        MenuRow(title: chat.title, detail: (state.isEmpty ? "" : state + " · ") + age(chat.updated, now: max(refresh, Date())),
                                symbol: live ? "waveform" : "bubble.left",
                                color: waiting || failed ? .warning : (live ? .watMint : .muted)) {
                            if removing == nil { nav.show(.chat(chat.id)) }
                        }
                        .simultaneousGesture(LongPressGesture().onEnded { _ in
                            if live { model.notice = "작업이 끝난 뒤 삭제하세요." }
                            else { removing = chat }
                        })
                        .accessibilityAction(named: "대화 삭제") { if !live { removing = chat } }
                    }
                    if model.chats.count > count {
                        ActionButton("이전 대화 더 보기", tint: .panel) { count += 15 }
                    }
                }
            }
            if !model.configured(model.provider) {
                ActionButton("기기 연결", "link") { nav.show(.configure) }
            } else if model.provider == .bridge && model.loggedIn == false {
                ActionButton("ChatGPT 로그인") { nav.show(.login) }
            } else {
                HStack(spacing: 6) {
                    ActionButton("새 대화", "plus") { nav.fresh() }
                    RoundAction(symbol: "mic", title: "바로 말하기") { dictate { quick = Draft(text: $0) } }
                }.padding(.horizontal, 8)
            }
        }
        .sheet(item: $quick) { draft in
            Composer(draft, target: model.provider.label + " · " + model.access) { message in
                let id = UUID()
                try model.send(message, to: id, source: model.provider)
                nav.show(.chat(id))
            }
        }
        .alert("대화 삭제", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                presenting: removing) { snapshot in
            Button("삭제", role: .destructive) {
                do { try model.delete(snapshot) } catch { model.notice = error.userMessage }
            }
            Button("취소", role: .cancel) {}
        } message: { snapshot in
            Text("‘\(snapshot.title)’ 대화를 삭제할까요? 워치 파일은 남아요.")
        }
    }
}

struct ChatView: View {
    let id: UUID
    @EnvironmentObject private var model: WatchModel
    @EnvironmentObject private var nav: Navigation
    @State private var draft: Draft?
    @State private var page = 0
    @ScaledMetric(relativeTo: .body) private var questionSize: CGFloat = 14
    private var chat: Conversation? { model.chat(id) }
    private var source: Provider { chat?.provider ?? model.provider }
    private var target: String { source.label + " · " + model.access }
    private var turns: [Exchange] {
        let list = chat?.turns ?? []
        return Array(list.dropLast(min(list.count, page * 6)).suffix(6))
    }

    var body: some View {
        VStack(spacing: 3) {
            Heading(title: chat?.title ?? "새 대화", symbol: "plus", hint: "새 대화") { nav.fresh() }
            if let chat {
                messages(chat)
            } else {
                ScrollView {
                    EmptyState(symbol: "terminal", title: "무엇을 할까?", detail: target)
                }.frame(maxHeight: .infinity)
            }
            dock
        }
        .onAppear {
            if model.disconnected.contains(id) { model.recheck(id) }
        }
        .sheet(item: $draft) { item in
            Composer(item, target: target) { message in try model.send(message, to: id, source: source) }
        }
    }

    private func messages(_ chat: Conversation) -> some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if chat.turns.count > (page + 1) * 6 {
                        ActionButton("이전 메시지", "chevron.up", tint: .panel) { page += 1 }
                    }
                    ForEach(turns) { turn in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(verbatim: turn.question).font(.system(size: questionSize)).fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 9).padding(.vertical, 5)
                                .background(Color(red: 0.098, green: 0.22, blue: 0.192), in: RoundedRectangle(cornerRadius: 14))
                                .frame(maxWidth: .infinity, alignment: .trailing).padding(.leading, 10)
                            if !turn.answer.isEmpty {
                                MarkdownAnswer(text: turn.answer)
                            } else if turn.state == .pending {
                                Explanation(model.disconnected.contains(id) ? "연결 대기 중" : "답변 작성 중…")
                            }
                            if let failure = turn.failure { Explanation(failure, .warning) }
                        }.id(turn.id)
                    }
                    if page > 0 { ActionButton("다음 메시지", "chevron.down", tint: .panel) { page -= 1 } }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 6)
            }
            .onChange(of: turns.last?.id, initial: true) { _, value in
                if let value {
                    Task { @MainActor in
                        await Task.yield()
                        scroll.scrollTo(value, anchor: .top)
                    }
                }
            }
        }
    }

    @ViewBuilder private var dock: some View {
        if page > 0 {
            ActionButton("최신 대화", "arrow.down") { page = 0 }
        } else if !model.configured(source) {
            ActionButton("기기 연결", "link") { nav.show(.configure) }
        } else if chat?.pending == true {
            HStack(spacing: 5) {
                if model.disconnected.contains(id) {
                    ActionButton("다시 확인", "arrow.clockwise") { model.recheck(id) }
                } else {
                    Label("작업 중", systemImage: "waveform").font(.headline).foregroundStyle(Color.watMint)
                        .frame(maxWidth: .infinity)
                }
                RoundAction(symbol: "stop.fill", title: "작업 중지") { model.stop(id) }
            }
        } else {
            HStack(spacing: 6) {
                ActionButton(chat == nil ? "말하기" : "답장", "mic") { dictate { draft = Draft(text: $0) } }
                RoundAction(symbol: "keyboard", title: "키보드 입력") { draft = Draft() }
            }.padding(.horizontal, 8)
        }
    }
}
