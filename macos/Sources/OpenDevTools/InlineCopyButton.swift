import SwiftUI

struct InlineCopyButton: View {
    let id: String
    @ObservedObject var nav: NavStore
    let help: String
    var isDisabled: Bool = false
    let action: () -> Void

    private var isCopied: Bool {
        nav.copiedButtonID == id
    }

    var body: some View {
        Button {
            guard !isDisabled else { return }
            action()
            nav.markCopied(id)
        } label: {
            Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(isCopied ? Color.green : Color.secondary)
                .frame(width: 24, height: 24)
                .background(
                    Color(nsColor: .controlBackgroundColor).opacity(0.85),
                    in: RoundedRectangle(cornerRadius: 5, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.35 : 1.0)
        .help(help)
    }
}

struct RowCopyButton: View {
    let id: String
    @ObservedObject var nav: NavStore
    let help: String
    var isDisabled: Bool = false
    let action: () -> Void

    private var isCopied: Bool {
        nav.copiedButtonID == id
    }

    var body: some View {
        Button {
            guard !isDisabled else { return }
            action()
            nav.markCopied(id)
        } label: {
            Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(isCopied ? Color.green : Color.secondary)
                .frame(width: 18, height: 18)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.25 : 0.78)
        .help(help)
    }
}
