import AppKit
import Combine
import SwiftUI

enum SettingsPane: String, CaseIterable, Identifiable {
    case general, touchBar, controlStrip, dock, permissions
    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: "General"
        case .touchBar: "Touch Bar"
        case .controlStrip: "Control Strip"
        case .dock: "Dock"
        case .permissions: "Permissions"
        }
    }
    var symbol: String {
        switch self {
        case .general: "gearshape.fill"
        case .touchBar: "rectangle.bottomthird.inset.filled"
        case .controlStrip: "slider.horizontal.3"
        case .dock: "dock.rectangle"
        case .permissions: "lock.shield.fill"
        }
    }
    var tint: Color {
        switch self {
        case .general: .gray
        case .touchBar: .blue
        case .controlStrip: .purple
        case .dock: .orange
        case .permissions: .green
        }
    }

    /// The Dock item is worth offering only with the Dock at the bottom, and only while it can do something:
    /// a Dock the user hides themselves already leaves the edge free. The menu and this window share the rule.
    static func dockOffered(atBottom: Bool, autohide: Bool, hiddenByTaprow: Bool) -> Bool {
        atBottom && (hiddenByTaprow || !autohide)
    }
    /// The essentials/every-button choice exists only once Taprow Touch has access.
    static func touchChoiceOffered(touchAllowed: Bool) -> Bool { touchAllowed }
}

/// What the window shows. The app reports the state through `refresh`; every switch calls an action the
/// menu uses too, so the two never disagree.
final class SettingsModel: ObservableObject {
    @Published var pane: SettingsPane = SettingsPane(rawValue: UserDefaults.standard.string(forKey: "settingsPane") ?? "") ?? .general {
        didSet { UserDefaults.standard.set(pane.rawValue, forKey: "settingsPane") }
    }
    @Published var barShown = true
    @Published var login = false
    @Published var mode: TouchMode = .everyButton
    @Published var touchAllowed = false
    @Published var screenAllowed = false
    @Published var dockOffered = true
    @Published var dockHidden = false

    var toggleBar = {}
    var toggleLogin = {}
    var choose: (TouchMode) -> Void = { _ in }
    var toggleDock = {}
    var openScreenSettings = {}
    var openTouchSettings = {}
    var refresh = {}
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel
    /// Off-screen renders draw the window's buttons themselves and skip the scroll view, which AppKit draws.
    var offScreen = false
    @Environment(\.colorScheme) private var scheme

    /// Every colour is drawn by the view itself, never by AppKit, so an off-screen render shows what the window shows.
    private var sidebarColour: Color { scheme == .dark ? Color(red: 0.15, green: 0.15, blue: 0.17) : Color(white: 0.93) }
    private var detailColour: Color { scheme == .dark ? Color(white: 0.13) : Color(white: 0.985) }

    var body: some View {
        VStack(spacing: 0) {
            titleBar
            HStack(spacing: 0) {
                sidebar
                    .frame(width: 190)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(sidebarColour)
                Rectangle().fill(.primary.opacity(0.12)).frame(width: 1)
                Group {
                    if offScreen { content.frame(maxHeight: .infinity, alignment: .top) } else { ScrollView { content } }
                }
                .background(detailColour)
            }
        }
        .background(sidebarColour)
        .tint(.blue)
        .toggleStyle(TrailingSwitch())
        .buttonStyle(PushButton())
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 18) {
            switch model.pane {
            case .general: general
            case .touchBar: touchBar
            case .controlStrip: controlStrip
            case .dock: dock
            case .permissions: permissions
            }
        }
        .padding(24)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
    }

    /// The title bar sits over the two columns, as macOS draws it. Live, the system draws the buttons and the
    /// pane's name (the window's title); off screen the view draws them in the same places.
    private var titleBar: some View {
        HStack(spacing: 0) {
            sidebarColour.frame(width: 191)
            detailColour
        }
        .frame(height: 52)
        .overlay(alignment: .leading) {
            if offScreen {
                HStack(spacing: 9) {
                    ForEach([Color(red: 1, green: 0.37, blue: 0.34), Color(red: 1, green: 0.74, blue: 0.18), Color(red: 0.16, green: 0.79, blue: 0.25)], id: \.self) {
                        Circle().fill($0).overlay(Circle().strokeBorder(.black.opacity(0.12))).frame(width: 14, height: 14)
                    }
                    Text(model.pane.title).font(.system(size: 15, weight: .semibold)).padding(.leading, 20)
                }
                .padding(.leading, 19)
            }
        }
    }

    private var sidebar: some View {
        VStack(spacing: 2) {
            ForEach(SettingsPane.allCases) { p in
                Button { model.pane = p } label: {
                    HStack(spacing: 8) {
                        Image(systemName: p.symbol)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(p.tint.gradient, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        Text(p.title).foregroundStyle(.primary)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(p == model.pane ? Color.primary.opacity(scheme == .dark ? 0.12 : 0.09) : .clear,
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
    }

    private var general: some View {
        Card {
            Toggle("Show Touch Bar", isOn: Binding(get: { model.barShown }, set: { _ in model.toggleBar(); model.refresh() }))
            Rectangle().fill(.primary.opacity(0.1)).frame(height: 1)
            Toggle("Open at Login", isOn: Binding(get: { model.login }, set: { _ in model.toggleLogin(); model.refresh() }))
        }
    }

    @ViewBuilder private var touchBar: some View {
        if SettingsPane.touchChoiceOffered(touchAllowed: model.touchAllowed) {
            Card(title: "What a click does", caption: "Essentials only keeps brightness, volume, mute and Siri. Every button passes the click on to the bar.") {
                radio("Essentials Only", .essentials)
                radio("Every Button (Taprow Touch)", .everyButton)
            }
        } else {
            Card(title: "Essentials only", caption: "Taprow carries out brightness, volume, mute and Siri itself. To use every button, give Taprow Touch access: choose Set Up Taprow… in the menu.") {
                EmptyView()
            }
        }
    }

    private func radio(_ title: String, _ mode: TouchMode) -> some View {
        Button { model.choose(mode); model.refresh() } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(model.mode == mode ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.clear))
                    .overlay(Circle().strokeBorder(.primary.opacity(model.mode == mode ? 0 : 0.25)))
                    .overlay(Circle().fill(.white).frame(width: 6, height: 6).opacity(model.mode == mode ? 1 : 0))
                    .frame(width: 16, height: 16)
                Text(title)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var controlStrip: some View {
        VStack(alignment: .leading, spacing: 18) {
            Card(title: "Customise the Control Strip", caption: "Choosing the four buttons to the right of the bar comes in a later version of Taprow.") { EmptyView() }
            Card {
                Text("In Essentials mode only brightness, volume, mute and Siri respond to clicks. Other buttons need Taprow Touch.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var dock: some View {
        Card(title: "Dock", caption: "Taprow puts your own Dock setting back when you switch this off, quit, or open Taprow after a crash.") {
            if model.dockOffered {
                Toggle("Hide the Dock while Taprow shows", isOn: Binding(get: { model.dockHidden }, set: { _ in model.toggleDock(); model.refresh() }))
            } else {
                Text("Nothing to do here: the Dock is at the side, or you already hide it yourself.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    private var permissions: some View {
        Card {
            permissionRow("Screen Recording", "Lets Taprow see the Touch Bar.", on: model.screenAllowed, open: model.openScreenSettings)
            Rectangle().fill(.primary.opacity(0.1)).frame(height: 1)
            permissionRow("Taprow Touch access", "Lets Taprow Touch pass your clicks on to every button.", on: model.touchAllowed, open: model.openTouchSettings)
        }
    }

    private func permissionRow(_ title: String, _ detail: String, on: Bool, open: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            Label(on ? "Allowed" : "Not allowed", systemImage: on ? "checkmark.circle.fill" : "xmark.circle")
                .foregroundStyle(on ? Color.green : Color.secondary)
            Button("Open System Settings", action: open)
        }
    }
}

/// Label on the left, switch on the right edge, the way System Settings lays out its rows. The switch is drawn
/// here rather than by AppKit so it keeps the accent colour in an off-screen render.
struct TrailingSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer(minLength: 12)
            Capsule()
                .fill(configuration.isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle().fill(.white).shadow(color: .black.opacity(0.25), radius: 1, y: 0.5).padding(2)
                }
                .frame(width: 38, height: 22)
                .animation(.easeOut(duration: 0.15), value: configuration.isOn)
                .onTapGesture { configuration.isOn.toggle() }
                .accessibilityElement()
                .accessibilityLabel(Text("Switch"))
                .accessibilityValue(Text(configuration.isOn ? "On" : "Off"))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { configuration.isOn.toggle() }
        }
    }
}

/// A rounded push button drawn by SwiftUI, for the same reason.
struct PushButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 12)
            .padding(.vertical, 4)
            .background(.quaternary.opacity(configuration.isPressed ? 1.6 : 1), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .contentShape(Rectangle())
    }
}

struct Card<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    var title: String? = nil
    var caption: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    if let caption { Text(caption).font(.callout).foregroundStyle(.secondary) }
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(scheme == .dark ? Color(white: 0.2) : .white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.primary.opacity(0.1)))
    }
}

final class SettingsWindow: NSWindow {
    private var paneTitle: AnyCancellable?

    init(model: SettingsModel) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 760, height: 460),
                   styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
        title = "Taprow Settings"
        // The system draws the pane's name as the title, where the render draws it too.
        paneTitle = model.$pane.sink { [weak self] in self?.title = $0.title }
        titlebarAppearsTransparent = true
        // An empty unified toolbar makes the title bar 52 points high, so the window buttons centre on the view's own strip.
        toolbar = NSToolbar()
        toolbarStyle = .unified
        isReleasedWhenClosed = false
        contentView = NSHostingView(rootView: SettingsView(model: model).ignoresSafeArea())
        contentMinSize = NSSize(width: 640, height: 400)
        center()
    }

    func comeBack() {
        NSApp.activate()
        makeKeyAndOrderFront(nil)
        orderFrontRegardless()
    }

    /// Draws the whole window, title bar included, at a fixed appearance, without putting it on screen.
    @MainActor static func render(_ model: SettingsModel, dark: Bool, size: CGSize = CGSize(width: 760, height: 460)) -> CGImage? {
        let view = SettingsView(model: model, offScreen: true)
            .frame(width: size.width, height: size.height)
            .environment(\.colorScheme, dark ? .dark : .light)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        return renderer.cgImage
    }
}
