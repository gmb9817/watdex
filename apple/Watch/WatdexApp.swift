import SwiftUI
import WatchKit

enum Route: Hashable {
    case history, chat(UUID), files, file(String), settings, configure, pair, api, login, access, about
    case laptop, task(LaptopThread), tools
}

@MainActor final class Navigation: ObservableObject {
    @Published var path: [Route] = []
    func show(_ page: Route) { path.append(page) }
    func back() { if !path.isEmpty { path.removeLast() } }
    func fresh() {
        if let index = path.lastIndex(of: .history) { path = Array(path.prefix(index + 1)) }
        else { path = [.history] }
        show(.chat(UUID()))
    }
}

@main struct WatdexApp: App {
    @Environment(\.scenePhase) private var phase
    @Environment(\.isLuminanceReduced) private var dimmed
    @StateObject private var model: WatchModel
    @StateObject private var navigation: Navigation
    #if DEBUG && targetEnvironment(simulator)
    @State private var attemptedPairing = false
    #endif

    init() {
        let nav = Navigation()
        let app: WatchModel
        #if DEBUG && targetEnvironment(simulator)
        if let screen = ProcessInfo.processInfo.environment["WATDEX_PREVIEW"] {
            app = WatchModel.sample()
            switch screen {
            case "history": nav.path = [.history]
            case "chat": nav.path = [.history, .chat(app.chats[1].id)]
            case "settings": nav.path = [.settings]
            case "files": nav.path = [.files]
            case "document": nav.path = [.files, .file("run.txt")]
            case "new": nav.fresh()
            case "connect": nav.path = [.configure]
            case "pair": nav.path = [.pair]
            default: break
            }
        } else {
            app = WatchModel()
        }
        #else
        app = WatchModel()
        #endif
        app.onComplete = { WKInterfaceDevice.current().play(.success) }
        _model = StateObject(wrappedValue: app)
        _navigation = StateObject(wrappedValue: nav)
    }

    var body: some Scene {
        WindowGroup {
            NavigationStack(path: $navigation.path) {
                HomeView().modifier(WatchInsets(home: true))
                    .navigationDestination(for: Route.self) { page in
                        destination(page).modifier(WatchInsets()).navigationBarBackButtonHidden().toolbar(.hidden, for: .navigationBar)
                    }
                    .toolbar(.hidden, for: .navigationBar)
            }
            #if DEBUG && targetEnvironment(simulator)
            .task {
                let env = ProcessInfo.processInfo.environment
                guard !attemptedPairing, let code = env["WATDEX_SIM_CODE"], let pin = env["WATDEX_SIM_PIN"] else { return }
                attemptedPairing = true
                do {
                    try await model.pair(Bridge.pair(host: "127.0.0.1", pin: pin, code: code))
                    if try await !model.check().loggedIn { navigation.show(.login) }
                } catch { model.notice = error.userMessage }
            }
            #endif
            .tint(.watMint)
            .environmentObject(model)
            .environmentObject(navigation)
            .privacySensitive()
            .redacted(reason: dimmed ? .privacy : [])
            .alert("확인 필요", isPresented: Binding(get: { model.notice != nil }, set: { if !$0 { model.notice = nil } })) {
                Button("확인") { model.notice = nil }
            } message: { Text(model.notice ?? "") }
            .onChange(of: phase, initial: true) { _, value in model.setActive(value == .active && !dimmed) }
            .onChange(of: dimmed) { _, value in model.setActive(phase == .active && !value) }
        }
    }

    @ViewBuilder private func destination(_ page: Route) -> some View {
        switch page {
        case .history: HistoryView()
        case .chat(let id): ChatView(id: id)
        case .files: FilesView()
        case .file(let name): DocumentView(name: name)
        case .settings: SettingsView()
        case .configure: ConnectionView()
        case .pair: PairView()
        case .api: APISettingsView()
        case .login: LoginView()
        case .access: AccessView()
        case .about: AboutView()
        case .laptop: LaptopView()
        case .task(let task): LaptopTaskView(item: task)
        case .tools: ToolsView()
        }
    }
}
