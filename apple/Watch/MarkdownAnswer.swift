import SwiftUI

struct MarkdownAnswer: View {
    let text: String
    @ScaledMetric(relativeTo: .body) private var answerSize: CGFloat = 14
    @ScaledMetric(relativeTo: .headline) private var headingSize: CGFloat = 17
    @Environment(\.openURL) private var openURL
    @State private var link: URL?

    var body: some View {
        let blocks = Block.parse(text)
        VStack(alignment: .leading, spacing: 3) {
            ForEach(blocks.indices, id: \.self) { i in
                block(blocks[i]).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .font(.system(size: answerSize))
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 4)
        .environment(\.openURL, OpenURLAction { url in
            guard safeLink(url) else { return .discarded }
            link = url
            return .handled
        })
        .alert("링크 열기", isPresented: Binding(get: { link != nil }, set: { if !$0 { link = nil } }),
               presenting: link) { url in
            Button("열기") { openURL(url) }
            Button("취소", role: .cancel) {}
        } message: { url in Text(verbatim: url.absoluteString) }
    }

    private func inline(_ source: String) -> AttributedString {
        var value = Block.inline(source)
        for run in value.runs {
            if run.inlinePresentationIntent?.contains(.code) == true {
                value[run.range].inlinePresentationIntent = nil
                value[run.range].font = .system(size: answerSize * 0.87, design: .monospaced)
                value[run.range].backgroundColor = Color.panel
            }
            if let url = run.link, !safeLink(url) { value[run.range].link = nil }
        }
        return value
    }

    @ViewBuilder private func block(_ value: Block) -> some View {
        switch value {
        case .heading(let level, let title):
            Text(inline(title)).font(.system(size: level < 3 ? headingSize : answerSize + 1, weight: .bold)).padding(.top, 2)
        case .text(let line): Text(inline(line))
        case .quote(let line):
            HStack(spacing: 7) {
                Capsule().fill(Color.watMint).frame(width: 3)
                Text(inline(line)).foregroundStyle(Color.muted)
            }
        case .divider: Divider()
        case .code(let lang, let code):
            VStack(alignment: .leading, spacing: 3) {
                if !lang.isEmpty { Text(lang).font(.caption2).foregroundStyle(Color.watMint) }
                Text(verbatim: code).font(.system(.footnote, design: .monospaced))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(7).background(Color.panel, in: RoundedRectangle(cornerRadius: 10))
        case .row(let cells):
            VStack(alignment: .leading, spacing: 3) {
                ForEach(cells.indices, id: \.self) { i in Text(inline(cells[i])).font(.footnote) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(7).background(Color.panel, in: RoundedRectangle(cornerRadius: 10))
        }
    }
}
