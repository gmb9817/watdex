import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var model: WatchModel
    @EnvironmentObject private var nav: Navigation

    var body: some View {
        GeometryReader { proxy in
            let height = max(132, proxy.size.height - 6)
            let spacing: CGFloat = height < 160 ? 5 : 7
            let compact = height < 175
            VStack(spacing: spacing) {
                Button {
                    if model.chats.isEmpty && !model.configured(model.provider) { nav.show(.configure) }
                    else { nav.show(.history) }
                } label: {
                    HStack(spacing: compact ? 7 : 10) {
                        Circle().fill(Color.watMint)
                            .frame(width: compact ? 31 : 38, height: compact ? 31 : 38)
                            .overlay {
                                Text(">_").font(.system(size: compact ? 16 : 19, weight: .semibold, design: .monospaced))
                                    .kerning(-1).foregroundStyle(Color.ink)
                            }
                        VStack(alignment: .leading, spacing: 1) {
                            Text("워치 대화").font(.system(size: compact ? 17 : 19, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white)
                            Text(subtitle).font(.system(size: compact ? 12 : 13, weight: .medium)).foregroundStyle(Color.watMint)
                        }.lineLimit(1).minimumScaleFactor(0.75)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color.watMint)
                    }
                    .padding(.horizontal, compact ? 10 : 13)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(red: 0.063, green: 0.173, blue: 0.149), in: RoundedRectangle(cornerRadius: 20))
                }.buttonStyle(TapStyle())
                HStack(spacing: spacing) {
                    tile("워치 파일", "folder", .files, compact)
                    tile("노트북", "laptopcomputer", .laptop, compact)
                }
                HStack(spacing: spacing) {
                    ActionButton("기기 설정", "gearshape", tint: .panel) { nav.show(.settings) }
                    if model.checking { ProgressView().frame(width: 38, height: 38) }
                    else { RoundAction(symbol: "arrow.clockwise", title: "다시 확인") { refresh() } }
                }
                .padding(.horizontal, compact ? 6 : 13)
                .frame(height: compact ? 38 : 42)
            }
            .frame(height: height).frame(maxHeight: .infinity, alignment: .center)
            .overlay(alignment: .topLeading) {
                Battery().offset(x: 11, y: compact ? -15 : -17)
            }
        }
    }

    private var subtitle: String {
        if !model.configured(model.provider) { return "기기 연결" }
        if model.provider == .bridge && model.loggedIn == false { return "ChatGPT 로그인" }
        return model.access
    }

    private func refresh() {
        model.refreshFiles()
        if model.provider == .api {
            if !model.hasKey { nav.show(.api) }
            else { model.notice = "워치 단독 모드 · \(model.model)" }
        } else if model.connection == nil { nav.show(.configure) }
        else {
            Task {
                do {
                    if try await !model.check().loggedIn { nav.show(.login) }
                    else { model.notice = "노트북의 Codex에 연결됐어요." }
                } catch { model.notice = error.userMessage }
            }
        }
    }

    private func tile(_ title: String, _ symbol: String, _ route: Route, _ compact: Bool) -> some View {
        Button { nav.show(route) } label: {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.system(size: compact ? 17 : 20, weight: .medium))
                    .foregroundStyle(Color(red: 0.82, green: 0.86, blue: 0.88))
                Text(title).font(.system(size: compact ? 14 : 15, weight: .semibold))
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.panel, in: RoundedRectangle(cornerRadius: 17))
        }.buttonStyle(TapStyle())
    }
}
