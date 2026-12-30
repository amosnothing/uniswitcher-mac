import AppKit
import SwiftUI
import SwitcherCore
import Testing

@testable import CodexAccountSwitcher

/// Exercise real native controls and scroll containers, rather than a bitmap-only mockup.
@MainActor
struct VisualDesignTests {
    @Test func scrollingAccountsKeepFullViewportWidth() throws {
        _ = NSApplication.shared
        let host = NSHostingView(
            rootView: ScrollableListOverlay {
                Color.clear.frame(height: 600)
            }
            .frame(width: SwitcherDesign.width, height: 200))
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: host.fittingSize),
            styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.orderFrontRegardless()
        defer { window.close() }
        host.layoutSubtreeIfNeeded()

        func scrollView(in view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView { return scroll }
            return view.subviews.lazy.compactMap { scrollView(in: $0) }.first
        }
        let scroll = try #require(scrollView(in: host))
        #expect(scroll.contentSize.width == SwitcherDesign.width)
        #expect(scroll.contentView.documentRect.height > scroll.contentSize.height)
        #expect(!scroll.hasVerticalScroller || scroll.scrollerStyle == .overlay)
    }

    @Test func compactChineseConfigurationLabels() {
        let keys = [
            "configuration_name", "api_base_url", "api_key", "manual_model_id", "upstream_format",
            "connection_mode", "account_note",
        ]
        let titles = keys.map { L10n.string($0, language: .simplifiedChinese) }
        #expect(titles == ["配置名称", "接口地址", "接口密钥", "默认模型", "接口格式", "连接模式", "账号备注"])
        #expect(FormField<EmptyView>.labelWidth(for: .simplifiedChinese) == 64)
        #expect(FormField<EmptyView>.labelWidth(for: .english) == 110)
        #expect(FormField<EmptyView>.labelWidth(for: .italian) == 110)
        #expect(L10n.string("optional_model_placeholder", language: .simplifiedChinese).contains("可选"))
        #expect(!L10n.string("required_model_placeholder", language: .simplifiedChinese).contains("可选"))
    }

    @Test(arguments: [AppLanguage.english, .simplifiedChinese, .italian], [ColorScheme.dark, .light])
    func nativePagesKeepTheirWidthAndFitTheScreen(language: AppLanguage, scheme: ColorScheme) async throws {
        _ = NSApplication.shared
        let root = FileManager.default.temporaryDirectory.appending(path: "visual-design-\(UUID())")
        defer { try? FileManager.default.removeItem(at: root) }
        let store = AccountStore(baseURL: root.appending(path: "store"), activeHomeURL: root.appending(path: "home"))
        for (index, name) in ["Personal workspace", "Engineering", "Research"].enumerated() {
            let profile = AccountProfile(
                id: UUID(), displayName: name,
                email: index == 1
                    ? String(repeating: "workspace", count: 10) + "@example.test" : "workspace\(index)@example.test",
                accountID: "visual-\(index)", createdAt: Date())
            let home = try await store.createProfileDirectory(id: profile.id)
            try Data("fixture".utf8).write(to: home.appending(path: "auth.json"))
            try await store.addProfile(profile)
            try await store.cacheWeeklyUsage(
                WeeklyUsage(
                    remainingPercent: index == 2 ? 0 : 82 - index * 28,
                    resetsAt: Date(timeIntervalSince1970: 1_800_000_000),
                    fiveHourRemainingPercent: 92 - index * 10,
                    fiveHourResetsAt: Date(timeIntervalSince1970: 1_799_900_000),
                    resetCreditsRemaining: index == 0 ? 1 : 0,
                    planType: ["team", "pro", "plus"][index]),
                profileID: profile.id)
        }
        let apiID = try await store.addManualConfiguration(
            name: "API Workspace", domain: String(repeating: "long.", count: 12) + "api.example.test",
            key: "visual-fixture-only", modelID: nil)
        try await store.activateTargetCredential(id: apiID)
        try await store.commitActiveAccountID(apiID)
        let suite = root.lastPathComponent
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = AppModel(
            store: store, codex: VisualClient(), switchService: VisualSwitch(), clientDefaults: defaults)
        model.toolAccountService = ToolAccountService(baseURL: root, homeDirectory: root, keychain: nil)
        await model.start()
        await model.setLanguage(language)
        let updater = AppUpdater()
        let draft = ManualConfigurationDraft(client: VisualModels())
        draft.name = "API Workspace"
        draft.domain = "https://" + String(repeating: "long.", count: 12) + "api.example.test/v1"
        draft.key = String(repeating: "visual-fixture-only", count: 4)
        await draft.fetchModels()?.value
        #expect(draft.canSave && draft.selectedModel.isEmpty)
        var pages: [(String, AnyView)] = [
            ("accounts", AnyView(MenuBarPopover(model: model, updater: updater))),
            ("clients", AnyView(ClientDropdown(model: model, canManage: true) { _, _ in })),
            ("manage", AnyView(ManageAccountsView(model: model, onBack: {}))),
            ("settings", AnyView(SettingsView(model: model, updater: updater, onBack: {}))),
            (
                "manual",
                AnyView(
                    VStack(spacing: 0) {
                        PopoverHeader(
                            title: model.text("add_manual_configuration"), backTitle: model.text("back"), onBack: {})
                        Divider()
                        ManualConfigurationForm(model: model, draft: draft, onBack: {})
                    })
            ),
        ]
        for client in [SwitcherClientTool.deepSeek, .workBuddy, .claudeCode] {
            let form = ClientConfigurationForm(model: model, client: client, editing: nil, onBack: {})
            pages.append(("\(client.rawValue)-form", AnyView(form)))
            let preview = AppModel(
                store: store, codex: VisualClient(), switchService: VisualSwitch(), clientDefaults: defaults)
            preview.toolAccountService = model.toolAccountService
            await preview.setLanguage(language)
            preview.selectedClientTool = client
            preview.clientConfigurations = ["Personal", "Work"].map { name in
                ClientConfiguration(
                    client: client, name: name,
                    connection: .init(baseURL: "https://example.test/v1", authToken: "fixture", modelID: "model-1"))
            }
            preview.appliedClientIDs[client] = preview.clientConfigurations.first?.id
            pages.append(("\(client.rawValue)-manage", AnyView(ManageAccountsView(model: preview, onBack: {}))))
        }
        for (name, page) in pages {
            let width: CGFloat = name == "clients" ? 240 : SwitcherDesign.width
            let host = NSHostingController(
                rootView:
                    page
                    .frame(width: width)
                    .background(.regularMaterial)
                    .tint(SwitcherDesign.accent)
                    .environment(\.colorScheme, scheme))
            let size = host.sizeThatFits(in: NSSize(width: SwitcherDesign.width, height: .greatestFiniteMagnitude))
            #expect(size.width == width)
            #expect(size.height > 100 && size.height < 720)
            if name == "accounts" {
                // Three dual-quota cards and one API card should fit in a compact popover.
                #expect(size.height < 500)
            }
            let window = NSWindow(
                contentRect: NSRect(origin: .zero, size: size),
                styleMask: [.borderless], backing: .buffered, defer: false)
            window.isReleasedWhenClosed = false
            window.appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
            window.contentViewController = host
            window.setContentSize(size)
            window.orderFrontRegardless()
            defer { window.close() }
            host.view.layoutSubtreeIfNeeded()
            host.view.displayIfNeeded()
            let bitmap = try #require(host.view.bitmapImageRepForCachingDisplay(in: host.view.bounds))
            host.view.cacheDisplay(in: host.view.bounds, to: bitmap)
            #expect(bitmap.pixelsWide > 0 && bitmap.pixelsHigh > 0)
            if let directory = ProcessInfo.processInfo.environment["SWITCHER_POPOVER_CAPTURE_DIR"] {
                let url = URL(fileURLWithPath: directory)
                try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                try #require(bitmap.representation(using: .png, properties: [:]))
                    .write(
                        to: url.appending(
                            path: "\(name)-\(language.rawValue)-\(scheme == .dark ? "dark" : "light").png"))
            }
        }
        // Rendering the optional controls must not invent a default model.
        #expect(draft.selectedModel.isEmpty)
    }
}

private struct VisualModels: ModelListFetching {
    func fetchModels(domain: String, key: String) async throws -> [String] { ["model-a", "model-b"] }
}

private struct VisualClient: AccountClient {
    func readIdentity(profileHome: URL) async throws -> AccountIdentity { throw ModelListError.requestFailed }
    func readWeeklyUsage(profileHome: URL) async throws -> WeeklyUsage { throw ModelListError.requestFailed }
    func login(profileHome: URL) async throws -> AccountIdentity { throw ModelListError.requestFailed }
    func consumeResetCredit(profileHome: URL, creditID: String, idempotencyKey: String) async throws
        -> ResetCreditOutcome
    {
        throw ModelListError.requestFailed
    }
}

private struct VisualSwitch: SwitchServicing {
    func switchAccount(to targetID: UUID) async throws { throw ModelListError.requestFailed }
}
