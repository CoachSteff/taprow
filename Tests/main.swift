import AppKit

// A plain test runner: each test file adds a function to `tests`, `./test.sh` runs them all.
var failures = 0
func check(_ ok: Bool, _ what: String, file: String = #fileID, line: Int = #line) {
    if !ok { failures += 1; print("FAIL \(file):\(line) \(what)") }
}

let tests: [(String, () -> Void)] = [
    ("bar layout", testBarLayout),
    ("touch mode", testTouchMode),
    ("bar choice", testBarChoice),
    ("dock choice", testDockChoice),
    ("dock placement", testDockPlacement),
    ("controls", testControls),
    ("essentials", testEssentials),
    ("capture", testCapture),
    ("settings", testSettings),
]

for (name, run) in tests {
    let before = failures
    run()
    print(failures == before ? "ok   \(name)" : "FAIL \(name)")
}
print(failures == 0 ? "\(tests.count) tests passed" : "\(failures) checks failed")
exit(failures == 0 ? 0 : 1)
