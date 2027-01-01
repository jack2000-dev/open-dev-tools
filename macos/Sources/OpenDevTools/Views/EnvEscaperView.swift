import SwiftUI

struct EnvEscaperView: View {
    @ObservedObject var store: EnvEscaperStore
    @ObservedObject var nav: NavStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Picker("Mode", selection: $store.tab) {
                    Text("Special-Char Escaper").tag("escape")
                    Text(".env Audit & Diff").tag("diff")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 296)

                Spacer()
            }

            if store.tab == "escape" {
                escaperSection
                Spacer(minLength: 0)
            } else {
                envDiffSection
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear { store.runActiveTab(nav: nav) }
        .onChange(of: store.tab) { _, _ in store.runActiveTab(nav: nav) }
    }

    private var escaperSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text("RAW VALUE (PEM KEY, PASSWORD WITH $, QUOTES, OR NEWLINES)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                CodeEditorCard(
                    text: Binding(
                        get: { store.rawValue },
                        set: { store.rawValue = $0; store.runEscape(nav: nav) }
                    ),
                    fontSize: 12,
                    maskedDisplay: (nav.maskSecrets && !store.rawValue.isEmpty)
                        ? "•••••••••••• (\(store.rawValue.count) chars hidden)"
                        : nil,
                    isMaskEnabled: nav.maskSecrets,
                    externalRevision: store.externalEditRevision,
                    onBlockedKeyPress: { nav.showToast("Masked — click the eye icon (⌘⇧M) to edit") }
                )
                .frame(height: 108)
            }

            if let e = store.escResult {
                VStack(alignment: .leading, spacing: 6) {
                    Text("SAFE ESCAPED OUTPUTS")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    VStack(spacing: 0) {
                        escapeRow("POSIX Shell", value: e.posix_shell)
                        Divider()
                        escapeRow("Docker Compose YAML", value: e.docker_env)
                        Divider()
                        escapeRow("Single-Line JSON/.env", value: e.single_line)
                        Divider()
                        escapeRow("URL Component", value: e.url_component)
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
        }
    }

    private func escapeRow(_ label: String, value: String) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .frame(width: 156, alignment: .leading)
            Group {
                if nav.maskSecrets {
                    Text("••••••••••••••••••••")
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(.secondary)
                } else {
                    Text(SyntaxHighlighter.attributedSwiftUI(value, language: .escapeOutput, fontSize: 12))
                        .textSelection(.enabled)
                }
            }
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .help(nav.maskSecrets ? "Masked" : value)
            InlineCopyButton(
                id: "esc-\(label)",
                nav: nav,
                help: nav.maskSecrets ? "Copy disabled while Mask Mode is on" : "Copy \(label) (Concealed)",
                isDisabled: nav.maskSecrets || value.isEmpty
            ) {
                PasteboardService.copy(value, concealed: true)
                nav.showToast("Copied \(label) (Concealed)")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
    }

    private var envDiffSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(".ENV.EXAMPLE")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    CodeEditorCard(
                        text: Binding(
                            get: { store.envExample },
                            set: { store.envExample = $0; store.runEnvDiff(nav: nav) }
                        ),
                        fontSize: 12,
                        maskedDisplay: (nav.maskSecrets && !store.envExample.isEmpty)
                            ? EnvEscaperStore.maskEnvLines(store.envExample)
                            : nil,
                        isMaskEnabled: nav.maskSecrets,
                        externalRevision: store.externalEditRevision,
                        language: .dotenv,
                        maskedLanguage: .dotenv,
                        onBlockedKeyPress: { nav.showToast("Masked — click the eye icon (⌘⇧M) to edit") }
                    )
                    .frame(height: 160)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 6) {
                    Text(".ENV.LOCAL")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    CodeEditorCard(
                        text: Binding(
                            get: { store.envLocal },
                            set: { store.envLocal = $0; store.runEnvDiff(nav: nav) }
                        ),
                        fontSize: 12,
                        maskedDisplay: (nav.maskSecrets && !store.envLocal.isEmpty)
                            ? EnvEscaperStore.maskEnvLines(store.envLocal)
                            : nil,
                        isMaskEnabled: nav.maskSecrets,
                        externalRevision: store.externalEditRevision,
                        language: .dotenv,
                        maskedLanguage: .dotenv,
                        onBlockedKeyPress: { nav.showToast("Masked — click the eye icon (⌘⇧M) to edit") }
                    )
                    .frame(height: 160)
                }
                .frame(maxWidth: .infinity)
            }

            if let d = store.envDiff {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("KEY DIFF & PUBLIC-PREFIX LEAK CHECK")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(d.issues == 0 ? "Clean" : "\(d.issues) issue\(d.issues == 1 ? "" : "s")")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(d.issues == 0 ? .green : .red)
                    }

                    ScrollView {
                        LazyVStack(spacing: 0) {
                            if d.rows.isEmpty {
                                Text("No keys found.")
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                            } else {
                                ForEach(Array(d.rows.enumerated()), id: \.element.id) { idx, row in
                                    HStack(spacing: 8) {
                                        let prefix = row.kind == "missing" ? "-" : row.kind == "extra" ? "+" : (row.kind == "leak" || row.kind == "empty" || row.kind == "dup") ? "!" : "✓"
                                        Text(prefix)
                                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                            .frame(width: 16, alignment: .center)
                                        let valStr = row.value.isEmpty ? "" : "=\(nav.maskSecrets ? "••••••••" : row.value)"
                                        Text("\(row.key)\(valStr)")
                                            .font(.system(size: 12, design: .monospaced))
                                            .textSelection(.enabled)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        Spacer()
                                        Text(row.note)
                                            .font(.caption)
                                            .fixedSize(horizontal: true, vertical: false)
                                    }
                                    .foregroundStyle(rowColor(row.kind))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(rowBg(row.kind))

                                    if idx < d.rows.count - 1 {
                                        Divider()
                                    }
                                }
                            }
                        }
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
                .frame(maxHeight: .infinity)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func rowColor(_ kind: String) -> Color {
        switch kind {
        case "missing", "leak": return .red
        case "empty", "dup": return .orange
        case "extra": return .green
        default: return .secondary
        }
    }

    private func rowBg(_ kind: String) -> Color {
        switch kind {
        case "missing", "leak": return Color.red.opacity(0.07)
        case "empty", "dup": return Color.orange.opacity(0.08)
        case "extra": return Color.green.opacity(0.07)
        default: return .clear
        }
    }
}
