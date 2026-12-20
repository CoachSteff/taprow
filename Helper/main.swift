// Taprow Touch: the only part of Taprow that may hold "System & App Protection Override".
// It runs the simulated Touch Bar and passes touches on to it. Nothing else: no files, no network,
// no keyboard, no screen. Keep it that small.
//
// Taprow starts it and talks to it over a private pipe:
//   in:   "down x y", "drag x y", "up x y" in bar points, and "ask" to request the permission
//   out:  "allowed 0" or "allowed 1"
// It ends when the pipe closes, so it never outlives Taprow.
//
// Built without a developer certificate it cannot tell who started it. Then it only runs the bar and
// never passes on a touch, whatever access it was given.
import AppKit
import Security

setvbuf(stdout, nil, _IOLBF, 0)

func refuse(_ why: String) -> Never {
    FileHandle.standardError.write(Data("Taprow Touch: \(why)\n".utf8))
    exit(1)
}

/// The developer who signed this helper; nil for a build without a certificate.
func ownTeam() -> String? {
    var me: SecCode?, meStatic: SecStaticCode?, info: CFDictionary?
    guard SecCodeCopySelf([], &me) == errSecSuccess, let me,
          SecCodeCopyStaticCode(me, [], &meStatic) == errSecSuccess, let meStatic,
          SecCodeCopySigningInformation(meStatic, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess
    else { refuse("cannot read its own signature") }
    return (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
}

/// Only a genuine Taprow, signed by the same developer as this helper, may send touches.
func checkParent(_ team: String) {
    var parent: SecCode?, requirement: SecRequirement?
    let rule = "identifier \"io.github.coachsteff.taprow\" and anchor apple generic and certificate leaf[subject.OU] = \"\(team)\""
    guard SecCodeCopyGuestWithAttributes(nil, [kSecGuestAttributePid: getppid()] as CFDictionary, [], &parent) == errSecSuccess, let parent,
          SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess, let requirement,
          SecCodeCheckValidity(parent, [], requirement) == errSecSuccess
    else { refuse("not started by Taprow") }
}
let team = ownTeam()
if let team { checkParent(team) }
let allowed = team != nil && CGPreflightPostEventAccess()

// "check": say whether the access is there and stop. macOS gives a running program the same answer
// for as long as it lives, so Taprow asks a fresh copy.
if CommandLine.arguments.dropFirst().first == "check" {
    print("allowed \(allowed ? 1 : 0)")
    exit(0)
}

typealias CreateSimulator = @convention(c) (Int, CFDictionary?) -> Unmanaged<AnyObject>?
typealias Invalidate = @convention(c) (AnyObject) -> Void
typealias PostMouse = @convention(c) (AnyObject, UInt, CGPoint) -> Void
typealias ScreenSize = @convention(c) () -> CGSize

dlopen("/System/Library/PrivateFrameworks/DFRFoundation.framework/DFRFoundation", RTLD_NOW)
func find<T>(_ name: String, _ type: T.Type) -> T? {
    dlsym(UnsafeMutableRawPointer(bitPattern: -2), name).map { unsafeBitCast($0, to: type) }
}
guard let create = find("DFRTouchBarSimulatorCreate", CreateSimulator.self),
      let invalidate = find("DFRTouchBarSimulatorInvalidate", Invalidate.self),
      let post = find("DFRTouchBarSimulatorPostEventWithMouseActivity", PostMouse.self),
      let size = find("DFRGetScreenSize", ScreenSize.self)?(),
      // Style 2 is what macOS itself uses for its simulated Touch Bar.
      let simulator = create(2, nil)?.takeRetainedValue()
else { refuse("no simulated Touch Bar") }

print("allowed \(allowed ? 1 : 0)")

func handle(_ line: Substring) {
    if line == "ask" { if team != nil, !allowed { CGRequestPostEventAccess() }; return }
    let parts = line.split(separator: " ")
    let kinds: [Substring: NSEvent.EventType] = ["down": .leftMouseDown, "drag": .leftMouseDragged, "up": .leftMouseUp]
    guard allowed, parts.count == 3, let kind = kinds[parts[0]], let x = Double(parts[1]), let y = Double(parts[2]),
          x.isFinite, y.isFinite else { return }
    post(simulator, kind.rawValue, CGPoint(x: min(max(x, 0), size.width), y: min(max(y, 0), size.height)))
}

var pending = ""
let input = DispatchSource.makeReadSource(fileDescriptor: STDIN_FILENO, queue: .main)
input.setEventHandler {
    var bytes = [UInt8](repeating: 0, count: 4096)
    let n = read(STDIN_FILENO, &bytes, bytes.count)
    guard n > 0 else { invalidate(simulator); exit(0) }
    pending += String(decoding: bytes[0..<n], as: UTF8.self)
    while let end = pending.firstIndex(of: "\n") {
        handle(pending[..<end])
        pending.removeSubrange(...end)
    }
    if pending.count > 200 { pending = "" }
}
input.resume()
RunLoop.main.run()
