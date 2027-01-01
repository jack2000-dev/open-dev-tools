import SwiftUI

struct JwtAuthView: View {
    @ObservedObject var store: JwtStore
    @ObservedObject var nav: NavStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text("AUTHORIZATION HEADER (BEARER JWT OR BASIC AUTH)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if let status = expiryStatus {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(status.color)
                                .frame(width: 6, height: 6)
                            Text(status.text)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(status.color)
                        }
                    }
                }
                .frame(height: 22)

                CodeEditorCard(
                    text: Binding(
                        get: { store.input },
                        set: { store.input = $0; store.run(nav: nav) }
                    ),
                    fontSize: 12,
                    maskedDisplay: (nav.maskSecrets && !store.input.isEmpty) ? store.maskedInputPreview : nil,
                    isMaskEnabled: nav.maskSecrets,
                    externalRevision: store.externalEditRevision,
                    language: .authHeader,
                    maskedLanguage: .masked,
                    onBlockedKeyPress: { nav.showToast("Masked — click the eye icon (⌘⇧M) to edit") }
                )
                .frame(height: 84)
            }

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text((store.result?.left_title ?? "Header").uppercased())
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ZStack(alignment: .topTrailing) {
                        ScrollView {
                            Text(SyntaxHighlighter.attributedSwiftUI(store.result?.left_json ?? "", language: .json, fontSize: 12))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 10)
                                .padding(.bottom, 10)
                                .padding(.leading, 10)
                                .padding(.trailing, 36)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        let leftText = store.result?.left_json ?? ""
                        let leftTitle = store.result?.left_title ?? "Header"
                        InlineCopyButton(
                            id: "jwt-left",
                            nav: nav,
                            help: "Copy \(leftTitle)",
                            isDisabled: !(store.result?.ok ?? false) || leftText.isEmpty
                        ) {
                            PasteboardService.copy(leftText, concealed: false)
                            nav.showToast("Copied \(leftTitle)")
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
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                VStack(alignment: .leading, spacing: 6) {
                    Text((store.result?.right_title ?? "Payload Claims").uppercased())
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ZStack(alignment: .topTrailing) {
                        ScrollView {
                            let bodyText: String = {
                                guard let r = store.result else { return "" }
                                if nav.maskSecrets && r.ok && !r.redacted_json.isEmpty {
                                    return r.redacted_json
                                }
                                return r.right_json
                            }()
                            Text(SyntaxHighlighter.attributedSwiftUI(bodyText, language: .json, fontSize: 12))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 10)
                                .padding(.bottom, 10)
                                .padding(.leading, 10)
                                .padding(.trailing, 36)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        let rightTitle = store.result?.right_title ?? "Payload Claims"
                        let rightCopyText = nav.maskSecrets ? (store.result?.redacted_json ?? "") : (store.result?.right_json ?? "")
                        InlineCopyButton(
                            id: "jwt-right",
                            nav: nav,
                            help: nav.maskSecrets ? "Copy redacted \(rightTitle)" : "Copy \(rightTitle) (Concealed)",
                            isDisabled: !(store.result?.ok ?? false) || rightCopyText.isEmpty
                        ) {
                            if nav.maskSecrets {
                                PasteboardService.copy(rightCopyText, concealed: false)
                                nav.showToast("Copied redacted \(rightTitle)")
                            } else {
                                PasteboardService.copy(rightCopyText, concealed: true)
                                nav.showToast("Copied \(rightTitle) (Concealed)")
                            }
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
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxHeight: .infinity)
        }
        .padding(16)
        .onAppear { store.run(nav: nav) }
    }

    private var expiryStatus: (text: String, color: Color)? {
        guard !store.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        guard let r = store.result else { return nil }
        if r.is_error { return (r.status, .red) }
        if r.has_exp {
            let now = Int64(Date().timeIntervalSince1970)
            let (diff, overflow) = r.exp_epoch.subtractingReportingOverflow(now)
            let isPast = overflow ? (r.exp_epoch < now) : (diff < 0)
            let absSec: UInt64 = overflow ? UInt64.max : diff.magnitude
            let label: String
            if absSec < 60 {
                label = "<1m"
            } else if absSec < 3600 {
                label = "\(absSec / 60)m"
            } else if absSec < 86_400 {
                label = "\(absSec / 3600)h \((absSec % 3600) / 60)m"
            } else if absSec < 86_400 * 36_500 {
                label = "\(absSec / 86_400)d"
            } else {
                label = ">100y"
            }
            return isPast ? ("Expired \(label) ago", .red) : ("Valid (\(label) left)", .green)
        }
        return (r.status, .secondary)
    }
}
