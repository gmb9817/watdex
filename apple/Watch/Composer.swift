import SwiftUI

struct Draft: Identifiable {
    let id = UUID()
    var text = ""
}

/// A sheet is dismissed only after review. Native input never submits directly to the network.
struct Composer: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Bool
    @State private var text: String
    @State private var review: Bool
    @State private var submission: Task<Void, Never>?
    @State private var failure: String?
    let title: String
    let target: String
    let button: String
    let limit: Int
    let cancellable: Bool
    let submit: (String) async throws -> Void

    init(_ draft: Draft, title: String = "메시지", target: String, button: String = "보내기", limit: Int = 2400,
         cancellable: Bool = false, submit: @escaping (String) async throws -> Void) {
        self.title = title
        self.target = target
        self.button = button
        self.limit = limit
        self.cancellable = cancellable
        self.submit = submit
        _text = State(initialValue: draft.text)
        _review = State(initialValue: !draft.text.isEmpty)
    }

    private var valid: Bool { !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && text.utf16.count <= limit }

    var body: some View {
        VStack(spacing: 5) {
            ScrollView {
                VStack(alignment: .leading, spacing: 5) {
                    Explanation(target, .watMint)
                    if review {
                        Text(verbatim: text).frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4)
                    } else {
                        TextField("내용 입력", text: $text).focused($focused)
                        if !text.isEmpty { Text(verbatim: text).font(.footnote).padding(.horizontal, 4) }
                    }
                    if text.utf16.count > limit { Explanation("\(limit)자까지 입력하세요.", .warning) }
                    if let failure { Explanation(failure, .warning) }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            if let submission {
                HStack {
                    ProgressView().frame(maxWidth: .infinity)
                    if cancellable {
                        RoundAction(symbol: "stop.fill", title: "수정 중지") { submission.cancel() }
                    }
                }
            } else if review {
                HStack(spacing: 5) {
                    ActionButton(button, "paperplane") {
                        guard submission == nil else { return }
                        failure = nil
                        submission = Task {
                            defer { submission = nil }
                            do { try await submit(text); dismiss() }
                            catch { failure = Task.isCancelled ? "수정을 중지했어요." : error.userMessage }
                        }
                    }.disabled(!valid)
                    RoundAction(symbol: "keyboard", title: "문장 수정") { review = false; focused = true }
                }
            } else {
                HStack(spacing: 5) {
                    ActionButton("검토", "checkmark") { review = true }.disabled(!valid)
                    TextFieldLink(prompt: Text("내용 입력")) {
                        Image(systemName: "mic").foregroundStyle(.white)
                            .frame(width: 38, height: 38).background(Color.panel, in: Circle())
                    } onSubmit: { value in
                        if !value.isEmpty { text = value; review = true }
                    }
                    .buttonStyle(TapStyle()).accessibilityLabel("다시 말하기")
                }
            }
        }
        .navigationTitle(review ? "보내기 전 확인" : title)
        .interactiveDismissDisabled(submission != nil)
        .onDisappear { if cancellable { submission?.cancel() } }
    }
}
