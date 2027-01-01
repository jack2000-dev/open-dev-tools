import SwiftUI

struct ScrubberView: View {
    @ObservedObject var store: ScrubberStore
    @ObservedObject var nav: NavStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("RAW LOG / CURL / STACK TRACE")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if !store.input.isEmpty, let count = store.result?.findings.count {
                            Text("\(count) secret\(count == 1 ? "" : "s")")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(count > 0 ? .red : .green)
                        }
                    }
                    .frame(height: 22)

                    CodeEditorCard(
                        text: Binding(
                            get: { store.input },
                            set: { store.input = $0; store.run(nav: nav) }
                        ),
                        fontSize: 12,
                        maskedDisplay: (nav.maskSecrets && !store.input.isEmpty) ? (store.result?.scrubbed ?? "") : nil,
                        isMaskEnabled: nav.maskSecrets,
                        externalRevision: store.externalEditRevision,
                        language: .plain,
                        maskedLanguage: .scrubber,
                        onBlockedKeyPress: { nav.showToast("Masked — click the eye icon (⌘⇧M) to edit") }
                    )
                    .frame(minHeight: 200, maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("REDACTED OUTPUT (SAFE FOR SLACK / AI)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .frame(height: 22)

                    ZStack(alignment: .topTrailing) {
                        ScrollView {
                            Text(SyntaxHighlighter.attributedSwiftUI(store.result?.scrubbed ?? "", language: .scrubber, fontSize: 12))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 10)
                                .padding(.bottom, 10)
                                .padding(.leading, 10)
                                .padding(.trailing, 36)
                        }
                        .frame(minHeight: 200, maxHeight: .infinity)

                        InlineCopyButton(
                            id: "scrub-out",
                            nav: nav,
                            help: "Copy redacted output",
                            isDisabled: (store.result?.scrubbed ?? "").isEmpty
                        ) {
                            PasteboardService.copy(store.result?.scrubbed ?? "", concealed: false)
                            nav.showToast("Copied redacted text")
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
                .frame(maxWidth: .infinity)
            }
            .frame(maxHeight: .infinity)

            if let findings = store.result?.findings, !findings.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("DETECTED SECRETS")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)

                    VStack(spacing: 0) {
                        HStack(spacing: 12) {
                            Text("Placeholder").frame(width: 140, alignment: .leading)
                            Text("Type").frame(width: 110, alignment: .leading)
                            Text("Rule").frame(width: 130, alignment: .leading)
                            Text("Match").frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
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
                            LazyVStack(spacing: 0) {
                                ForEach(Array(findings.enumerated()), id: \.element.id) { idx, f in
                                    HStack(spacing: 12) {
                                        Text(f.token)
                                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(.green)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                            .frame(width: 140, alignment: .leading)
                                        Text(f.kind)
                                            .font(.system(size: 11.5, design: .monospaced))
                                            .lineLimit(1)
                                            .frame(width: 110, alignment: .leading)
                                        Text(f.rule)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .frame(width: 130, alignment: .leading)
                                        Text(nav.maskSecrets ? "••••••••" : f.preview)
                                            .font(.system(size: 11.5, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)

                                    if idx < findings.count - 1 {
                                        Divider()
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 150)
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
        .padding(16)
        .onAppear { store.run(nav: nav) }
    }
}
