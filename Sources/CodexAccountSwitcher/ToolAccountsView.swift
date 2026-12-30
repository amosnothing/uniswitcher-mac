import SwiftUI
import SwitcherCore

/// Home and Manage Accounts use the same rows. Only Manage exposes editing.
struct ToolAccountsView: View {
    @ObservedObject var model: AppModel
    let client: SwitcherClientTool
    var edit: ((ClientConfiguration?) -> Void)? = nil
    @ViewState private var pendingDeletion: ToolAccountProfile?
    @ViewState private var pendingSwitch: ToolAccountProfile?
    @ViewState private var pendingRemoval: ClientConfiguration?

    var body: some View {
        let profiles = model.clientConfigurations.filter { $0.client == client }
        VStack(alignment: .leading, spacing: 10) {
            if let notice = model.toolNotice {
                Text(notice).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if client == .claudeCode { claudeLogins }
            Text(model.text("manual_accounts_section")).font(.caption).foregroundStyle(.secondary)
            if profiles.isEmpty && edit == nil {
                Text(model.text("client_manage_hint"))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if !profiles.isEmpty {
                CappedScrollList(items: profiles, limit: client == .claudeCode ? 3 : 6) { items in
                    VStack(spacing: 6) {
                        ForEach(items) { profile in configurationRow(profile) }
                    }
                }
            }
            if let edit {
                if client == .claudeCode && !model.claudeManualAPIConfiguration.isEmpty
                    && model.appliedClientIDs[client] == nil
                {
                    Button(model.text("client_import")) {
                        let api = model.claudeManualAPIConfiguration
                        do {
                            try model.configurationStore.save(
                                ClientConfiguration(
                                    client: .claudeCode, name: URL(string: api.baseURL)?.host ?? "Claude Code",
                                    connection: api))
                            model.refreshConfigurations()
                        } catch { model.reportConfigurationError(error) }
                    }
                    .disabled(
                        model.claudeManualAPIConfiguration.baseURL.isEmpty
                            || model.claudeManualAPIConfiguration.authToken.isEmpty)
                }
                Button {
                    edit(nil)
                } label: {
                    Label(model.text("add_manual_configuration"), systemImage: "plus")
                        .frame(maxWidth: .infinity, alignment: .leading).padding(8)
                }
                .buttonStyle(QuietButtonStyle())
            }
        }
        .padding(12)
        .disabled(model.isToolBusy || model.isMutating)
        .alert(
            pendingRemoval.map {
                model.format(client == .workBuddy ? "workbuddy_delete_confirm" : "client_delete_confirm", $0.name)
            } ?? "",
            isPresented: Binding(get: { pendingRemoval != nil }, set: { if !$0 { pendingRemoval = nil } })
        ) {
            Button(model.text("tool_delete"), role: .destructive) {
                if let profile = pendingRemoval { removeConfiguration(profile) }
            }
            Button(model.text("cancel"), role: .cancel) {}
        }
    }

    private func removeConfiguration(_ profile: ClientConfiguration) {
        do {
            try model.configurationStore.delete(profile)
            model.refreshConfigurations()
            model.toolNotice = nil
        } catch { model.reportConfigurationError(error) }
    }

    private func configurationRow(_ profile: ClientConfiguration) -> some View {
        let active = model.appliedClientIDs[client] == profile.id
        return HStack(spacing: 9) {
            AccountAvatar(initials: String(profile.name.prefix(1)).uppercased(), selected: active)
            VStack(alignment: .leading, spacing: 4) {
                Text(profile.name).fontWeight(.medium).help(profile.name)
                Text(profile.connection.modelID.isEmpty ? profile.connection.baseURL : profile.connection.modelID)
                    .font(.caption).foregroundStyle(.secondary).truncationMode(.middle)
                    .help(profile.connection.modelID.isEmpty ? profile.connection.baseURL : profile.connection.modelID)
            }
            .lineLimit(1)
            Spacer(minLength: 2)
            if let edit {
                Button {
                    edit(profile)
                } label: {
                    Image(systemName: "pencil")
                }
                .accessibilityLabel(model.text("edit_manual_configuration"))
                Button(role: .destructive) {
                    if active || model.configurationStore.requiresDeletionConfirmation(profile) {
                        pendingRemoval = profile
                    } else {
                        removeConfiguration(profile)
                    }
                } label: {
                    Image(systemName: "trash")
                }
                .disabled(active && client != .workBuddy)
                .accessibilityLabel(model.text("tool_delete"))
            }
            if active {
                StatusBadge(title: model.text(client == .workBuddy ? "workbuddy_default" : "active"))
            } else {
                Button(model.text("tool_switch")) { model.applyConfiguration(profile) }.fixedSize()
            }
        }
        .buttonStyle(.borderless)
        .padding(10)
        .modifier(SurfaceCard(selected: active))
    }

    private var claudeLogins: some View {
        let profiles = model.toolProfiles[.claudeCode] ?? []
        return VStack(alignment: .leading, spacing: 6) {
            if let live = model.toolLiveIdentities[.claudeCode] {
                Label(model.text("tool_current") + ": " + live, systemImage: "person.crop.circle.badge.checkmark")
                    .font(.caption).lineLimit(1)
            }
            CappedScrollList(items: profiles, limit: 3) { items in
                VStack(spacing: 6) {
                    ForEach(items) { profile in
                        ToolAccountRowView(
                            profile: profile,
                            isActive: model.claudeManualAPIConfiguration.isEmpty
                                && model.toolActiveProfileIDs[.claudeCode] == profile.id,
                            switchTitle: model.text("tool_switch"), deleteTitle: model.text("tool_delete"),
                            activeTitle: model.text("tool_active"), showsDelete: edit != nil,
                            onSwitch: { pendingSwitch = profile }, onDelete: { pendingDeletion = profile })
                    }
                }
            }
            HStack {
                Button(model.text("tool_save_current")) { Task { await model.saveCurrentToolAccount(.claudeCode) } }
                if !model.claudeManualAPIConfiguration.isEmpty {
                    Button(model.text("client_use_login")) { model.clearClaudeOverride() }
                }
                if model.isToolBusy { ProgressView().controlSize(.small) }
            }
            .controlSize(.small)
            Divider()
        }
        .alert(
            pendingDeletion.map { model.format("tool_delete_confirm", $0.displayTitle) } ?? "",
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } })
        ) {
            Button(model.text("tool_delete"), role: .destructive) {
                if let profile = pendingDeletion { Task { await model.deleteToolAccount(profile) } }
            }
            Button(model.text("cancel"), role: .cancel) {}
        }
        .alert(
            pendingSwitch?.displayTitle ?? "",
            isPresented: Binding(get: { pendingSwitch != nil }, set: { if !$0 { pendingSwitch = nil } })
        ) {
            Button(model.text("tool_switch")) {
                if let profile = pendingSwitch { Task { await model.switchToolAccount(profile) } }
            }
            Button(model.text("cancel"), role: .cancel) {}
        } message: {
            Text(model.text("claude_restart_hint"))
        }
    }
}

struct ClientConfigurationForm: View {
    @ObservedObject var model: AppModel
    let client: SwitcherClientTool
    let editing: ClientConfiguration?
    let onBack: () -> Void
    @StateObject private var draft = ManualConfigurationDraft()

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(client.displayName).font(.headline)
                    FieldGroup {
                        FormField(model: model, key: "configuration_name") {
                            TextField("My API", text: $draft.name)
                        }
                        Hairline()
                        FormField(model: model, key: "upstream_format") {
                            if client != .claudeCode {
                                Picker(model.text("upstream_format"), selection: $draft.format) {
                                    Text("Chat Completions").tag(UpstreamAPIFormat.chatCompletions)
                                    Text("Responses").tag(UpstreamAPIFormat.responses)
                                }
                                .labelsHidden()
                            } else {
                                Text("Anthropic Messages").foregroundStyle(.secondary)
                            }
                        }
                        Hairline()
                        FormField(model: model, key: "api_base_url") {
                            TextField(
                                client == .claudeCode ? "https://api.example.com" : "https://api.example.com/v1",
                                text: $draft.domain
                            )
                            .modifier(APIFieldStyle())
                        }
                        Hairline()
                        FormField(model: model, key: "api_key") {
                            SecureField(model.text("api_key"), text: $draft.key)
                                .modifier(APIFieldStyle())
                        }
                        Hairline()
                        HStack {
                            Button(model.text(draft.isFetching ? "fetching_models" : "fetch_models")) {
                                draft.fetchModels()
                            }
                            .disabled(!draft.canFetch || draft.isFetching)
                            if !draft.models.isEmpty {
                                Menu(model.text("available_models")) {
                                    ForEach(draft.models, id: \.self) { id in
                                        Button(id) { draft.selectedModel = id }
                                    }
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 30, alignment: .trailing)
                    }
                    if let error = draft.fetchError {
                        Text(error.message(language: model.settings.language)).font(.caption).foregroundStyle(.red)
                    }
                    FieldGroup {
                        FormField(model: model, key: client == .claudeCode ? "manual_model_id" : "model_id") {
                            TextField(
                                model.text(
                                    client == .claudeCode ? "optional_model_placeholder" : "required_model_placeholder"),
                                text: $draft.selectedModel)
                        }
                    }
                    if !draft.isModelIDValid {
                        Text(model.text("invalid_model_id")).font(.caption).foregroundStyle(.red)
                    }
                    Text(model.text("client_save_hint")).font(.caption).foregroundStyle(.secondary)
                }
                .padding(16)
                .padding(.bottom, 16)
            }
            .frame(height: 380)
            Hairline()
            HStack {
                Spacer()
                Button(model.text("cancel"), action: onBack)
                Button(model.text("save_manual_configuration"), action: save)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!draft.canSave || (client != .claudeCode && draft.manualModelID == nil))
            }
            .padding(16)
        }
        .tint(nil)
        .accentColor(nil)
        .textFieldStyle(.roundedBorder)
        .onAppear {
            draft.format = editing?.format ?? .chatCompletions
            if let editing {
                draft.name = editing.name
                draft.domain = editing.connection.baseURL
                draft.key = editing.connection.authToken
                draft.selectedModel = editing.connection.modelID
            }
        }
        .onDisappear { draft.clearSensitiveData() }
    }

    private func save() {
        let profile = ClientConfiguration(
            id: editing?.id ?? UUID(), client: client, name: draft.name,
            connection: .init(baseURL: draft.domain, authToken: draft.key, modelID: draft.manualModelID ?? ""),
            format: draft.format)
        do {
            try model.configurationStore.save(profile, replacing: editing)
            model.refreshConfigurations()
            model.toolNotice = model.text("client_save_hint")
            onBack()
        } catch { model.reportConfigurationError(error) }
    }
}
