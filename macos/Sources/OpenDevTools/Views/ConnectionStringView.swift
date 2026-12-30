import SwiftUI

struct ConnectionStringView: View {
    @ObservedObject var store: ConnStrStore
    @ObservedObject var nav: NavStore

    private var exportFormats: [(key: String, label: String)] {
        nav.selectedDialect.supportedExports
    }

    private var activeOutputResult: ConnStrResultDTO? {
        store.outputResult ?? store.result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            inputSection

            HStack(alignment: .top, spacing: 14) {
                connectionGroup
                    .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
                parametersGroup
                    .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
            }
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)

            outputSection
                .layoutPriority(1)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onAppear {
            store.ensureInitialized(nav: nav)
        }
    }

    // MARK: - Zone 1: Original Input & Diagnostics

    private var inputSection: some View {
        let trimmed = store.rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let isEmpty = trimmed.isEmpty && !store.isEditedFromInput
        let diagSource = store.isEditedFromInput ? activeOutputResult : store.result
        let diags = diagSource?.diagnostics ?? []
        let hasError = diags.contains { $0.sev == "err" }
        let statusColor: Color = isEmpty ? .secondary : (diags.isEmpty ? .green : (hasError ? .red : .orange))
        let hasExpandedDetails = store.showDetails && !diags.isEmpty
        let showModifiedControls = store.isEditedFromInput && !(activeOutputResult?.outputs.uri.isEmpty ?? true)

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Text("INPUT")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)

                if showModifiedControls {
                    Text("Modified below")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(Color.orange.opacity(0.14), in: Capsule())
                } else if !trimmed.isEmpty {
                    Text("Original")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                if showModifiedControls {
                    if !trimmed.isEmpty {
                        Button("Reset") {
                            store.resetFieldEdits(nav: nav)
                        }
                        .buttonStyle(.borderless)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                    }

                    Button("Apply to Input") {
                        store.applyOutputToInput(nav: nav)
                    }
                    .buttonStyle(.borderless)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Color.accentColor)
                }
            }
            .frame(height: 18)

            VStack(spacing: 0) {
                ZStack(alignment: .topTrailing) {
                    PlainCodeEditor(
                        text: Binding(
                            get: { store.rawInput },
                            set: { store.updateRawInput($0, nav: nav) }
                        ),
                        fontSize: 12,
                        maskedDisplay: (nav.maskSecrets && !trimmed.isEmpty && (store.result?.ok ?? false))
                            ? (store.result?.outputs.redacted ?? "")
                            : nil,
                        isMaskEnabled: nav.maskSecrets,
                        externalRevision: store.externalEditRevision,
                        language: .connstr(highlightBroken: true),
                        maskedLanguage: .connstr(highlightBroken: false),
                        onMaskedEdit: { store.updateMaskedInlineInput($0, nav: nav) }
                    )
                    .padding(.vertical, 2)
                    .padding(.leading, 2)
                    .padding(.trailing, 34)
                    .frame(height: 52)

                    InlineCopyButton(
                        id: "conn-input",
                        nav: nav,
                        help: nav.maskSecrets ? "Copy redacted input" : "Copy original input (Concealed)",
                        isDisabled: isEmpty
                    ) {
                        let val = nav.maskSecrets ? (store.result?.outputs.redacted ?? "") : store.rawInput
                        PasteboardService.copy(val, concealed: !nav.maskSecrets)
                        nav.showToast(nav.maskSecrets ? "Copied redacted input" : "Copied original input (Concealed)")
                    }
                    .padding(6)
                }

                Divider()

                HStack(spacing: 8) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)

                    if isEmpty {
                        Text("Ready")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)
                    } else if diags.isEmpty {
                        Text(store.result?.is_ado_net == true ? "Valid ADO.NET connection string" : "Valid RFC 3986 connection URI")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.green)
                    } else {
                        Text("\(diags.count) issue\(diags.count == 1 ? "" : "s"): \(diags.prefix(2).map(\.msg).joined(separator: " · "))")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(statusColor)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }

                    Spacer()

                    if !diags.isEmpty {
                        Button(store.showDetails ? "Hide" : "Details (\(diags.count))") {
                            store.showDetails.toggle()
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                    }

                    if store.undoStack != nil {
                        Button("Undo") {
                            store.undoFix(nav: nav)
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                    }

                    if !diags.isEmpty {
                        Button("Auto-Fix") {
                            store.autoFix(nav: nav)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        .keyboardShortcut("f", modifiers: [.command, .shift])
                    }
                }
                .frame(minHeight: 30)
                .padding(.horizontal, 10)
                .background(
                    Color(nsColor: .controlBackgroundColor).opacity(0.6),
                    in: UnevenRoundedRectangle(
                        topLeadingRadius: 0,
                        bottomLeadingRadius: hasExpandedDetails ? 0 : 8,
                        bottomTrailingRadius: hasExpandedDetails ? 0 : 8,
                        topTrailingRadius: 0,
                        style: .continuous
                    )
                )

                if hasExpandedDetails {
                    Divider()
                    ScrollView {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(diags) { d in
                                HStack(spacing: 6) {
                                    Image(systemName: d.sev == "err" ? "exclamationmark.circle.fill" : "exclamationmark.triangle.fill")
                                        .font(.caption2)
                                        .frame(width: 12)
                                        .foregroundStyle(d.sev == "err" ? .red : .orange)
                                    Text(d.msg)
                                        .font(.caption)
                                        .foregroundStyle(d.sev == "err" ? .red : .orange)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                    }
                    .frame(maxHeight: min(CGFloat(diags.count) * 20 + 12, 70))
                }
            }
            .background(
                Color(nsColor: .textBackgroundColor),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
            )
        }
    }

    // MARK: - Zone 2A: Connection Group (Breakdown + Component Copy)

    private var protocolOptions: [(value: String, label: String)] {
        var list = nav.selectedDialect.protocolVariants
        if !store.scheme.isEmpty && !list.contains(where: { $0.value == store.scheme }) {
            list.append((value: store.scheme, label: "\(store.scheme)://"))
        }
        return list
    }

    private var connectionGroup: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("CONNECTION")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .frame(height: 18)

            VStack(spacing: 0) {
                formRow("Protocol") {
                    Picker("Protocol", selection: Binding(
                        get: { store.scheme },
                        set: { newVal in
                            store.scheme = newVal
                            if newVal == "mongodb+srv" {
                                if let first = store.hosts.first {
                                    store.hosts = [HostPortDTO(id: first.id, host: first.host, port: "")]
                                }
                            }
                            store.rebuildFromFields(nav: nav)
                        }
                    )) {
                        ForEach(protocolOptions, id: \.value) { v in
                            Text(v.label).tag(v.value)
                        }
                    }
                    .pickerStyle(.menu)
                    .controlSize(.small)
                    .labelsHidden()
                    .fixedSize()
                }
                Divider()

                formRow("Host : Port") {
                    let firstHost = store.hosts.first ?? HostPortDTO(host: "", port: "")
                    let showPort = store.scheme != "mongodb+srv" || !firstHost.port.isEmpty
                    HStack(spacing: 4) {
                        TextField("host", text: Binding(
                            get: { store.hosts.first?.host ?? "" },
                            set: { val in
                                if store.hosts.isEmpty {
                                    store.hosts = [HostPortDTO(host: val, port: nav.selectedDialect.defaultPort)]
                                } else {
                                    store.hosts[0].host = val
                                }
                                store.rebuildFromFields(nav: nav)
                            }
                        ))
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, design: .monospaced))

                        RowCopyButton(
                            id: "conn-host",
                            nav: nav,
                            help: "Copy host",
                            isDisabled: firstHost.host.isEmpty
                        ) {
                            PasteboardService.copy(firstHost.host, concealed: false)
                            nav.showToast("Copied host")
                        }

                        if showPort {
                            Text(":")
                                .foregroundStyle(.tertiary)
                                .font(.system(size: 12, design: .monospaced))

                            TextField("port", text: Binding(
                                get: { store.hosts.first?.port ?? "" },
                                set: { val in
                                    if store.hosts.isEmpty {
                                        store.hosts = [HostPortDTO(host: "", port: val)]
                                    } else {
                                        store.hosts[0].port = val
                                    }
                                    store.rebuildFromFields(nav: nav)
                                }
                            ))
                            .textFieldStyle(.plain)
                            .font(.system(size: 12, design: .monospaced))
                            .frame(width: 44)

                            RowCopyButton(
                                id: "conn-port",
                                nav: nav,
                                help: "Copy port",
                                isDisabled: firstHost.port.isEmpty
                            ) {
                                PasteboardService.copy(firstHost.port, concealed: false)
                                nav.showToast("Copied port")
                            }
                        }
                    }
                }
                Divider()

                formRow("Database") {
                    HStack(spacing: 4) {
                        TextField("database", text: Binding(
                            get: { store.database },
                            set: { val in
                                store.database = val
                                store.rebuildFromFields(nav: nav)
                            }
                        ))
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, design: .monospaced))

                        RowCopyButton(
                            id: "conn-db",
                            nav: nav,
                            help: "Copy database",
                            isDisabled: store.database.isEmpty
                        ) {
                            PasteboardService.copy(store.database, concealed: false)
                            nav.showToast("Copied database")
                        }
                    }
                }
                Divider()

                formRow("Username") {
                    HStack(spacing: 4) {
                        TextField("username", text: Binding(
                            get: { store.username },
                            set: { val in
                                store.username = val
                                store.rebuildFromFields(nav: nav)
                            }
                        ))
                        .textFieldStyle(.plain)
                        .font(.system(size: 12, design: .monospaced))

                        RowCopyButton(
                            id: "conn-user",
                            nav: nav,
                            help: "Copy username",
                            isDisabled: store.username.isEmpty
                        ) {
                            PasteboardService.copy(store.username, concealed: false)
                            nav.showToast("Copied username")
                        }
                    }
                }
                Divider()

                formRow("Password") {
                    HStack(spacing: 4) {
                        let isMasked = nav.maskSecrets || store.passMaskedLocal
                        let isAdoNet = (store.scheme == "adonet") || (activeOutputResult?.is_ado_net == true)
                        let encodedPassword = activeOutputResult?.password_encoded ?? store.result?.password_encoded ?? ""

                        if isMasked {
                            SecureField("••••••••", text: Binding(
                                get: { store.password },
                                set: { val in
                                    store.password = val
                                    store.rebuildFromFields(nav: nav)
                                }
                            ))
                            .textFieldStyle(.plain)
                            .font(.system(size: 12, design: .monospaced))
                        } else if store.showRawPassword || isAdoNet {
                            TextField("password", text: Binding(
                                get: { store.password },
                                set: { val in
                                    store.password = val
                                    store.rebuildFromFields(nav: nav)
                                }
                            ))
                            .textFieldStyle(.plain)
                            .font(.system(size: 12, design: .monospaced))
                        } else {
                            Text(encodedPassword)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Button {
                            if nav.maskSecrets {
                                nav.showToast("Locked while Mask Mode is on (⌘⇧M)")
                            } else {
                                store.passMaskedLocal.toggle()
                            }
                        } label: {
                            Image(systemName: (nav.maskSecrets || store.passMaskedLocal) ? "eye.slash" : "eye")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 18, height: 18)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .help("Toggle password visibility")

                        if !isAdoNet {
                            Picker("", selection: $store.showRawPassword) {
                                Text("Raw").tag(true)
                                Text("Enc").tag(false)
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .controlSize(.mini)
                            .frame(width: 70)
                            .disabled(isMasked)
                            .opacity(isMasked ? 0.45 : 1.0)
                        }

                        let copyEncoded = !isMasked && !store.showRawPassword && !isAdoNet
                        let passwordToCopy = copyEncoded ? encodedPassword : store.password
                        RowCopyButton(
                            id: "conn-pass",
                            nav: nav,
                            help: copyEncoded ? "Copy encoded password (Concealed)" : "Copy password (Concealed)",
                            isDisabled: passwordToCopy.isEmpty
                        ) {
                            PasteboardService.copy(passwordToCopy, concealed: true)
                            nav.showToast(copyEncoded ? "Copied encoded password (Concealed)" : "Copied password (Concealed)")
                        }
                    }
                }
            }
            .background(
                Color(nsColor: .textBackgroundColor),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
            )
        }
    }

    // MARK: - Zone 2B: Parameters Table

    private var parametersGroup: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("PARAMETERS")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(store.params.filter { $0.enabled && !$0.key.isEmpty }.count) active")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .frame(height: 18)

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("").frame(width: 20)
                    Text("Key")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("Value")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text("").frame(width: 38)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Color(nsColor: .controlBackgroundColor).opacity(0.6),
                    in: UnevenRoundedRectangle(
                        topLeadingRadius: 8,
                        bottomLeadingRadius: 0,
                        bottomTrailingRadius: 0,
                        topTrailingRadius: 8,
                        style: .continuous
                    )
                )

                Divider()

                ScrollView {
                    VStack(spacing: 0) {
                        if store.params.isEmpty {
                            Text("No parameters set.")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                        } else {
                            ForEach(store.params) { item in
                                let itemID = item.id
                                let isSensitive = ConnStrStore.isSensitiveParamKey(item.key)
                                let maskVal = nav.maskSecrets && isSensitive
                                HStack(spacing: 6) {
                                    Toggle("", isOn: Binding(
                                        get: { store.params.first(where: { $0.id == itemID })?.enabled ?? false },
                                        set: { val in
                                            guard let idx = store.params.firstIndex(where: { $0.id == itemID }) else { return }
                                            store.params[idx].enabled = val
                                            store.rebuildFromFields(nav: nav)
                                        }
                                    ))
                                    .toggleStyle(.checkbox)
                                    .labelsHidden()
                                    .frame(width: 20)

                                    TextField("key", text: Binding(
                                        get: { store.params.first(where: { $0.id == itemID })?.key ?? "" },
                                        set: { val in
                                            guard let idx = store.params.firstIndex(where: { $0.id == itemID }) else { return }
                                            store.params[idx].key = val
                                            store.rebuildFromFields(nav: nav)
                                        }
                                    ))
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12, design: .monospaced))
                                    .frame(maxWidth: .infinity, alignment: .leading)

                                    if maskVal {
                                        SecureField("••••••••", text: Binding(
                                            get: { store.params.first(where: { $0.id == itemID })?.value ?? "" },
                                            set: { val in
                                                guard let idx = store.params.firstIndex(where: { $0.id == itemID }) else { return }
                                                store.params[idx].value = val
                                                store.rebuildFromFields(nav: nav)
                                            }
                                        ))
                                        .textFieldStyle(.plain)
                                        .font(.system(size: 12, design: .monospaced))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    } else {
                                        TextField("value", text: Binding(
                                            get: { store.params.first(where: { $0.id == itemID })?.value ?? "" },
                                            set: { val in
                                                guard let idx = store.params.firstIndex(where: { $0.id == itemID }) else { return }
                                                store.params[idx].value = val
                                                store.rebuildFromFields(nav: nav)
                                            }
                                        ))
                                        .textFieldStyle(.plain)
                                        .font(.system(size: 12, design: .monospaced))
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    }

                                    RowCopyButton(
                                        id: "conn-param-\(itemID.uuidString)",
                                        nav: nav,
                                        help: isSensitive ? "Copy value (Concealed)" : "Copy value",
                                        isDisabled: item.value.isEmpty
                                    ) {
                                        let currentVal = store.params.first(where: { $0.id == itemID })?.value ?? item.value
                                        let currentKey = store.params.first(where: { $0.id == itemID })?.key ?? item.key
                                        PasteboardService.copy(currentVal, concealed: isSensitive)
                                        let label = currentKey.isEmpty ? "parameter" : currentKey
                                        nav.showToast(isSensitive ? "Copied \(label) (Concealed)" : "Copied \(label)")
                                    }

                                    Button {
                                        guard let idx = store.params.firstIndex(where: { $0.id == itemID }) else { return }
                                        store.params.remove(at: idx)
                                        store.rebuildFromFields(nav: nav)
                                    } label: {
                                        Image(systemName: "xmark")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .frame(width: 18, height: 18)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.borderless)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)

                                if itemID != store.params.last?.id {
                                    Divider()
                                }
                            }
                        }
                    }
                }
                .frame(maxHeight: .infinity)

                Divider()

                HStack(spacing: 8) {
                    Button("+ Add") {
                        store.params.append(ParamItemDTO(enabled: true, key: "", value: ""))
                    }
                    .buttonStyle(.borderless)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .fixedSize()
                    .layoutPriority(1)

                    if !nav.selectedDialect.quickParams.isEmpty {
                        Divider()
                            .frame(height: 12)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(nav.selectedDialect.quickParams, id: \.key) { qp in
                                    let existingIdx = store.params.firstIndex(where: { $0.key.lowercased() == qp.key.lowercased() })
                                    let isActive = existingIdx.map { store.params[$0].enabled } ?? false
                                    Button(isActive ? "✓ \(qp.key)" : "+ \(qp.key)") {
                                        if let idx = existingIdx {
                                            store.params[idx].enabled.toggle()
                                        } else {
                                            store.params.append(ParamItemDTO(enabled: true, key: qp.key, value: qp.value))
                                        }
                                        store.rebuildFromFields(nav: nav)
                                    }
                                    .buttonStyle(.borderless)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(isActive ? Color.accentColor : Color.secondary)
                                    .lineLimit(1)
                                    .fixedSize()
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    } else {
                        Spacer()
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Color(nsColor: .controlBackgroundColor).opacity(0.6),
                    in: UnevenRoundedRectangle(
                        topLeadingRadius: 0,
                        bottomLeadingRadius: 8,
                        bottomTrailingRadius: 8,
                        topTrailingRadius: 0,
                        style: .continuous
                    )
                )
            }
            .frame(maxHeight: .infinity)
            .background(
                Color(nsColor: .textBackgroundColor),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
            )
        }
    }

    // MARK: - Zone 3: Dedicated Full-Width Output Card

    private var activeExportLabel: String {
        if let match = exportFormats.first(where: { $0.key == store.outputFormat }) {
            return "Export: \(match.label)"
        }
        return "Export"
    }

    private var outputSection: some View {
        let output = currentOutputValue
        let isEmpty = output.isEmpty
        let isSafe = store.outputFormat == "redacted" || nav.maskSecrets
        let isAutoFixed = !store.isEditedFromInput
            && (store.result?.diagnostics.isEmpty == false)
            && (store.outputResult?.diagnostics.isEmpty == true)

        return VStack(spacing: 0) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Text("OUTPUT")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)

                    if store.isEditedFromInput {
                        Text("Edited")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Color.accentColor.opacity(0.14), in: Capsule())
                    } else if isAutoFixed {
                        Text("Auto-fixed")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.green)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Color.green.opacity(0.14), in: Capsule())
                    }
                }
                .fixedSize()

                Picker("Format", selection: $store.outputFormat) {
                    Text("URI").tag("uri")
                    Text(".env").tag("env")
                    Text(nav.selectedDialect.cliLabel).tag("cli")
                    Text("Redacted").tag("redacted")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                .frame(width: 248)

                Menu(activeExportLabel) {
                    ForEach(exportFormats, id: \.key) { item in
                        Button(item.label) { store.outputFormat = item.key }
                    }
                }
                .menuStyle(.borderlessButton)
                .font(.caption)
                .fixedSize()

                Spacer(minLength: 4)

                HStack(spacing: 4) {
                    Image(systemName: isSafe ? "checkmark.shield" : "lock.fill")
                        .font(.caption2)
                    Text(isSafe ? "Safe" : "Concealed")
                        .font(.caption)
                }
                .foregroundStyle(isSafe ? .green : .secondary)
                .lineLimit(1)
                .fixedSize()
                .help(isSafe ? "Redacted — safe to paste in Slack or chat" : "Tagged ConcealedType + CurrentHostOnly so clipboard managers and Handoff skip secrets")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Color(nsColor: .controlBackgroundColor).opacity(0.6),
                in: UnevenRoundedRectangle(
                    topLeadingRadius: 8,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 8,
                    style: .continuous
                )
            )

            Divider()

            ZStack(alignment: .topTrailing) {
                ScrollView(.vertical) {
                    Group {
                        if isEmpty {
                            Text("Enter a connection string above or fill fields to generate output")
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(.tertiary)
                        } else {
                            Text(SyntaxHighlighter.attributedSwiftUI(output, language: outputSyntaxLanguage, fontSize: 12))
                                .textSelection(.enabled)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 10)
                    .padding(.trailing, 38)
                    .padding(.vertical, 8)
                }
                .frame(height: 64)

                InlineCopyButton(
                    id: "conn-output",
                    nav: nav,
                    help: isSafe
                        ? "Copy redacted output (⌘⇧C)"
                        : "Copy \(store.outputFormat.uppercased()) (Concealed, ⌘⇧C)",
                    isDisabled: isEmpty
                ) {
                    PasteboardService.copy(output, concealed: !isSafe)
                    nav.showToast(isSafe ? "Copied redacted \(store.outputFormat.uppercased())" : "Copied \(store.outputFormat.uppercased()) (Concealed)")
                }
                .keyboardShortcut("c", modifiers: [.command, .shift])
                .padding(6)
            }
        }
        .background(
            Color(nsColor: .textBackgroundColor),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
        )
    }

    private func formRow<Content: View>(
        _ label: String,
        alignment: VerticalAlignment = .center,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: alignment, spacing: 10) {
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 78, alignment: .leading)
                .padding(.top, alignment == .top ? 2 : 0)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    private var outputSyntaxLanguage: SyntaxLanguage {
        switch store.outputFormat {
        case "uri", "redacted", "jdbc", "sqlalchemy":
            return .connstr(highlightBroken: false)
        case "env", "libpq":
            return .dotenv
        case "cli":
            return .cli
        case "prisma":
            return .prisma
        case "json":
            return .json
        default:
            return .connstr(highlightBroken: false)
        }
    }

    private var currentOutputValue: String {
        guard let r = activeOutputResult, r.ok else { return "" }
        let o = nav.maskSecrets ? r.outputs_redacted : r.outputs
        switch store.outputFormat {
        case "uri": return o.uri
        case "env": return o.env
        case "cli": return o.cli
        case "redacted": return r.outputs.redacted
        case "libpq": return o.libpq
        case "jdbc": return o.jdbc
        case "prisma": return o.prisma
        case "sqlalchemy": return o.sqlalchemy
        case "json": return o.json
        default: return o.uri
        }
    }
}
