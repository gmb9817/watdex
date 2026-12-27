import SwiftUI
import WatchKit

extension Color {
    static let watMint = Color(red: 0.54, green: 0.93, blue: 0.81)
    static let ink = Color(red: 0.04, green: 0.15, blue: 0.13)
    static let panel = Color(red: 0.105, green: 0.117, blue: 0.13)
    static let card = Color(red: 0.09, green: 0.098, blue: 0.11)
    static let muted = Color(red: 0.65, green: 0.69, blue: 0.71)
    static let warning = Color(red: 1, green: 0.67, blue: 0.61)
}

struct WatchInsets: ViewModifier {
    var home = false

    func body(content: Content) -> some View {
        let width = WKInterfaceDevice.current().screenBounds.width
        let compact = width < 175
        return content
            .padding(.horizontal, compact ? 4 : 7)
            .padding(.top, home ? (compact ? 23 : 34) : (compact ? 20 : 31))
            .padding(.bottom, compact ? 8 : 13)
            .ignoresSafeArea(.container, edges: .vertical)
    }
}

struct TapStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle())
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.72 : 1)
    }
}

struct RoundAction: View {
    let symbol: String
    let title: String
    var size: CGFloat = 38
    var clear = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size * 0.44, weight: .medium))
                .frame(width: size, height: size)
                .foregroundStyle(.white)
                .background(clear ? Color.clear : .panel, in: Circle())
        }
        .buttonStyle(TapStyle()).accessibilityLabel(title)
    }
}

struct ActionButton: View {
    let title: String
    var symbol: String?
    var tint = Color.watMint
    let action: () -> Void
    @Environment(\.isEnabled) private var enabled

    init(_ title: String, _ symbol: String? = nil, tint: Color = .watMint, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.tint = tint
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbol { Image(systemName: symbol).font(.system(size: 15, weight: .medium)) }
                Text(title).font(.system(.body, design: .rounded).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity).frame(minHeight: 38)
            .foregroundStyle(tint == .panel ? Color.white : .ink)
            .background(tint, in: Capsule()).opacity(enabled ? 1 : 0.4)
        }.buttonStyle(TapStyle())
    }
}

struct Heading: View {
    @EnvironmentObject private var nav: Navigation
    let title: String
    var symbol: String?
    var hint: String?
    var action: (() -> Void)?
    var body: some View {
        HStack(spacing: 0) {
            RoundAction(symbol: "chevron.left", title: "뒤로", size: 32, clear: true) { nav.back() }
            Text(title).font(.system(.body, design: .rounded).weight(.semibold))
                .lineLimit(1).minimumScaleFactor(0.74).frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            if let symbol, let action {
                RoundAction(symbol: symbol, title: hint ?? title, size: 32, clear: true, action: action)
            } else { Color.clear.frame(width: 32, height: 32) }
        }
    }
}

struct SheetPage<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(spacing: 2) {
            Heading(title: title)
            ScrollView {
                VStack(alignment: .leading, spacing: 6) { content }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 8)
            }
        }
    }
}

struct MenuRow: View {
    let title: String
    var detail = ""
    var symbol: String?
    var color = Color.muted
    let action: () -> Void
    @ScaledMetric(relativeTo: .body) private var titleSize: CGFloat = 14
    @ScaledMetric(relativeTo: .caption2) private var detailSize: CGFloat = 11

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let symbol {
                    Image(systemName: symbol).foregroundStyle(color).frame(width: 17)
                        .font(.system(size: 15, weight: .medium))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: titleSize, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.85)
                    if !detail.isEmpty {
                        Text(detail).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.75).font(.system(size: detailSize, weight: .medium))
                    }
                }
                Spacer(minLength: 1)
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .medium)).foregroundStyle(Color.muted)
            }
            .padding(.horizontal, 10).padding(.vertical, 3).frame(maxWidth: .infinity, minHeight: 38)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 15))
        }.buttonStyle(TapStyle())
    }
}

struct Explanation: View {
    let text: String
    var tint: Color
    init(_ text: String, _ tint: Color = .muted) { self.text = text; self.tint = tint }
    var body: some View {
        Text(text).font(.footnote).foregroundStyle(tint).fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4).padding(.vertical, 2)
    }
}

struct EmptyState: View {
    let symbol: String
    let title: String
    var detail = ""
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 25, weight: .medium)).foregroundStyle(Color.watMint)
            Text(title).font(.headline).minimumScaleFactor(0.8)
            if !detail.isEmpty { Text(detail).font(.footnote).foregroundStyle(Color.muted).fixedSize(horizontal: false, vertical: true) }
        }.multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 8)
    }
}

struct Battery: View {
    @Environment(\.scenePhase) private var phase
    @State private var level = -1
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "battery.\(max(0, min(4, Int((Double(level) / 25).rounded()))) * 25)percent")
            Text(level < 0 ? "—" : "\(level)%").monospacedDigit()
        }
        .font(.system(size: 13, weight: .semibold, design: .rounded))
        .foregroundStyle(level >= 0 && level <= 15 ? Color.warning : .watMint)
        .opacity(level < 0 ? 0 : 1)
        .accessibilityLabel(level < 0 ? "배터리 미확인" : "배터리 \(level)퍼센트")
        .onChange(of: phase, initial: true) { _, state in
            let device = WKInterfaceDevice.current()
            device.isBatteryMonitoringEnabled = state == .active
            level = Int((device.batteryLevel * 100).rounded())
            #if DEBUG && targetEnvironment(simulator)
            if ProcessInfo.processInfo.environment["WATDEX_PREVIEW"] != nil { level = 52 }
            #endif
        }
        .onDisappear { WKInterfaceDevice.current().isBatteryMonitoringEnabled = false }
    }
}

func dictate(_ completion: @escaping (String) -> Void) {
    WKApplication.shared().visibleInterfaceController?.presentTextInputController(
        withSuggestions: nil, allowedInputMode: .plain
    ) { results in
        if let text = results?.first as? String, !text.isEmpty { completion(text) }
    }
}
