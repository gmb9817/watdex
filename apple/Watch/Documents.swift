import SwiftUI

struct FilesView: View {
    @EnvironmentObject private var nav: Navigation
    @EnvironmentObject private var model: WatchModel
    @State private var removing: WatchFile?

    var body: some View {
        VStack(spacing: 4) {
            Heading(title: "워치 파일", symbol: "arrow.clockwise", hint: "파일 새로고침") { model.refreshFiles() }
            ScrollView {
                LazyVStack(spacing: 4) {
                    if model.names.isEmpty { EmptyState(symbol: "folder", title: "파일 없음", detail: "새 문서를 만들어 보세요.") }
                    ForEach(model.names, id: \.self) { name in
                        MenuRow(title: name, symbol: "doc.text") { if removing == nil { nav.show(.file(name)) } }
                            .simultaneousGesture(LongPressGesture().onEnded { _ in confirm(name) })
                            .accessibilityAction(named: "파일 삭제") { confirm(name) }
                    }
                }
            }
            ActionButton("새 파일", "plus") { nav.show(.file("")) }
        }
        .onAppear { model.refreshFiles() }
        .alert("파일 삭제", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
               presenting: removing) { file in
            Button("삭제", role: .destructive) {
                do { try model.shelf.delete(file); model.refreshFiles() }
                catch { model.notice = error.userMessage }
            }
            Button("취소", role: .cancel) {}
        } message: { file in Text("‘\(file.name)’ 파일은 삭제하면 복구할 수 없어요.") }
    }

    private func confirm(_ name: String) {
        do { removing = try model.shelf.read(name) }
        catch { model.notice = error.userMessage }
    }
}

struct DocumentView: View {
    enum Step { case reading, editing, preview }
    let name: String
    @EnvironmentObject private var model: WatchModel
    @EnvironmentObject private var nav: Navigation
    @State private var file: WatchFile?
    @State private var draftName = ""
    @State private var content = ""
    @State private var step = Step.reading
    @State private var errorText: String?
    @State private var instruction: Draft?
    @State private var saved = false

    var body: some View {
        VStack(spacing: 4) {
            Heading(title: step == .preview ? "저장 확인" : (file?.name ?? "새 파일"))
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    if let errorText { Explanation(errorText, .warning) }
                    if saved { Explanation("저장 완료", .watMint) }
                    switch step {
                    case .reading:
                        if let file {
                            Explanation(file.name, .watMint)
                            Text(verbatim: file.text.isEmpty ? "빈 파일" : file.text)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    case .editing:
                        if file == nil {
                            Explanation("파일 이름", .watMint)
                            TextField("메모.md", text: $draftName).autocorrectionDisabled()
                        }
                        Explanation("내용 · \(content.count)/2,400", .watMint)
                        TextField("문서 내용", text: $content)
                        if !content.isEmpty { Text(verbatim: content).fixedSize(horizontal: false, vertical: true) }
                    case .preview:
                        Explanation(draftName, .watMint)
                        Explanation("수정 후", .watMint)
                        Text(verbatim: content.isEmpty ? "빈 파일" : content).fixedSize(horizontal: false, vertical: true)
                        if let file {
                            Divider()
                            Explanation("수정 전")
                            Text(verbatim: file.text).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 3)
            }.id(step)
            HStack(spacing: 6) {
                switch step {
                case .reading:
                    if file != nil {
                        ActionButton("직접 편집", "pencil") { beginEdit() }
                        RoundAction(symbol: "mic", title: "AI 수정 지시") {
                            if !model.configured(model.provider) { nav.show(.configure) }
                            else { saved = false; dictate { instruction = Draft(text: $0) } }
                        }
                    }
                case .editing:
                    ActionButton("검토", "checkmark") { review() }
                    RoundAction(symbol: "mic", title: "내용 받아쓰기") {
                        dictate { content += (content.isEmpty ? "" : "\n") + $0 }
                    }
                case .preview:
                    ActionButton("적용", "checkmark") { save() }
                    RoundAction(symbol: "keyboard", title: "내용 수정") { step = .editing }
                }
            }
        }
        .onAppear {
            guard file == nil, draftName.isEmpty else { return }
            if name.isEmpty {
                draftName = "note-\(Int(Date().timeIntervalSince1970)).md"
                step = .editing
            } else {
                do { file = try model.shelf.read(name); draftName = name }
                catch { errorText = error.userMessage }
            }
        }
        .sheet(item: $instruction) { draft in
            if let file {
                Composer(draft, title: "수정 지시", target: "\(model.provider.label)로 \(file.name) 내용도 함께 전송",
                         cancellable: true) { text in
                    content = try await model.edit(file, instruction: text, source: model.provider)
                    review()
                }
            }
        }
    }

    private func beginEdit() {
        saved = false
        errorText = nil
        content = file?.text ?? ""
        step = .editing
    }

    private func review() {
        do {
            guard FileShelf.allowed(draftName) else { throw WatchError("파일 이름과 확장자를 확인하세요. 예) 메모.md") }
            try WatchFile.validate(content)
            errorText = nil
            step = .preview
        } catch { errorText = error.userMessage }
    }

    private func save() {
        do {
            file = try model.shelf.save(name: draftName, text: content, revision: file?.revision ?? "new")
            model.refreshFiles()
            errorText = nil
            saved = true
            step = .reading
        } catch { errorText = error.userMessage }
    }
}
