import AppKit
import ServiceManagement
import SwiftUI

/// What the setup window shows. It never decides anything about permissions itself: macOS does,
/// and AppDelegate reports the outcome here.
final class SetupModel: ObservableObject {
    enum Step: String { case welcome, choice, helper, done }

    @Published var step: Step { didSet { UserDefaults.standard.set(step.rawValue, forKey: "setupStep") } }
    @Published var screenAllowed: Bool
    @Published var touchAllowed: Bool
    @Published var tapped = false
    @Published var asked = false
    @Published var mode: TouchMode { didSet { choose(mode) } }

    var askScreen = {}
    var askTouch = {}
    var finish = {}
    var choose: (TouchMode) -> Void = { _ in }

    init(step: Step, screenAllowed: Bool, touchAllowed: Bool, mode: TouchMode = .everyButton) {
        self.step = step
        self.mode = mode
        self.screenAllowed = screenAllowed
        self.touchAllowed = touchAllowed
    }

    static let helperURL = Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/Taprow Touch.app")
    static let helperIcon = NSWorkspace.shared.icon(forFile: helperURL.path)
}

struct SetupView: View {
    @ObservedObject var model: SetupModel
    @State private var login = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(spacing: 0) {
            Group {
                switch model.step {
                case .welcome: welcome
                case .choice: choice
                case .helper: helper
                case .done: done
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 36)
        .padding(.top, 34)
        .padding(.bottom, 28)
        .frame(width: 500, height: 510)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func header(_ title: String, _ text: String, icon: NSImage = NSApp.applicationIconImage) -> some View {
        VStack(spacing: 10) {
            Image(nsImage: icon).resizable().frame(width: 108, height: 108).accessibilityHidden(true)
            Text(title).font(.system(size: 24, weight: .bold)).multilineTextAlignment(.center)
            Text(text).font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func status(_ done: Bool, _ title: String, _ waiting: String) -> some View {
        HStack(spacing: 12) {
            if done { Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.green) }
            else if model.asked { ProgressView().controlSize(.small).frame(width: 22) }
            else { Image(systemName: "circle").font(.title2).foregroundStyle(.tertiary) }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.semibold)
                Text(waiting).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.5)))
    }

    private func main(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).frame(minWidth: 190) }
            .buttonStyle(.borderedProminent).controlSize(.large).keyboardShortcut(.defaultAction)
    }

    private func link(_ title: String, _ action: @escaping () -> Void) -> some View {
        Button(title, action: action).buttonStyle(.link)
    }

    // MARK: 1. See the bar

    private var welcome: some View {
        VStack(spacing: 22) {
            header("The Touch Bar, back on your Mac",
                   "Apple’s own Touch Bar is still inside macOS. Taprow shows it along the bottom of your screen.")
            status(model.screenAllowed, "Screen Recording",
                   model.screenAllowed ? "Allowed. There it is, at the bottom of your screen."
                   : model.asked ? "Turn on Taprow in System Settings. This ticks itself off."
                   : "Taprow needs this to take the picture of the bar. It only captures the Touch Bar, never your screen.")
            Spacer(minLength: 0)
            if model.screenAllowed {
                main("Continue") { model.asked = false; model.step = .choice }
            } else {
                main(model.asked ? "Open System Settings" : "Allow Screen Recording") { model.askScreen(); model.asked = true }
                if model.asked {
                    Text("If macOS wants to quit and reopen Taprow, let it. Setup continues where you were.")
                        .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
            }
        }
    }

    // MARK: 2. Choose

    private var choice: some View {
        VStack(spacing: 18) {
            VStack(spacing: 8) {
                Text("How much should it do?").font(.system(size: 24, weight: .bold))
                Text("You can change this later from the menu bar.").foregroundStyle(.secondary)
            }
            card("The essentials", "Brightness, volume, mute and Siri. The other buttons are there to look at.",
                 model.touchAllowed ? "Taprow Touch gets no touches" : "No extra access", "checkmark.shield.fill", .green,
                 chosen: model.touchAllowed ? model.mode == .essentials : nil) { model.mode = .essentials }
            card("Every button", "Also esc, emoji, typing suggestions and the buttons of your apps.",
                 model.touchAllowed ? "Uses the full access you gave" : "Full access to your Mac", "exclamationmark.triangle.fill", .orange,
                 chosen: model.touchAllowed ? model.mode == .everyButton : nil) { model.mode = .everyButton }
            Text(model.touchAllowed
                 ? "Taprow Touch keeps its access either way. Only System Settings can take it back: remove Taprow Touch from System & App Protection Override."
                 : "macOS only lets an app press these buttons if it may control your whole Mac and reach all your data. Taprow gives that access to a tiny helper that only passes on your touches.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if model.touchAllowed {
                main("Continue") { model.step = .done }
            } else if !TouchHelper.possible {
                Text("This build has no developer certificate, so it only offers the essentials.").font(.callout).multilineTextAlignment(.center)
                main("Use the Essentials") { model.step = .done }
            } else {
                main("Use the Essentials") { model.step = .done }
                link("Make every button work…") { model.mode = .everyButton; model.step = .helper }
            }
        }
    }

    /// With `chosen` set the card is one of two options to pick from; nil shows it as information.
    @ViewBuilder
    private func card(_ title: String, _ text: String, _ access: String, _ symbol: String, _ color: Color,
                      chosen: Bool? = nil, pick: @escaping () -> Void = {}) -> some View {
        let content = HStack(alignment: .top, spacing: 12) {
            if let chosen {
                Image(systemName: chosen ? "largecircle.fill.circle" : "circle").font(.title2)
                    .foregroundStyle(chosen ? Color.accentColor : .secondary)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline)
                Text(text).fixedSize(horizontal: false, vertical: true)
                Label { Text(access) } icon: { Image(systemName: symbol).foregroundStyle(color) }.font(.callout.weight(.medium))
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 12).fill(.quaternary.opacity(0.5)))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.accentColor, lineWidth: chosen == true ? 2 : 0))
        if let chosen {
            Button(action: pick) { content.contentShape(Rectangle()) }.buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
        } else {
            content
        }
    }

    // MARK: 3. The helper

    private var helper: some View {
        VStack(spacing: 16) {
            VStack(spacing: 6) {
                Image(nsImage: SetupModel.helperIcon).resizable().frame(width: 84, height: 84)
                    .onDrag { NSItemProvider(object: SetupModel.helperURL as NSURL) }
                    .help("Drag this into the list in System Settings")
                    .accessibilityLabel("Taprow Touch, draggable")
                Text("Taprow Touch").font(.headline)
                Text("This is the name to look for").font(.callout).foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 14) {
                row(1, "Open the list", "System & App Protection Override, in System Settings.")
                row(2, "Add Taprow Touch", "Click + at the list and choose Taprow Touch under Recently Requested. Or drag the icon above into the list.")
                row(3, "Check the name on the red screen", "macOS warns that the app can reach everything. That is true. It must say “Taprow Touch”. If it names anything else, click Cancel.")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
            if model.asked {
                HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Waiting for macOS. This continues by itself.").foregroundStyle(.secondary) }
            }
            main(model.asked ? "Open the List Again" : "Open System Settings") { model.askTouch(); model.asked = true }
            HStack(spacing: 20) {
                link("Use the essentials instead") { model.asked = false; model.step = .done }
                link("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([SetupModel.helperURL]) }
            }
        }
    }

    private func row(_ number: Int, _ title: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(number)").font(.callout.bold()).foregroundStyle(.white).frame(width: 24, height: 24)
                .background(Circle().fill(Color.accentColor))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).fontWeight(.semibold)
                Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: 4. Try it

    private var done: some View {
        VStack(spacing: 22) {
            header(model.tapped ? "That’s it" : "Try it",
                   model.tapped ? "Taprow lives in your menu bar. Hide your Dock and the bar moves to the very bottom."
                   : "Click the volume button on the bar at the bottom of your screen.")
            status(model.tapped, model.tapped ? "Your click arrived" : "Waiting for your click",
                   model.touchAllowed && model.mode == .everyButton ? "Every button works." : (TouchHelper.possible ? "Brightness, volume, mute and Siri work. For the rest, choose Set Up Taprow… in the menu bar." : "Brightness, volume, mute and Siri work."))
            Toggle("Open Taprow when I log in", isOn: $login)
                .onChange(of: login) { _, on in
                    do { if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } }
                    catch { login = SMAppService.mainApp.status == .enabled }
                }
            Spacer(minLength: 0)
            main("Done") { model.finish() }
        }
    }
}

final class SetupWindow: NSWindow {
    init(model: SetupModel) {
        super.init(contentRect: CGRect(x: 0, y: 0, width: 500, height: 510), styleMask: [.titled, .closable, .fullSizeContentView],
                   backing: .buffered, defer: false)
        title = "Set Up Taprow"
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
        isMovableByWindowBackground = false
        isReleasedWhenClosed = false
        contentView = NSHostingView(rootView: SetupView(model: model))
        setContentSize(CGSize(width: 500, height: 510))
        center()
    }

    /// Stays in view at the left edge, so it covers neither System Settings nor the macOS warning.
    func stepAside() {
        level = .floating
        guard let area = (screen ?? .main)?.visibleFrame else { return }
        setFrameOrigin(CGPoint(x: area.minX + 16, y: area.midY - frame.height / 2))
    }

    func comeBack() {
        level = .normal
        NSApp.activate()
        makeKeyAndOrderFront(nil)
        orderFrontRegardless() // after a restart macOS may not let Taprow come forward by itself
    }
}
