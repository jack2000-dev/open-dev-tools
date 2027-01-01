import AppKit
import Foundation
import SwiftUI

struct SemVer: Comparable, Equatable {
    let major: Int
    let minor: Int
    let patch: Int

    init?(_ raw: String) {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "v", with: "", options: [.anchored, .caseInsensitive])
            .split(separator: "-", maxSplits: 1)
            .first.map(String.init) ?? ""
        let parts = cleaned.split(separator: ".").compactMap { Int($0) }
        guard parts.count >= 2 else { return nil }
        self.major = parts[0]
        self.minor = parts[1]
        self.patch = parts.count >= 3 ? parts[2] : 0
    }

    static func < (lhs: SemVer, rhs: SemVer) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }

    var display: String { "\(major).\(minor).\(patch)" }
}

enum InstallMethod: Equatable {
    case homebrew(brewPath: String)
    case directApp
    case devBuild

    var label: String {
        switch self {
        case .homebrew: return "Homebrew Cask"
        case .directApp: return "Direct Install"
        case .devBuild: return "Local Build"
        }
    }

    var symbol: String {
        switch self {
        case .homebrew: return "mug"
        case .directApp: return "arrow.down.app"
        case .devBuild: return "hammer"
        }
    }

    static func detect() -> InstallMethod {
        guard Bundle.main.bundlePath == "/Applications/OpenDevTools.app" else {
            return .devBuild
        }
        let fm = FileManager.default
        let caskDirs = [
            "/opt/homebrew/Caskroom/open-dev-tools",
            "/usr/local/Caskroom/open-dev-tools",
        ]
        let brewBins = ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
        if caskDirs.contains(where: { fm.fileExists(atPath: $0) }),
           let brew = brewBins.first(where: { fm.isExecutableFile(atPath: $0) }) {
            return .homebrew(brewPath: brew)
        }
        return .directApp
    }
}

struct GitHubReleaseAsset: Decodable, Equatable {
    let name: String
    let browser_download_url: String
    let size: Int
}

struct GitHubReleaseDTO: Decodable, Identifiable, Equatable {
    let id: Int
    let tag_name: String
    let name: String?
    let body: String?
    let html_url: String
    let published_at: String?
    let draft: Bool
    let prerelease: Bool
    let assets: [GitHubReleaseAsset]

    var version: SemVer? { SemVer(tag_name) }
    var displayTitle: String {
        let t = (name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? tag_name : t
    }
    var shortDate: String {
        guard let pub = published_at, pub.count >= 10 else { return "" }
        return String(pub.prefix(10))
    }
}

enum UpdatePhase: Equatable {
    case idle
    case checking
    case upToDate
    case updateAvailable
    case installing(String)
    case readyToRelaunch
    case failed(String)
}

@MainActor
final class UpdaterStore: ObservableObject {
    nonisolated static let repoSlug = "jack2000-dev/open-dev-tools"
    nonisolated static let releasesAPI = "https://api.github.com/repos/\(repoSlug)/releases?per_page=10"
    nonisolated static let releasesPageURL = URL(string: "https://github.com/\(repoSlug)/releases")!

    @Published var showSheet: Bool = false
    @Published var phase: UpdatePhase = .idle
    @Published var installMethod: InstallMethod = .detect()
    @Published var latestRelease: GitHubReleaseDTO? = nil
    @Published var changelogReleases: [GitHubReleaseDTO] = []
    @Published var installLog: String = ""
    @Published var showLog: Bool = false

    private var activeTask: Task<Void, Never>? = nil

    var currentVersionString: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.2.1"
    }

    var currentVersion: SemVer {
        SemVer(currentVersionString) ?? SemVer("1.2.1")!
    }

    func openAndCheck() {
        installMethod = .detect()
        showSheet = true
        if case .installing = phase { return }
        if case .readyToRelaunch = phase { return }
        checkForUpdates()
    }

    func checkForUpdates() {
        activeTask?.cancel()
        installMethod = .detect()
        phase = .checking
        installLog = ""

        let verStr = currentVersionString
        let curVer = currentVersion
        activeTask = Task {
            let result = await Task.detached(priority: .userInitiated) {
                Self.runProcess(
                    executable: "/usr/bin/curl",
                    arguments: [
                        "-fsSL",
                        "--max-time", "15",
                        "-H", "Accept: application/vnd.github+json",
                        "-H", "User-Agent: OpenDevTools/\(verStr)",
                        Self.releasesAPI,
                    ]
                )
            }.value

            guard !Task.isCancelled else { return }

            guard result.exitCode == 0 else {
                let msg = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                phase = .failed(msg.isEmpty ? "Could not reach GitHub Releases (offline or network blocked)." : msg)
                return
            }

            do {
                let decoded = try JSONDecoder().decode([GitHubReleaseDTO].self, from: result.stdoutData)
                let stable = decoded.filter { !$0.draft && !$0.prerelease && $0.version != nil }
                guard let latest = stable.first, let latestVer = latest.version else {
                    phase = .upToDate
                    changelogReleases = []
                    return
                }
                latestRelease = latest
                let newer = stable.filter { ($0.version ?? curVer) > curVer }
                if !newer.isEmpty && latestVer > curVer {
                    changelogReleases = newer
                    phase = .updateAvailable
                } else {
                    changelogReleases = Array(stable.prefix(3))
                    phase = .upToDate
                }
            } catch {
                phase = .failed("Could not parse GitHub Releases response.")
            }
        }
    }

    func installUpdate() {
        guard let release = latestRelease else { return }
        activeTask?.cancel()
        installLog = ""
        showLog = false

        switch installMethod {
        case .homebrew(let brewPath):
            runHomebrewUpgrade(brewPath: brewPath, release: release)
        case .directApp:
            runDirectAppInstall(release: release)
        case .devBuild:
            if let url = URL(string: release.html_url) {
                NSWorkspace.shared.open(url)
            }
        }
    }

    private func runHomebrewUpgrade(brewPath: String, release: GitHubReleaseDTO) {
        phase = .installing("Updating via Homebrew (brew update && brew upgrade --cask --yes --no-quit open-dev-tools)…")
        showLog = true

        activeTask = Task {
            let cmd = "\"\(brewPath)\" update && \"\(brewPath)\" upgrade --cask --yes --no-quit open-dev-tools"
            let res = await Task.detached(priority: .userInitiated) {
                Self.runProcess(executable: "/bin/zsh", arguments: ["-lc", cmd])
            }.value
            guard !Task.isCancelled else { return }

            let combined = [res.stdout, res.stderr]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
                .joined(separator: "\n")
            installLog = combined

            if res.exitCode == 0 {
                phase = .readyToRelaunch
            } else {
                phase = .failed("Homebrew upgrade failed (exit \(res.exitCode)). See log below or run manually in Terminal.")
            }
        }
    }

    private func runDirectAppInstall(release: GitHubReleaseDTO) {
        let ver = release.version?.display ?? release.tag_name.replacingOccurrences(of: "v", with: "")
        let zipName = "OpenDevTools-\(ver)-arm64.zip"
        guard let zipAsset = release.assets.first(where: { $0.name == zipName }),
              let sumsAsset = release.assets.first(where: { $0.name == "SHA256SUMS.txt" }) else {
            phase = .failed("Release \(release.tag_name) is missing \(zipName) or SHA256SUMS.txt.")
            return
        }

        phase = .installing("Downloading \(zipName) & verifying SHA-256…")
        let verStr = currentVersionString

        activeTask = Task {
            let outcome: Result<String, UpdateError> = await Task.detached(priority: .userInitiated) {
                Self.performVerifiedDirectSwap(
                    zipURL: zipAsset.browser_download_url,
                    zipName: zipName,
                    sumsURL: sumsAsset.browser_download_url,
                    userAgent: "OpenDevTools/\(verStr)"
                )
            }.value

            guard !Task.isCancelled else { return }
            switch outcome {
            case .success(let log):
                installLog = log
                phase = .readyToRelaunch
            case .failure(let err):
                installLog = err.detail
                showLog = !err.detail.isEmpty
                phase = .failed(err.message)
            }
        }
    }

    func relaunchApp() {
        let targetPath = FileManager.default.fileExists(atPath: "/Applications/OpenDevTools.app")
            ? "/Applications/OpenDevTools.app"
            : Bundle.main.bundlePath
        let oldPID = ProcessInfo.processInfo.processIdentifier

        // Dismiss SwiftUI sheet and any attached AppKit sheets so NSApp.terminate is never blocked
        showSheet = false
        for window in NSApp.windows {
            for sheet in window.sheets {
                window.endSheet(sheet)
            }
        }

        // Spawn a detached helper that waits for oldPID to exit before launching the updated bundle
        let script = """
        (
          pid="$1"
          target="$2"
          i=0
          while kill -0 "$pid" 2>/dev/null && [ "$i" -lt 60 ]; do
            sleep 0.1
            i=$((i + 1))
          done
          /usr/bin/open -n "$target"
        ) </dev/null >/dev/null 2>&1 &
        """
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/sh")
        proc.arguments = ["-c", script, "_", String(oldPID), targetPath]
        proc.standardInput = FileHandle.nullDevice
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try? proc.run()

        // Request clean termination after sheet teardown; force-exit fallback guarantees relaunch never stalls
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            NSApp.terminate(nil)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.40) {
            Foundation.exit(0)
        }
    }

    func openReleaseInBrowser() {
        let url = latestRelease.flatMap { URL(string: $0.html_url) } ?? Self.releasesPageURL
        NSWorkspace.shared.open(url)
    }

    // MARK: - Subprocess & Verified Direct Swap Helpers (Non-Isolated)

    private struct ProcResult {
        let exitCode: Int32
        let stdoutData: Data
        let stdout: String
        let stderr: String
    }

    private struct UpdateError: Error {
        let message: String
        let detail: String
    }

    nonisolated private static func runProcess(executable: String, arguments: [String]) -> ProcResult {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = arguments
        proc.standardInput = FileHandle.nullDevice

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        do {
            try proc.run()
        } catch {
            return ProcResult(exitCode: 127, stdoutData: Data(), stdout: "", stderr: error.localizedDescription)
        }

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()

        return ProcResult(
            exitCode: proc.terminationStatus,
            stdoutData: outData,
            stdout: String(data: outData, encoding: .utf8) ?? "",
            stderr: String(data: errData, encoding: .utf8) ?? ""
        )
    }

    nonisolated private static func performVerifiedDirectSwap(
        zipURL: String,
        zipName: String,
        sumsURL: String,
        userAgent: String
    ) -> Result<String, UpdateError> {
        let fm = FileManager.default
        let tempDir = fm.temporaryDirectory.appendingPathComponent("odt-update-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: tempDir) }

        do {
            try fm.createDirectory(at: tempDir, withIntermediateDirectories: true)
        } catch {
            return .failure(UpdateError(message: "Could not create temp directory.", detail: error.localizedDescription))
        }

        let zipPath = tempDir.appendingPathComponent(zipName).path
        let sumsPath = tempDir.appendingPathComponent("SHA256SUMS.txt").path

        let dlSums = runProcess(executable: "/usr/bin/curl", arguments: ["-fsSL", "--max-time", "20", "-A", userAgent, "-o", sumsPath, sumsURL])
        guard dlSums.exitCode == 0 else {
            return .failure(UpdateError(message: "Failed to download SHA256SUMS.txt.", detail: dlSums.stderr))
        }

        let dlZip = runProcess(executable: "/usr/bin/curl", arguments: ["-fsSL", "--max-time", "120", "-A", userAgent, "-o", zipPath, zipURL])
        guard dlZip.exitCode == 0 else {
            return .failure(UpdateError(message: "Failed to download \(zipName).", detail: dlZip.stderr))
        }

        // Verify SHA-256 checksum (fail-closed)
        guard let sumsText = try? String(contentsOfFile: sumsPath, encoding: .utf8) else {
            return .failure(UpdateError(message: "Could not read SHA256SUMS.txt.", detail: ""))
        }
        var expectedHash: String? = nil
        for line in sumsText.split(separator: "\n") {
            let parts = line.split(whereSeparator: { $0 == " " || $0 == "\t" })
            if parts.count >= 2 && String(parts[1]) == zipName {
                expectedHash = String(parts[0]).lowercased()
                break
            }
        }
        guard let expected = expectedHash, expected.count == 64 else {
            return .failure(UpdateError(message: "SHA256SUMS.txt did not contain a valid checksum for \(zipName).", detail: sumsText))
        }

        let shaProc = runProcess(executable: "/usr/bin/shasum", arguments: ["-a", "256", zipPath])
        let actual = shaProc.stdout.split(whereSeparator: { $0 == " " || $0 == "\t" }).first.map { String($0).lowercased() } ?? ""
        guard shaProc.exitCode == 0, actual == expected else {
            return .failure(UpdateError(
                message: "SHA-256 verification failed! Update aborted.",
                detail: "Expected: \(expected)\nActual:   \(actual)"
            ))
        }

        // Extract & verify bundle identity + signature
        let extractDir = tempDir.appendingPathComponent("extract")
        try? fm.createDirectory(at: extractDir, withIntermediateDirectories: true)
        let unzip = runProcess(executable: "/usr/bin/ditto", arguments: ["-x", "-k", zipPath, extractDir.path])
        guard unzip.exitCode == 0 else {
            return .failure(UpdateError(message: "Failed to extract \(zipName).", detail: unzip.stderr))
        }

        let newApp = extractDir.appendingPathComponent("OpenDevTools.app")
        let plistURL = newApp.appendingPathComponent("Contents/Info.plist")
        guard fm.fileExists(atPath: newApp.path),
              let plist = NSDictionary(contentsOf: plistURL),
              (plist["CFBundleIdentifier"] as? String) == "dev.opendevtools.app" else {
            return .failure(UpdateError(message: "Extracted archive did not contain a valid OpenDevTools.app bundle.", detail: ""))
        }

        let verifySign = runProcess(executable: "/usr/bin/codesign", arguments: ["--verify", "--deep", "--strict", newApp.path])
        guard verifySign.exitCode == 0 else {
            return .failure(UpdateError(message: "Code signature verification failed on downloaded bundle.", detail: verifySign.stderr))
        }

        // Atomic swap with rollback backup
        let dstURL = URL(fileURLWithPath: "/Applications/OpenDevTools.app")
        let backupURL = tempDir.appendingPathComponent("OpenDevTools.backup.app")
        do {
            if fm.fileExists(atPath: dstURL.path) {
                try fm.moveItem(at: dstURL, to: backupURL)
            }
            do {
                try fm.moveItem(at: newApp, to: dstURL)
            } catch {
                if fm.fileExists(atPath: backupURL.path) {
                    try? fm.moveItem(at: backupURL, to: dstURL)
                }
                return .failure(UpdateError(message: "Could not replace /Applications/OpenDevTools.app (check permissions).", detail: error.localizedDescription))
            }
        } catch {
            return .failure(UpdateError(message: "Could not back up existing /Applications/OpenDevTools.app.", detail: error.localizedDescription))
        }

        return .success("Verified SHA-256 (\(expected.prefix(12))…) and installed to /Applications/OpenDevTools.app.")
    }
}
