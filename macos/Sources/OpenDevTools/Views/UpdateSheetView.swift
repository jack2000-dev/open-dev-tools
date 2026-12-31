import SwiftUI

struct UpdateSheetView: View {
    @ObservedObject var updater: UpdaterStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerSection

            Divider()

            changelogSection

            if !updater.installLog.isEmpty && updater.showLog {
                VStack(alignment: .leading, spacing: 4) {
                    Text("INSTALL LOG")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    ScrollView {
                        Text(updater.installLog)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                    }
                    .frame(height: 88)
                    .background(
                        Color(nsColor: .textBackgroundColor),
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
                    )
                }
            }

            HStack(spacing: 6) {
                Image(systemName: "lock.shield")
                    .font(.caption2)
                    .foregroundStyle(.green)
                Text("Manual check only · fetched out-of-process from GitHub Releases (0 app sockets).")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Divider()

            footerButtons
        }
        .padding(18)
        .frame(width: 520, height: 460)
    }

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: statusIcon)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(statusColor)
                .frame(width: 38, height: 38)
                .background(statusColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(statusTitle)
                    .font(.headline)

                HStack(spacing: 8) {
                    Text(versionSubtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Label(updater.installMethod.label, systemImage: updater.installMethod.symbol)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(nsColor: .controlBackgroundColor), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
                }
            }

            Spacer()

            if case .checking = updater.phase {
                ProgressView()
                    .controlSize(.small)
            } else if case .installing = updater.phase {
                ProgressView()
                    .controlSize(.small)
            }
        }
    }

    private var changelogSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("CHANGELOG")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if !updater.installLog.isEmpty {
                    Button(updater.showLog ? "Hide Log" : "Show Log") {
                        updater.showLog.toggle()
                    }
                    .buttonStyle(.borderless)
                    .font(.caption2)
                }
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    switch updater.phase {
                    case .checking:
                        Text("Checking GitHub Releases…")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)

                    case .failed(let msg):
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundStyle(.orange)
                            Text(msg)
                                .font(.callout)
                                .foregroundStyle(.primary)
                                .textSelection(.enabled)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)

                    case .installing(let detail):
                        Text(detail)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)

                    default:
                        if updater.changelogReleases.isEmpty {
                            Text("No release notes available yet.")
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                        } else {
                            ForEach(updater.changelogReleases) { rel in
                                releaseCard(rel)
                            }
                        }
                    }
                }
                .padding(10)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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

    private func releaseCard(_ rel: GitHubReleaseDTO) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(rel.displayTitle)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if !rel.shortDate.isEmpty {
                    Text(rel.shortDate)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
            }

            let rawBody = (rel.body ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if rawBody.isEmpty {
                Text("No release notes provided.")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            } else {
                renderedReleaseBody(rawBody)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Divider()
                .padding(.top, 4)
        }
    }

    @ViewBuilder
    private func renderedReleaseBody(_ md: String) -> some View {
        let lines = md
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && $0 != "---" && $0 != "***" }

        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(lines.enumerated()), id: \.offset) { idx, line in
                if line.hasPrefix("#") {
                    let heading = line.drop(while: { $0 == "#" || $0 == " " })
                    Text(String(heading))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.top, idx == 0 ? 0 : 4)
                } else if line.hasPrefix(">") {
                    let quote = line.dropFirst().trimmingCharacters(in: .whitespaces)
                    HStack(alignment: .top, spacing: 8) {
                        RoundedRectangle(cornerRadius: 1)
                            .fill(Color.orange.opacity(0.8))
                            .frame(width: 2)
                        Text(inlineMarkdown(quote))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                } else if line.hasPrefix("- ") || line.hasPrefix("* ") {
                    let itemText = String(line.dropFirst(2))
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("•")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(inlineMarkdown(itemText))
                            .font(.system(size: 12))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    Text(inlineMarkdown(line))
                        .font(.system(size: 12))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private func inlineMarkdown(_ md: String) -> AttributedString {
        let opts = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        if let parsed = try? AttributedString(markdown: md, options: opts) {
            return parsed
        }
        return AttributedString(md)
    }

    private var footerButtons: some View {
        HStack(spacing: 10) {
            Button("View on GitHub") {
                updater.openReleaseInBrowser()
            }
            .buttonStyle(.borderless)
            .font(.callout)

            Spacer()

            Button("Close") {
                updater.showSheet = false
            }
            .keyboardShortcut(.cancelAction)

            switch updater.phase {
            case .updateAvailable:
                Button(installButtonTitle) {
                    updater.installUpdate()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)

            case .readyToRelaunch:
                Button("Relaunch Open Dev Tools") {
                    updater.relaunchApp()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)

            case .upToDate, .failed, .idle:
                Button("Check Again") {
                    updater.checkForUpdates()
                }
                .buttonStyle(.bordered)

            case .checking, .installing:
                EmptyView()
            }
        }
    }

    private var installButtonTitle: String {
        switch updater.installMethod {
        case .homebrew: return "Update via Homebrew"
        case .directApp: return "Download & Install"
        case .devBuild: return "Open Release Page"
        }
    }

    private var statusTitle: String {
        switch updater.phase {
        case .idle, .checking: return "Checking for Updates…"
        case .upToDate: return "You’re Up to Date"
        case .updateAvailable: return "Update Available"
        case .installing: return "Installing Update…"
        case .readyToRelaunch: return "Update Installed"
        case .failed: return "Update Check Failed"
        }
    }

    private var versionSubtitle: String {
        let cur = "v\(updater.currentVersionString)"
        if case .updateAvailable = updater.phase, let latest = updater.latestRelease?.tag_name {
            return "\(cur) → \(latest)"
        }
        if case .readyToRelaunch = updater.phase, let latest = updater.latestRelease?.tag_name {
            return "Ready to relaunch \(latest)"
        }
        return "Current version: \(cur)"
    }

    private var statusIcon: String {
        switch updater.phase {
        case .idle, .checking: return "arrow.triangle.2.circlepath"
        case .upToDate, .readyToRelaunch: return "checkmark.circle.fill"
        case .updateAvailable: return "arrow.down.circle.fill"
        case .installing: return "arrow.down.circle"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    private var statusColor: Color {
        switch updater.phase {
        case .idle, .checking: return .secondary
        case .upToDate, .readyToRelaunch: return .green
        case .updateAvailable, .installing: return .accentColor
        case .failed: return .orange
        }
    }
}
