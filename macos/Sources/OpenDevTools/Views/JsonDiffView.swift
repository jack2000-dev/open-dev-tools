import SwiftUI

struct JsonDiffView: View {
    @ObservedObject var store: JsonDiffStore
    @ObservedObject var nav: NavStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Button("Pretty") { store.formatBoth("pretty", nav: nav) }.buttonStyle(.bordered).controlSize(.small)
                Button("Minify") { store.formatBoth("minify", nav: nav) }.buttonStyle(.bordered).controlSize(.small)
                Button("Sort Keys") { store.formatBoth("sort", nav: nav) }.buttonStyle(.bordered).controlSize(.small)
                Spacer()
                if let d = store.diffResult {
                    if !d.ok {
                        Text(d.error)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .lineLimit(1)
                            .truncationMode(.tail)
                            .help(d.error)
                    } else {
                        Text(d.diffs.isEmpty ? "Identical" : "\(d.diffs.count) difference\(d.diffs.count == 1 ? "" : "s")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("PAYLOAD A")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ZStack(alignment: .topTrailing) {
                        CodeEditorCard(
                            text: Binding(
                                get: { store.payloadA },
                                set: { store.payloadA = $0; store.runDiff(nav: nav) }
                            ),
                            fontSize: 12,
                            maskedDisplay: (nav.maskSecrets && !store.payloadA.isEmpty) ? "•••••••••••• (Payload A masked)" : nil,
                            isMaskEnabled: nav.maskSecrets,
                            externalRevision: store.externalEditRevision,
                            language: .json,
                            maskedLanguage: .masked,
                            onBlockedKeyPress: { nav.showToast("Masked — click the eye icon (⌘⇧M) to edit") },
                            trailingPadding: 30
                        )
                        .frame(minHeight: 180, maxHeight: .infinity)

                        InlineCopyButton(
                            id: "json-a",
                            nav: nav,
                            help: nav.maskSecrets ? "Copy disabled while Mask Mode is on" : "Copy Payload A (Concealed)",
                            isDisabled: nav.maskSecrets || store.payloadA.isEmpty
                        ) {
                            PasteboardService.copy(store.payloadA, concealed: true)
                            nav.showToast("Copied Payload A (Concealed)")
                        }
                        .padding(6)
                    }
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 6) {
                    Text("PAYLOAD B")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ZStack(alignment: .topTrailing) {
                        CodeEditorCard(
                            text: Binding(
                                get: { store.payloadB },
                                set: { store.payloadB = $0; store.runDiff(nav: nav) }
                            ),
                            fontSize: 12,
                            maskedDisplay: (nav.maskSecrets && !store.payloadB.isEmpty) ? "•••••••••••• (Payload B masked)" : nil,
                            isMaskEnabled: nav.maskSecrets,
                            externalRevision: store.externalEditRevision,
                            language: .json,
                            maskedLanguage: .masked,
                            onBlockedKeyPress: { nav.showToast("Masked — click the eye icon (⌘⇧M) to edit") },
                            trailingPadding: 30
                        )
                        .frame(minHeight: 180, maxHeight: .infinity)

                        InlineCopyButton(
                            id: "json-b",
                            nav: nav,
                            help: nav.maskSecrets ? "Copy disabled while Mask Mode is on" : "Copy Payload B (Concealed)",
                            isDisabled: nav.maskSecrets || store.payloadB.isEmpty
                        ) {
                            PasteboardService.copy(store.payloadB, concealed: true)
                            nav.showToast("Copied Payload B (Concealed)")
                        }
                        .padding(6)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .frame(maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 6) {
                Text("STRUCTURAL DIFF (IGNORES WHITESPACE & KEY ORDER)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                ZStack(alignment: .topTrailing) {
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            if store.diffResult == nil {
                                Text("Ready")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(.tertiary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                            } else if let d = store.diffResult, !d.ok {
                                Text(d.error)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(.red)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                            } else if let d = store.diffResult, d.diffs.isEmpty {
                                Text("✓ Structurally identical")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                            } else if let d = store.diffResult {
                                ForEach(Array(d.diffs.enumerated()), id: \.element.id) { idx, entry in
                                    HStack(spacing: 10) {
                                        let prefix = entry.kind == "add" ? "+" : entry.kind == "rem" ? "-" : "~"
                                        Text(prefix)
                                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                            .frame(width: 16, alignment: .center)
                                        Text(entry.path)
                                            .font(.system(size: 12, design: .monospaced))
                                            .textSelection(.enabled)
                                        Spacer()
                                        Text(nav.maskSecrets ? "••••••••" : entry.detail)
                                            .font(.system(size: 12, design: .monospaced))
                                            .textSelection(.enabled)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                            .help(nav.maskSecrets ? "Masked" : entry.detail)
                                    }
                                    .foregroundStyle(diffColor(entry.kind))
                                    .padding(.leading, 12)
                                    .padding(.trailing, 38)
                                    .padding(.vertical, 7)
                                    .background(diffBg(entry.kind))

                                    if idx < d.diffs.count - 1 {
                                        Divider()
                                    }
                                }
                            }
                        }
                    }
                    .frame(height: 150)

                    let hasDiffs = (store.diffResult?.ok == true) && !(store.diffResult?.diffs.isEmpty ?? true)
                    InlineCopyButton(
                        id: "json-diff",
                        nav: nav,
                        help: nav.maskSecrets ? "Copy masked diff paths" : "Copy structural diff",
                        isDisabled: !hasDiffs
                    ) {
                        let lines = (store.diffResult?.diffs ?? []).map { entry in
                            let prefix = entry.kind == "add" ? "+" : entry.kind == "rem" ? "-" : "~"
                            let detail = nav.maskSecrets ? "••••••••" : entry.detail
                            return "\(prefix) \(entry.path): \(detail)"
                        }.joined(separator: "\n")
                        PasteboardService.copy(lines, concealed: !nav.maskSecrets)
                        nav.showToast(nav.maskSecrets ? "Copied masked diff" : "Copied structural diff")
                    }
                    .padding(6)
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
        .padding(16)
        .onAppear { store.runDiff(nav: nav) }
    }

    private func diffColor(_ kind: String) -> Color {
        switch kind {
        case "add": return .green
        case "rem": return .red
        default: return .orange
        }
    }

    private func diffBg(_ kind: String) -> Color {
        switch kind {
        case "add": return Color.green.opacity(0.08)
        case "rem": return Color.red.opacity(0.08)
        default: return Color.orange.opacity(0.08)
        }
    }
}
