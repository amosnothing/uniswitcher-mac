// Run with swift scripts/tests/menu-bar-launch.swift after packaging on a logged-in Mac.
import AppKit

do {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: home) }

    let app = Process()
    app.executableURL = URL(fileURLWithPath: ".build/out/Products/Release/UniSwitch.app/Contents/MacOS/CodexAccountSwitcher")
    app.environment = [
        "HOME": home.path,
        "CFFIXED_USER_HOME": home.path,
        "CODEX_HOME": home.appendingPathComponent(".codex").path,
        "PATH": "/usr/bin:/bin",
    ]
    try app.run()
    defer {
        if app.isRunning { app.terminate() }
        app.waitUntilExit()
    }

    let deadline = Date().addingTimeInterval(5)
    var launched = false
    repeat {
        guard app.isRunning else { throw LaunchError.exited }
        if let running = NSRunningApplication(processIdentifier: app.processIdentifier) {
            launched = running.isFinishedLaunching && running.activationPolicy == .accessory
        }
        guard let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]]
        else { throw LaunchError.noWindowServer }
        for window in windows where window[kCGWindowOwnerPID as String] as? Int32 == app.processIdentifier {
            if window[kCGWindowLayer as String] as? Int == Int(CGWindowLevelForKey(.normalWindow)) {
                throw LaunchError.unexpectedWindow
            }
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    } while Date() < deadline
    guard launched else { throw LaunchError.notReady }
    print("UniSwitch launched as a menu bar app without a regular window.")
} catch {
    print("Launch check failed: \(error)")
    exit(1)
}

enum LaunchError: Error { case exited, noWindowServer, unexpectedWindow, notReady }
