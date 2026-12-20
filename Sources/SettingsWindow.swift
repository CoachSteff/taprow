import AppKit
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

    var body: some View {
        NavigationSplitView {
            List(SettingsPane.allCases, selection: $model.pane) { p in
                Label {
                    Text(p.title)
                } icon: {
                    Image(systemName: p.symbol)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(p.tint.gradient, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .tag(p)
                .padding(.vertical, 3)
            }
            .navigationSplitViewColumnWidth(190)
        } detail: {
            ScrollView {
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
            .navigationTitle(model.pane.title)
        }
        .tint(.blue)
        .toggleStyle(TrailingSwitch())
    }

    private var general: some View {
        Card {
            Toggle("Show Touch Bar", isOn: Binding(get: { model.barShown }, set: { _ in model.toggleBar(); model.refresh() }))
            Divider()
            Toggle("Open at Login", isOn: Binding(get: { model.login }, set: { _ in model.toggleLogin(); model.refresh() }))
        }
    }

    @ViewBuilder private var touchBar: some View {
        if SettingsPane.touchChoiceOffered(touchAllowed: model.touchAllowed) {
            Card(title: "What a click does", caption: "Essentials only keeps brightness, volume, mute and Siri. Every button passes the click on to the bar.") {
                Picker("", selection: Binding(get: { model.mode }, set: { model.choose($0); model.refresh() })) {
                    Text("Essentials Only").tag(TouchMode.essentials)
                    Text("Every Button (Taprow Touch)").tag(TouchMode.everyButton)
                }
                .pickerStyle(.radioGroup)
                .labelsHidden()
            }
        } else {
            Card(title: "Essentials only", caption: "Taprow carries out brightness, volume, mute and Siri itself. To use every button, give Taprow Touch access: choose Set Up Taprow… in the menu.") {
                EmptyView()
            }
        }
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
            Divider()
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

/// Label on the left, switch on the right edge, the way System Settings lays out its rows.
struct TrailingSwitch: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer(minLength: 12)
            Toggle(isOn: configuration.$isOn) { EmptyView() }
                .toggleStyle(.switch)
                .labelsHidden()
        }
    }
}

struct Card<Content: View>: View {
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
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(.separator.opacity(0.6)))
    }
}

final class SettingsWindow: NSWindow {
    init(model: SettingsModel) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 760, height: 460),
                   styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        title = "Taprow Settings"
        isReleasedWhenClosed = false
        contentView = NSHostingView(rootView: SettingsView(model: model))
        center()
    }

    func comeBack() {
        NSApp.activate()
        makeKeyAndOrderFront(nil)
        orderFrontRegardless()
    }
}
