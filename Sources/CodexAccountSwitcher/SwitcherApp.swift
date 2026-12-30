import SwitcherCore
import AppKit
import SwiftUI

/// Resolves directly to `SwiftUI.State` property wrapper rather than the SDK macro overload,
/// allowing builds under both Command Line Tools and full Xcode.
typealias ViewState<Value> = SwiftUI.State<Value>

@main
@MainActor
enum SwitcherApp {
    static func main() {
        // The status item owns the entire UI. A SwiftUI Settings scene opens a window on launch.
        let application = NSApplication.shared
        let delegate = SwitcherAppDelegate()
        application.delegate = delegate
        application.mainMenu = mainMenu(quitTitle: delegate.model.text("quit"))
        withExtendedLifetime(delegate) { application.run() }
    }

    private static func mainMenu(quitTitle: String) -> NSMenu {
        let menu = NSMenu()
        let appMenu = NSMenu()
        menu.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = appMenu
        appMenu.addItem(withTitle: quitTitle, action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        // Keep standard text editing shortcuts available in popover forms.
        let edit = NSMenu(title: "Edit")
        menu.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = edit
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        return menu
    }
}

struct MenuBarStatusLabel: View {
    @ObservedObject var model: AppModel
    @ObservedObject var updater: AppUpdater

    var body: some View {
        HStack(spacing: 4) {
            MenuBarLogo()
                .overlay(alignment: .topTrailing) {
                    if updater.availableVersion != nil {
                        Circle().fill(.blue).frame(width: 5, height: 5)
                            .offset(x: 2, y: -1)
                    }
                }
            if model.settings.showsMenuBarPercentage,
               let remainingPercent = model.displayedRemainingPercent {
                Text("\(remainingPercent)%")
                    .monospacedDigit()
            }
        }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(menuBarAccessibilityLabel)
    }

    private var menuBarAccessibilityLabel: String {
        let updateStatus = updater.availableVersion.map { ", " + model.format("update_available", $0) } ?? ""
        guard model.settings.showsMenuBarPercentage,
              let remainingPercent = model.displayedRemainingPercent
        else {
            return "UniSwitch" + updateStatus
        }
        return "UniSwitch, \(remainingPercent)%" + updateStatus
    }
}

private struct MenuBarLogo: View {
    private static let logicalSize = NSSize(width: 17.5, height: 17.5)

    private static let image: NSImage = {
        let resourceBundleName = "CodexAccountSwitcher_CodexAccountSwitcher.bundle"
        let resourceBundle = [Bundle.main.resourceURL, Bundle.main.bundleURL]
            .compactMap { $0 }
            .map { $0.appending(path: resourceBundleName) }
            .compactMap { Bundle(url: $0) }
            .first
        guard let url = resourceBundle?.url(
            forResource: "account-switcher-logo",
            withExtension: "png"
        ), let image = NSImage(contentsOf: url) else {
            preconditionFailure("Missing account-switcher-logo.png")
        }
        image.size = logicalSize
        image.isTemplate = true
        return image
    }()

    var body: some View {
        Image(nsImage: Self.image)
            .frame(width: 17.5, height: 17.5)
            .accessibilityHidden(true)
    }
}
