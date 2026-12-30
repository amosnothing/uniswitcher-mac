import AppKit
import SwiftUI
import SwitcherCore

struct ClientIcon: View {
    let client: SwitcherClientTool
    var isShortcut = false
    @Environment(\.colorScheme) private var colorScheme

    private static let shortcutImages = Dictionary(
        uniqueKeysWithValues: SwitcherClientTool.allCases.compactMap { client in
            bundledIcon(for: client).map { (client, $0) }
        })

    // Resolve once per launch so account refreshes don't query Launch Services.
    private static let images: [SwitcherClientTool: NSImage] = Dictionary(
        uniqueKeysWithValues: SwitcherClientTool.allCases.compactMap { client -> (SwitcherClientTool, NSImage)? in
            let workspace = NSWorkspace.shared
            if let identifier = bundleIdentifier(for: client),
                let url = workspace.urlForApplication(withBundleIdentifier: identifier),
                usesApplicationIcon(for: client, at: url)
            {
                return (client, workspace.icon(forFile: url.path))
            }
            return shortcutImages[client].map { (client, $0) }
        })

    // ChatGPT can register under com.openai.codex, but has a different product icon.
    static func usesApplicationIcon(for client: SwitcherClientTool, at url: URL) -> Bool {
        client != .codex || url.deletingPathExtension().lastPathComponent.localizedCaseInsensitiveContains("Codex")
    }

    static func bundleIdentifier(for client: SwitcherClientTool) -> String? {
        switch client {
        case .codex: "com.openai.codex"
        case .claudeCode: nil  // Always use the bundled Claude mark, independent of Claude Desktop.
        case .deepSeek: nil  // Use the same transparent whale as the shortcut.
        case .workBuddy: "com.tencent.workbuddy.mac"
        }
    }

    static func bundledIcon(for client: SwitcherClientTool) -> NSImage? {
        Bundle.module.url(forResource: "client-\(client.rawValue)", withExtension: "png")
            .flatMap { NSImage(contentsOf: $0) }
    }

    var body: some View {
        Group {
            if let image = isShortcut ? Self.shortcutImages[client] : Self.images[client] {
                Image(nsImage: image)
                    .renderingMode(.original)
                    .resizable()
                    .scaledToFit()
            } else {
                Text(client.displayName).font(.caption2).minimumScaleFactor(0.5)
            }
        }
        .frame(width: 18, height: 18)
        .frame(width: 28, height: 28)
        .background {
            let tile = RoundedRectangle(cornerRadius: 7, style: .continuous)
            tile.fill(Color.white.opacity(colorScheme == .dark ? 0.12 : 0.9))
                .overlay(tile.strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.06), radius: 1.5, y: 0.5)
        }
        .accessibilityHidden(true)
    }
}

private struct ClientShortcutStyle: ButtonStyle {
    @ViewState private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.primary.opacity(configuration.isPressed ? 0.11 : hovering ? 0.06 : 0))
                    .allowsHitTesting(false)
            }
            .contentShape(RoundedRectangle(cornerRadius: 7))
            .onHover { hovering = $0 }
    }
}

struct ClientToolPicker: View {
    @ObservedObject var model: AppModel
    let onManage: (() -> Void)?
    @ViewState private var isOpen = false

    var body: some View {
        HStack(spacing: 4) {
            Button {
                isOpen.toggle()
            } label: {
                HStack(spacing: 8) {
                    ClientIcon(client: model.selectedClientTool)
                    Text(model.selectedClientTool.displayName).font(.headline).lineLimit(1)
                    let count = model.accountCount(for: model.selectedClientTool)
                    Text(count.formatted())
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.05), in: Capsule())
                        .accessibilityLabel(model.text("accounts") + ": " + count.formatted())
                    Image(systemName: "chevron.down").font(.caption).foregroundStyle(.secondary)
                }
                .padding(5)
            }
            .buttonStyle(QuietButtonStyle())
            .help(model.text("client_tool"))
            .popover(isPresented: $isOpen, arrowEdge: .top) {
                ClientDropdown(model: model, canManage: onManage != nil) { client, manage in
                    isOpen = false
                    model.selectedClientTool = client
                    if manage { onManage?() }
                }
            }
            Spacer(minLength: 4)
            ForEach(model.clientShortcuts) { client in
                Button {
                    model.selectedClientTool = client
                } label: {
                    ClientIcon(client: client, isShortcut: true)
                }
                .buttonStyle(ClientShortcutStyle())
                .accessibilityLabel(client.displayName)
                .help(client.displayName)
            }
        }
        .disabled(model.isAddingAccount || model.isToolBusy || model.isMutating || model.isRoutingBusy)
    }
}

struct ClientDropdown: View {
    @ObservedObject var model: AppModel
    let canManage: Bool
    let select: (SwitcherClientTool, Bool) -> Void
    @ViewState private var query = ""

    @ViewState private var highlighted: SwitcherClientTool?
    @FocusState private var searching: Bool
    @FocusState private var focusedClient: SwitcherClientTool?
    @FocusState private var focusedManage: SwitcherClientTool?

    static func next(_ current: SwitcherClientTool?, in clients: [SwitcherClientTool], step: Int) -> SwitcherClientTool?
    {
        guard let current, let index = clients.firstIndex(of: current) else {
            return step > 0 ? clients.first : clients.last
        }
        return clients[(index + step + clients.count) % clients.count]
    }

    static func matches(_ query: String) -> [SwitcherClientTool] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return SwitcherClientTool.allCases.filter {
            term.isEmpty || $0.displayName.localizedCaseInsensitiveContains(term)
        }
    }

    var body: some View {
        let clients = Self.matches(query)
        let configured = clients.filter { model.accountCount(for: $0) > 0 }
        let more = clients.filter { model.accountCount(for: $0) == 0 }
        let ordered = configured + more
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField(model.text("search_clients"), text: $query)
                    .textFieldStyle(.plain)
                    .focused($searching)
                    .onSubmit {
                        if let client = highlighted ?? ordered.first { select(client, false) }
                    }
            }
            .padding(.horizontal, 8)
            .frame(height: 28)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))
            if clients.isEmpty {
                Text(model.text("no_matching_clients")).foregroundStyle(.secondary).padding()
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 3) {
                        group("configured_clients", configured)
                        group("more_clients", more)
                    }
                }
                .focusEffectDisabled()
                .frame(maxHeight: 300)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(width: 240)
        .background(.regularMaterial)
        .monospacedDigit()
        .onAppear { searching = true }
        .onChange(of: ordered) { _, _ in highlighted = nil }
        .onKeyPress(keys: [.upArrow, .downArrow]) { event in
            highlighted = Self.next(highlighted, in: ordered, step: event.key == .downArrow ? 1 : -1)
            return .handled
        }
    }

    @ViewBuilder
    private func group(_ title: String, _ clients: [SwitcherClientTool]) -> some View {
        if !clients.isEmpty {
            Text(model.text(title)).font(.caption).foregroundStyle(.secondary).padding(5)
            ForEach(clients) { client in
                let count = model.accountCount(for: client)
                let isFocused = focusedClient == client || highlighted == client
                HStack(spacing: 2) {
                    Button {
                        select(client, false)
                    } label: {
                        HStack(spacing: 8) {
                            ClientIcon(client: client)
                            Text(client.displayName).lineLimit(1)
                            Spacer()
                            if count > 0 { Text(count.formatted()).foregroundStyle(.secondary) }
                            if client == model.selectedClientTool { Image(systemName: "checkmark") }
                        }
                        .padding(5)
                    }
                    .focused($focusedClient, equals: client)
                    .accessibilityAddTraits(client == model.selectedClientTool ? .isSelected : [])
                    if count == 0 && canManage {
                        Button {
                            select(client, true)
                        } label: {
                            Image(systemName: "plus").frame(width: 28, height: 28)
                        }
                        .focused($focusedManage, equals: client)
                        .background(Color.primary.opacity(focusedManage == client ? 0.09 : 0),
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .accessibilityLabel(model.text("manage") + " " + client.displayName)
                        .help(model.text("manage"))
                    }
                }
                .buttonStyle(QuietButtonStyle())
                .background(
                    Color.primary.opacity(isFocused ? 0.09 : client == model.selectedClientTool ? 0.06 : 0),
                    in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }
        }
    }
}

/// Compact account row for external tools, mirroring the Codex account rows:
/// identity title, active badge, last-used relative time, switch/delete.
struct ToolAccountRowView: View {
    let profile: ToolAccountProfile
    let isActive: Bool
    let switchTitle: String
    let deleteTitle: String
    let activeTitle: String
    var showsDelete: Bool = true
    var onSwitch: () -> Void
    var onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            AccountAvatar(initials: String(profile.displayTitle.prefix(1)).uppercased(), selected: isActive)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(profile.displayTitle)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    if isActive {
                        StatusBadge(title: activeTitle)
                    }
                }
                if let lastUsed = profile.lastUsedAt {
                    Text(lastUsed, style: .relative).monospacedDigit()
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if !isActive {
                Button(switchTitle, action: onSwitch)
                    .font(.system(size: 11, weight: .medium))
                    .buttonStyle(.borderless)
            }
            if showsDelete {
                Button(deleteTitle, action: onDelete).disabled(isActive)
                    .font(.system(size: 11))
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .modifier(SurfaceCard(selected: isActive))
    }
}
