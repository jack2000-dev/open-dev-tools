import SwiftUI

struct K8sSecretView: View {
    @ObservedObject var store: K8sStore
    @ObservedObject var nav: NavStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Picker("Mode", selection: $store.mode) {
                    Text("Decode data → stringData").tag("decode")
                    Text("Encode stringData → data").tag("encode")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 360)

                Spacer()

                if !store.input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                   let count = store.result?.converted {
                    if count == 0 {
                        Text(store.mode == "decode" ? "No Secret data: keys found" : "No Secret stringData: keys found")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    } else {
                        Text("\(count) key\(count == 1 ? "" : "s")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Button("Use Output as Input") {
                    guard let out = store.result?.output, !out.isEmpty else { return }
                    store.input = out
                    store.mode = (store.mode == "decode") ? "encode" : "decode"
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled((store.result?.output ?? "").isEmpty || nav.maskSecrets)
                .help("Load output into input and switch Decode/Encode mode")
            }

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("INPUT KUBERNETES SECRET YAML")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    CodeEditorCard(
                        text: $store.input,
                        fontSize: 12,
                        maskedDisplay: (nav.maskSecrets && !store.input.isEmpty) ? K8sStore.maskSecretYaml(store.input) : nil,
                        isMaskEnabled: nav.maskSecrets,
                        language: .yaml,
                        maskedLanguage: .yaml,
                        onBlockedKeyPress: { nav.showToast("Masked — click the eye icon (⌘⇧M) to edit") }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                VStack(alignment: .leading, spacing: 6) {
                    Text(store.mode == "decode" ? "DECODED STRINGDATA (PLAIN UTF-8)" : "ENCODED DATA (BASE64)")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ZStack(alignment: .topTrailing) {
                        ScrollView {
                            Text(SyntaxHighlighter.attributedSwiftUI(displayOutput, language: .yaml, fontSize: 12))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 10)
                                .padding(.bottom, 10)
                                .padding(.leading, 10)
                                .padding(.trailing, 36)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                        InlineCopyButton(
                            id: "k8s-out",
                            nav: nav,
                            help: nav.maskSecrets ? "Copy masked YAML" : "Copy YAML (Concealed)",
                            isDisabled: displayOutput.isEmpty
                        ) {
                            if nav.maskSecrets {
                                PasteboardService.copy(displayOutput, concealed: false)
                                nav.showToast("Copied masked YAML")
                            } else {
                                PasteboardService.copy(store.result?.output ?? "", concealed: true)
                                nav.showToast("Copied YAML (Concealed)")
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
        .onChange(of: store.input) { _, _ in store.run(nav: nav) }
        .onChange(of: store.mode) { _, _ in store.run(nav: nav) }
    }

    private var displayOutput: String {
        let out = store.result?.output ?? ""
        return nav.maskSecrets ? K8sStore.maskSecretYaml(out) : out
    }
}
