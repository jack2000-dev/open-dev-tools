import AppKit
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max"
        case .dark: return "moon"
        }
    }

    var next: AppAppearance {
        switch self {
        case .system: return .light
        case .light: return .dark
        case .dark: return .system
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
}

enum ToolID: String, CaseIterable, Identifiable {
    case connstr
    case envEscaper
    case scrubber
    case jwt
    case k8s
    case jsonDiff

    var id: String { rawValue }

    var title: String {
        switch self {
        case .connstr: return "Connection String"
        case .envEscaper: return ".env & Escaper"
        case .scrubber: return "Secret Scrubber"
        case .jwt: return "JWT & Auth"
        case .k8s: return "K8s Secret"
        case .jsonDiff: return "JSON Diff"
        }
    }

    var symbol: String {
        switch self {
        case .connstr: return "link"
        case .envEscaper: return "doc.text"
        case .scrubber: return "checkmark.shield"
        case .jwt: return "key"
        case .k8s: return "cube"
        case .jsonDiff: return "curlybraces"
        }
    }
}

enum DatabaseDialect: String, CaseIterable, Identifiable {
    case postgres
    case mongo
    case redis
    case mysql
    case mssql

    var id: String { rawValue }

    var title: String {
        switch self {
        case .postgres: return "PostgreSQL"
        case .mongo: return "MongoDB"
        case .redis: return "Redis / Valkey"
        case .mysql: return "MySQL / MariaDB"
        case .mssql: return "SQL Server (ADO.NET)"
        }
    }

    var samplePreset: String {
        switch self {
        case .postgres:
            return "postgres://prod_admin:p@ss#99%raw@db-primary.acme.internal:5432/billing_prod?connect_timeout=10"
        case .mongo:
            return "mongodb+srv://app_svc:m@ngo/key?v=1@cluster0.xyz99.mongodb.net:27017/orders?retryWrites=true"
        case .redis:
            return "rediss://:s3cr@t%tok@redis-prod.cache.internal:6379/0"
        case .mysql:
            return "mysql://app_user:p@ss:word@mysql-prod.acme.internal:3306/shop?charset=utf8mb4"
        case .mssql:
            return "Server=sql-prod.acme.internal,1433;Database=ledger;User Id=svc_api;Password=pa;ssword\"2026;Encrypt=False"
        }
    }

    var protocolVariants: [(value: String, label: String)] {
        switch self {
        case .postgres: return [("postgresql", "postgresql://"), ("postgres", "postgres://")]
        case .mongo: return [("mongodb+srv", "mongodb+srv://"), ("mongodb", "mongodb://")]
        case .redis: return [("rediss", "rediss:// (TLS)"), ("redis", "redis://")]
        case .mysql: return [("mysql", "mysql://"), ("mariadb", "mariadb://")]
        case .mssql: return [("adonet", "ADO.NET (; KV)")]
        }
    }

    var cliLabel: String {
        switch self {
        case .postgres: return "psql"
        case .mongo: return "mongosh"
        case .redis: return "redis-cli"
        case .mysql: return "mysqlsh"
        case .mssql: return "sqlcmd"
        }
    }

    var defaultPort: String {
        switch self {
        case .postgres: return "5432"
        case .mongo: return "27017"
        case .redis: return "6379"
        case .mysql: return "3306"
        case .mssql: return "1433"
        }
    }

    var databasePlaceholder: String {
        switch self {
        case .postgres: return "postgres"
        case .mongo: return "orders"
        case .redis: return "0"
        case .mysql: return "app"
        case .mssql: return "master"
        }
    }

    var quickParams: [(key: String, value: String)] {
        switch self {
        case .postgres: return [("sslmode", "require"), ("connect_timeout", "10"), ("application_name", "myapp")]
        case .mongo: return [("retryWrites", "true"), ("authSource", "admin"), ("w", "majority")]
        case .redis: return []
        case .mysql: return [("charset", "utf8mb4")]
        case .mssql: return [("Encrypt", "True"), ("TrustServerCertificate", "False"), ("Connect Timeout", "15")]
        }
    }

    var supportedExports: [(key: String, label: String)] {
        switch self {
        case .postgres:
            return [("libpq", "libpq"), ("jdbc", "JDBC"), ("prisma", "Prisma"), ("sqlalchemy", "SQLAlchemy"), ("json", "JSON")]
        case .mysql, .mssql:
            return [("jdbc", "JDBC"), ("prisma", "Prisma"), ("sqlalchemy", "SQLAlchemy"), ("json", "JSON")]
        case .mongo:
            return [("prisma", "Prisma"), ("json", "JSON")]
        case .redis:
            return [("json", "JSON")]
        }
    }
}

// MARK: - Blood Core DTOs

struct DetectResultDTO: Codable, Equatable {
    let ok: Bool
    let tool: String
    let subtool: String
    let confidence: UInt64
    let reason: String
}

struct HostPortDTO: Codable, Equatable, Identifiable {
    var id = UUID()
    var host: String
    var port: String

    enum CodingKeys: String, CodingKey { case host, port }
}

struct ParamItemDTO: Codable, Equatable, Identifiable {
    var id = UUID()
    var enabled: Bool
    var key: String
    var value: String

    enum CodingKeys: String, CodingKey { case enabled, key, value }
}

struct DiagnosticDTO: Codable, Equatable, Identifiable {
    var sev: String
    var code: String
    var msg: String
    var id: String { "\(sev):\(code):\(msg)" }
}

struct ConnStrOutputsDTO: Codable, Equatable {
    var uri: String
    var env: String
    var cli: String
    var redacted: String
    var libpq: String
    var jdbc: String
    var prisma: String
    var sqlalchemy: String
    var json: String
}

struct ConnStrResultDTO: Codable, Equatable {
    var ok: Bool
    var dialect: String
    var scheme: String
    var is_ado_net: Bool
    var username: String
    var password: String
    var password_encoded: String
    var has_colon: Bool
    var hosts: [HostPortDTO]
    var database: String
    var params: [ParamItemDTO]
    var diagnostics: [DiagnosticDTO]
    var outputs: ConnStrOutputsDTO
    var outputs_redacted: ConnStrOutputsDTO
}

struct EscapeResultDTO: Codable, Equatable {
    var ok: Bool
    var posix_shell: String
    var docker_env: String
    var single_line: String
    var url_component: String
}

struct EnvDiffRowDTO: Codable, Equatable, Identifiable {
    var kind: String
    var key: String
    var value: String
    var note: String
    var id: String { "\(kind):\(key)" }
}

struct EnvDiffResultDTO: Codable, Equatable {
    var ok: Bool
    var issues: UInt64
    var rows: [EnvDiffRowDTO]
}

struct ScrubFindingDTO: Codable, Equatable, Identifiable {
    var token: String
    var kind: String
    var rule: String
    var preview: String
    var id: String { token }
}

struct ScrubResultDTO: Codable, Equatable {
    var ok: Bool
    var scrubbed: String
    var findings: [ScrubFindingDTO]
}

struct AuthResultDTO: Codable, Equatable {
    var ok: Bool
    var scheme: String
    var left_title: String
    var right_title: String
    var left_json: String
    var right_json: String
    var redacted_json: String
    var status: String
    var is_error: Bool
    var exp_epoch: Int64
    var has_exp: Bool
}

struct K8sResultDTO: Codable, Equatable {
    var ok: Bool
    var output: String
    var converted: UInt64
}

struct JsonFormatResultDTO: Codable, Equatable {
    var ok: Bool
    var output: String
    var error: String
}

struct JsonDiffEntryDTO: Codable, Equatable, Identifiable {
    var kind: String
    var path: String
    var detail: String
    var id: String { "\(kind):\(path)" }
}

struct JsonDiffResultDTO: Codable, Equatable {
    var ok: Bool
    var diffs: [JsonDiffEntryDTO]
    var error: String
}

// MARK: - Isolated Per-Tool Stores (Zero Whole-Window Re-Renders)

@MainActor
final class SidebarState {
    private(set) var isVisible: Bool = true
    weak var splitView: SmoothSplitContainerView?

    func toggle(animated: Bool = true) {
        setVisible(!isVisible, animated: animated)
    }

    func setVisible(_ visible: Bool, animated: Bool = true) {
        isVisible = visible
        splitView?.setSidebarVisible(visible, animated: animated)
    }
}

@MainActor
final class NavStore: ObservableObject {
    @Published var selectedTool: ToolID = .connstr
    @Published var maskSecrets: Bool = true
    @Published var collapsedSections: Set<String> = []
    @Published var showQuickSwitcher: Bool = false
    @Published var quickSwitcherQuery: String = ""
    @Published var quickSwitcherIndex: Int = 0
    @Published var toastMessage: String? = nil
    @Published var selectedDialect: DatabaseDialect = .postgres
    @Published var connIssueCount: Int = 0
    @Published var showNetworkPopover: Bool = false
    @Published var copiedButtonID: String? = nil

    private var toastTask: Task<Void, Never>?
    private var copiedResetTask: Task<Void, Never>?

    func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled {
                toastMessage = nil
            }
        }
    }

    func markCopied(_ id: String) {
        copiedResetTask?.cancel()
        copiedButtonID = id
        copiedResetTask = Task {
            try? await Task.sleep(for: .milliseconds(1300))
            if !Task.isCancelled, copiedButtonID == id {
                copiedButtonID = nil
            }
        }
    }

    func toggleSection(_ title: String) {
        if collapsedSections.contains(title) {
            collapsedSections.remove(title)
        } else {
            collapsedSections.insert(title)
        }
    }
}

@MainActor
final class ConnStrStore: ObservableObject {
    @Published var rawInput: String = ""
    @Published var result: ConnStrResultDTO? = nil
    @Published var undoStack: String? = nil
    @Published var showDetails: Bool = false
    @Published var showRawPassword: Bool = true
    @Published var passMaskedLocal: Bool = false
    @Published var outputFormat: String = "uri"

    @Published var scheme: String = "postgres"
    @Published var username: String = ""
    @Published var password: String = ""
    @Published var database: String = ""
    @Published var hosts: [HostPortDTO] = [HostPortDTO(host: "", port: "")]
    @Published var params: [ParamItemDTO] = []
    @Published var outputResult: ConnStrResultDTO? = nil
    @Published var isEditedFromInput: Bool = false
    @Published var externalEditRevision: Int = 0

    private var lastParsedRaw: String? = nil

    private struct ParseReq: Encodable {
        let tool = "connstr"
        let action: String
        let input: String
    }

    private struct BuildReq: Encodable {
        let tool = "connstr"
        let action = "build"
        let scheme: String
        let username: String
        let password: String
        let hosts: [HostPortDTO]
        let database: String
        let params: [ParamItemDTO]
    }

    func ensureInitialized(nav: NavStore) {
        if result == nil && !rawInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            parseRaw(rawInput, nav: nav, clearUndo: false)
        }
    }

    func selectDialect(_ dialect: DatabaseDialect, nav: NavStore) {
        nav.selectedDialect = dialect
        nav.selectedTool = .connstr
        ensureValidOutputFormat(for: dialect)
        scheme = dialect.protocolVariants.first?.value ?? dialect.rawValue
        if scheme == "mongodb+srv", let first = hosts.first {
            hosts = [HostPortDTO(id: first.id, host: first.host, port: "")]
        }
        let hasAnyField = hosts.contains(where: {
            !$0.host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || !$0.port.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        })
            || !database.isEmpty || !username.isEmpty || !password.isEmpty
            || params.contains(where: { $0.enabled && !$0.key.trimmingCharacters(in: .whitespaces).isEmpty })
        if !rawInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || hasAnyField {
            rebuildFromFields(nav: nav)
        } else {
            externalEditRevision += 1
        }
    }

    private static func adonetQuotedPassword(_ pw: String) -> String {
        if pw.contains(";") || pw.contains("\"") || pw.contains("'") || pw.hasPrefix(" ") || pw.hasSuffix(" ") {
            return "\"" + pw.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return pw
    }

    func updateMaskedInlineInput(_ edited: String, nav: NavStore) {
        var restored = edited
        if restored.contains("__ODT_SEC_1__") && !password.isEmpty {
            let replacement: String
            if result?.is_ado_net == true {
                replacement = Self.adonetQuotedPassword(password)
            } else {
                replacement = result?.password_encoded ?? password
            }
            restored = restored.replacingOccurrences(of: "__ODT_SEC_1__", with: replacement)
        }
        // Restore any masked sensitive query params (key=__ODT_SEC__) from stored param values
        if restored.contains("__ODT_SEC__") {
            for item in params where item.enabled && Self.isSensitiveParamKey(item.key) && !item.value.isEmpty {
                let needle = "\(item.key)=__ODT_SEC__"
                if let range = restored.range(of: needle, options: [.caseInsensitive]) {
                    let encodedVal = item.value.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? item.value
                    restored.replaceSubrange(range, with: "\(item.key)=\(encodedVal)")
                }
            }
        }
        updateRawInput(restored, nav: nav)
    }

    func loadPreset(_ dialect: DatabaseDialect, nav: NavStore) {
        let trimmedPrev = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedPrev.isEmpty && trimmedPrev != dialect.samplePreset {
            undoStack = rawInput
        } else {
            undoStack = nil
        }
        showDetails = false
        isEditedFromInput = false
        rawInput = dialect.samplePreset
        nav.selectedDialect = dialect
        nav.selectedTool = .connstr
        ensureValidOutputFormat(for: dialect)
        parseRaw(rawInput, nav: nav, clearUndo: false)
        externalEditRevision += 1
    }

    private func ensureValidOutputFormat(for dialect: DatabaseDialect) {
        let builtIns: Set<String> = ["uri", "env", "cli", "redacted"]
        let validExtras = Set(dialect.supportedExports.map(\.key))
        if !builtIns.contains(outputFormat) && !validExtras.contains(outputFormat) {
            outputFormat = "uri"
        }
    }

    func updateRawInput(_ newValue: String, nav: NavStore) {
        guard newValue != rawInput else { return }
        rawInput = newValue
        parseRaw(newValue, nav: nav, clearUndo: true)
    }

    func parseRaw(_ raw: String, nav: NavStore, clearUndo: Bool) {
        if clearUndo { undoStack = nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            lastParsedRaw = raw
            isEditedFromInput = false
            result = nil
            outputResult = nil
            username = ""
            password = ""
            database = ""
            if hosts.isEmpty {
                hosts = [HostPortDTO(host: "", port: "")]
            } else {
                hosts = [HostPortDTO(id: hosts[0].id, host: "", port: "")]
            }
            params = []
            nav.connIssueCount = 0
            return
        }
        guard raw != lastParsedRaw || result == nil else { return }
        lastParsedRaw = raw
        isEditedFromInput = false

        do {
            let res = try OdtCoreBridge.shared.eval(ParseReq(action: "parse", input: raw), as: ConnStrResultDTO.self)
            applyParsedResult(res, nav: nav)
            if res.ok && !res.diagnostics.isEmpty {
                let fixed = try OdtCoreBridge.shared.eval(ParseReq(action: "fix", input: raw), as: ConnStrResultDTO.self)
                outputResult = fixed.ok ? fixed : res
            } else {
                outputResult = res
            }
        } catch {
            nav.showToast(error.localizedDescription)
        }
    }

    func autoFix(nav: NavStore) {
        let source = rawInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? buildRawStringFromFields()
            : rawInput
        guard !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        undoStack = rawInput
        do {
            let res = try OdtCoreBridge.shared.eval(ParseReq(action: "fix", input: source), as: ConnStrResultDTO.self)
            guard res.ok && !res.outputs.uri.isEmpty else {
                nav.showToast("Input is not a valid connection string")
                return
            }
            rawInput = res.outputs.uri
            lastParsedRaw = res.outputs.uri
            isEditedFromInput = false
            applyParsedResult(res, nav: nav)
            outputResult = res
            externalEditRevision += 1
            nav.showToast("Fixed special characters & dialect rules")
        } catch {
            nav.showToast(error.localizedDescription)
        }
    }

    func undoFix(nav: NavStore) {
        guard let prev = undoStack else { return }
        undoStack = nil
        rawInput = prev
        lastParsedRaw = nil
        parseRaw(prev, nav: nav, clearUndo: false)
        externalEditRevision += 1
        nav.showToast("Restored original string")
    }

    func resetFieldEdits(nav: NavStore) {
        lastParsedRaw = nil
        parseRaw(rawInput, nav: nav, clearUndo: false)
        externalEditRevision += 1
        nav.showToast("Reverted edits to original input")
    }

    func applyOutputToInput(nav: NavStore) {
        guard let uri = outputResult?.outputs.uri, !uri.isEmpty else { return }
        undoStack = rawInput
        rawInput = uri
        lastParsedRaw = nil
        parseRaw(uri, nav: nav, clearUndo: false)
        externalEditRevision += 1
        nav.showToast("Applied output to input")
    }

    private func buildRawStringFromFields() -> String {
        let activeParams = params.filter { $0.enabled && !$0.key.trimmingCharacters(in: .whitespaces).isEmpty }
        let hasHostOrPort = hosts.contains {
            !$0.host.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || !$0.port.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if !hasHostOrPort && database.isEmpty && username.isEmpty && password.isEmpty && activeParams.isEmpty {
            return ""
        }

        if scheme == "adonet" {
            var parts: [String] = []
            let h0 = hosts.first?.host.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let p0 = hosts.first?.port.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !h0.isEmpty {
                parts.append(p0.isEmpty ? "Server=\(h0)" : "Server=\(h0),\(p0)")
            } else if !p0.isEmpty {
                parts.append("Server=,\(p0)")
            }
            if !database.isEmpty { parts.append("Database=\(database)") }
            if !username.isEmpty { parts.append("User Id=\(username)") }
            if !password.isEmpty { parts.append("Password=\(password)") }
            for item in activeParams {
                let k = item.key.trimmingCharacters(in: .whitespaces)
                parts.append("\(k)=\(item.value)")
            }
            return parts.joined(separator: ";") + ";"
        }

        var out = "\(scheme)://"
        if !username.isEmpty || !password.isEmpty {
            out += username
            if !password.isEmpty {
                out += ":\(password)"
            }
            out += "@"
        }

        let hostStrings: [String] = hosts.compactMap { h in
            let hn = h.host.trimmingCharacters(in: .whitespacesAndNewlines)
            let pn = h.port.trimmingCharacters(in: .whitespacesAndNewlines)
            if hn.isEmpty && pn.isEmpty { return nil }
            let formattedHost = (hn.contains(":") && !hn.hasPrefix("[")) ? "[\(hn)]" : hn
            if !pn.isEmpty && scheme != "mongodb+srv" {
                return "\(formattedHost):\(pn)"
            }
            return formattedHost
        }
        out += hostStrings.joined(separator: ",")

        if !database.isEmpty {
            let dbClean = database.hasPrefix("/") ? String(database.dropFirst()) : database
            out += "/\(dbClean)"
        }

        for (idx, item) in activeParams.enumerated() {
            let k = item.key.trimmingCharacters(in: .whitespaces)
            out += (idx == 0 ? "?" : "&")
            out += item.value.isEmpty ? k : "\(k)=\(item.value)"
        }
        return out
    }

    func rebuildFromFields(nav: NavStore) {
        let rawStr = buildRawStringFromFields()
        if rawStr.isEmpty {
            rawInput = ""
            lastParsedRaw = ""
            result = nil
            outputResult = nil
            isEditedFromInput = false
            nav.connIssueCount = 0
            externalEditRevision += 1
            return
        }

        do {
            let buildRes = try OdtCoreBridge.shared.eval(
                BuildReq(
                    scheme: scheme,
                    username: username,
                    password: password,
                    hosts: hosts,
                    database: database,
                    params: params
                ),
                as: ConnStrResultDTO.self
            )
            var mergedResult = buildRes
            if let parseRes = try? OdtCoreBridge.shared.eval(ParseReq(action: "parse", input: rawStr), as: ConnStrResultDTO.self),
               parseRes.ok && parseRes.password == password && parseRes.username == username {
                mergedResult.diagnostics = parseRes.diagnostics
            } else {
                var extra = buildRes.diagnostics
                if scheme == "adonet" {
                    if password.contains(";") {
                        extra.append(DiagnosticDTO(sev: "err", code: "ado_semicolon", msg: "Unquoted \";\" in ADO.NET Password (wrap in double quotes)"))
                    } else if password.contains("\"") {
                        extra.append(DiagnosticDTO(sev: "err", code: "ado_quote", msg: "Special characters in ADO.NET Password require double-quote wrapping"))
                    }
                } else {
                    if password.contains("@") { extra.append(DiagnosticDTO(sev: "err", code: "unescaped_at", msg: "Unencoded \"@\" in password -> %40")) }
                    if password.contains("#") { extra.append(DiagnosticDTO(sev: "err", code: "unescaped_hash", msg: "Unencoded \"#\" in password truncates URI -> %23")) }
                    if password.contains("?") { extra.append(DiagnosticDTO(sev: "err", code: "unescaped_q", msg: "Unencoded \"?\" in password starts query early -> %3F")) }
                    if password.contains("/") { extra.append(DiagnosticDTO(sev: "err", code: "unescaped_slash", msg: "Unencoded \"/\" in password ends authority -> %2F")) }
                    if password.contains(":") { extra.append(DiagnosticDTO(sev: "err", code: "unescaped_colon", msg: "Unencoded \":\" in password -> %3A")) }
                    if password.contains(where: { $0.isWhitespace }) { extra.append(DiagnosticDTO(sev: "err", code: "space_in_auth", msg: "Space in password -> %20")) }
                }
                mergedResult.diagnostics = extra
            }

            rawInput = rawStr
            lastParsedRaw = rawStr
            result = mergedResult
            outputResult = buildRes
            isEditedFromInput = false
            nav.connIssueCount = mergedResult.diagnostics.count
            externalEditRevision += 1
        } catch {
            nav.showToast(error.localizedDescription)
        }
    }

    private func applyParsedResult(_ res: ConnStrResultDTO, nav: NavStore) {
        result = res
        nav.connIssueCount = res.diagnostics.count
        if res.ok, let d = DatabaseDialect(rawValue: res.dialect) {
            if nav.selectedDialect != d {
                nav.selectedDialect = d
            }
            ensureValidOutputFormat(for: d)
        }
        if res.ok {
            scheme = res.scheme
            username = res.username
            password = res.password
            database = res.database

            // Preserve existing UUIDs by index so SwiftUI never tears down TextFields mid-typing
            let parsedHosts = res.hosts.isEmpty ? [HostPortDTO(host: "", port: "")] : res.hosts
            hosts = parsedHosts.enumerated().map { idx, item in
                var copy = item
                if idx < hosts.count { copy.id = hosts[idx].id }
                return copy
            }
            params = res.params.enumerated().map { idx, item in
                var copy = item
                if idx < params.count { copy.id = params[idx].id }
                return copy
            }
        } else {
            // Empty / unparsed input: keep Zone 2 usable with at least one blank host row
            username = ""
            password = ""
            database = ""
            if hosts.isEmpty {
                hosts = [HostPortDTO(host: "", port: "")]
            } else {
                hosts = [HostPortDTO(id: hosts[0].id, host: "", port: "")]
            }
            params = []
        }
    }

    static func isSensitiveParamKey(_ key: String) -> Bool {
        let kl = key.trimmingCharacters(in: .whitespaces).lowercased()
        let set: Set<String> = [
            "password", "pwd", "pass", "secret", "token", "access_token",
            "refresh_token", "id_token", "apikey", "api_key", "sig",
            "signature", "x-amz-signature", "auth", "authtoken", "client_secret", "code",
            "sslpassword", "sslkey", "tlscertificatekeyfilepassword",
            "aws_session_token", "sas", "sharedaccesskey", "passphrase", "private_key", "credential"
        ]
        return set.contains(kl)
    }
}

@MainActor
final class EnvEscaperStore: ObservableObject {
    @Published var tab: String = "escape"
    @Published var rawValue: String = ""
    @Published var escResult: EscapeResultDTO? = nil
    @Published var envExample: String = ""
    @Published var envLocal: String = ""
    @Published var envDiff: EnvDiffResultDTO? = nil
    @Published var externalEditRevision: Int = 0

    private var lastEscInput: String? = nil
    private var lastDiffKey: String? = nil

    private struct EscapeReq: Encodable { let tool = "escape"; let input: String }
    private struct EnvDiffReq: Encodable { let tool = "env_diff"; let example: String; let local: String }

    func runActiveTab(nav: NavStore) {
        if tab == "escape" {
            runEscape(nav: nav)
        } else {
            runEnvDiff(nav: nav)
        }
    }

    func runEscape(nav: NavStore) {
        if rawValue.isEmpty {
            lastEscInput = ""
            escResult = nil
            return
        }
        guard rawValue != lastEscInput || escResult == nil else { return }
        lastEscInput = rawValue
        do {
            escResult = try OdtCoreBridge.shared.eval(EscapeReq(input: rawValue), as: EscapeResultDTO.self)
        } catch {
            nav.showToast(error.localizedDescription)
        }
    }

    func runEnvDiff(nav: NavStore) {
        if envExample.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && envLocal.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lastDiffKey = "\u{0}"
            envDiff = nil
            return
        }
        let key = envExample + "\u{0}" + envLocal
        guard key != lastDiffKey || envDiff == nil else { return }
        lastDiffKey = key
        do {
            envDiff = try OdtCoreBridge.shared.eval(EnvDiffReq(example: envExample, local: envLocal), as: EnvDiffResultDTO.self)
        } catch {
            nav.showToast(error.localizedDescription)
        }
    }

    static func maskEnvLines(_ text: String) -> String {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        var openQuote: Character? = nil
        return normalized.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            let s = String(line)
            if let q = openQuote {
                // Continuation line of a multiline quoted secret
                var escaped = false
                for ch in s {
                    if q == "\"" && ch == "\\" && !escaped { escaped = true; continue }
                    if ch == q && !escaped { openQuote = nil; break }
                    escaped = false
                }
                return "••••••••"
            }
            let trimmed = s.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { return s }
            if let eq = s.firstIndex(of: "=") {
                let valPart = String(s[s.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
                if valPart.isEmpty { return s }
                if let first = valPart.first, first == "\"" || first == "'" {
                    var closed = false
                    var escaped = false
                    for ch in valPart.dropFirst() {
                        if first == "\"" && ch == "\\" && !escaped { escaped = true; continue }
                        if ch == first && !escaped { closed = true; break }
                        escaped = false
                    }
                    if !closed { openQuote = first }
                }
                return "\(s[...eq])••••••••"
            }
            return s
        }.joined(separator: "\n")
    }
}

@MainActor
final class ScrubberStore: ObservableObject {
    @Published var input: String = ""
    @Published var result: ScrubResultDTO? = nil
    @Published var externalEditRevision: Int = 0
    private var lastInput: String? = nil

    private struct ScrubReq: Encodable { let tool = "scrub"; let input: String }

    func run(nav: NavStore) {
        if input.isEmpty {
            lastInput = ""
            result = nil
            return
        }
        guard input != lastInput || result == nil else { return }
        lastInput = input
        do {
            result = try OdtCoreBridge.shared.eval(ScrubReq(input: input), as: ScrubResultDTO.self)
        } catch {
            nav.showToast(error.localizedDescription)
        }
    }
}

@MainActor
final class JwtStore: ObservableObject {
    @Published var input: String = ""
    @Published var result: AuthResultDTO? = nil
    @Published var externalEditRevision: Int = 0
    private var lastInput: String? = nil

    private struct AuthReq: Encodable { let tool = "auth"; let input: String }

    func run(nav: NavStore) {
        if input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lastInput = ""
            result = nil
            return
        }
        guard input != lastInput || result == nil else { return }
        lastInput = input
        do {
            result = try OdtCoreBridge.shared.eval(AuthReq(input: input), as: AuthResultDTO.self)
        } catch {
            nav.showToast(error.localizedDescription)
        }
    }

    var maskedInputPreview: String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()
        if lower.hasPrefix("authorization: basic ") || lower.hasPrefix("basic ") {
            return "Basic ••••••••••••••••••••••••"
        }
        if lower.hasPrefix("authorization: bearer ") || lower.hasPrefix("bearer ") {
            return "Bearer eyJ••••.••••.••••"
        }
        return trimmed.isEmpty ? "" : "••••.••••.••••"
    }
}

@MainActor
final class K8sStore: ObservableObject {
    @Published var mode: String = "decode"
    @Published var input: String = ""
    @Published var result: K8sResultDTO? = nil
    @Published var externalEditRevision: Int = 0
    private var lastKey: String? = nil

    private struct K8sReq: Encodable { let tool = "k8s"; let action: String; let input: String }

    func useOutputAsInput(nav: NavStore) {
        guard let out = result?.output, !out.isEmpty else { return }
        input = out
        mode = (mode == "decode") ? "encode" : "decode"
        externalEditRevision += 1
        run(nav: nav)
    }

    func run(nav: NavStore) {
        if input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lastKey = nil
            result = nil
            return
        }
        let key = mode + "\u{0}" + input
        guard key != lastKey || result == nil else { return }
        lastKey = key
        do {
            result = try OdtCoreBridge.shared.eval(K8sReq(action: mode, input: input), as: K8sResultDTO.self)
        } catch {
            nav.showToast(error.localizedDescription)
        }
    }

    /// Section-aware YAML secret masker: masks ALL indented values (including multiline block scalars & inline flow mappings) under `data:` / `stringData:`.
    static func maskSecretYaml(_ yaml: String) -> String {
        let normalized = yaml
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var inSecretSection = false
        var sectionIndent = 0
        var keyIndent: Int? = nil

        return lines.map { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let indent = line.prefix(while: { $0 == " " || $0 == "\t" }).count
            let cleanHeader = trimmed.split(separator: "#", maxSplits: 1).first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? trimmed

            if cleanHeader == "data:" || cleanHeader == "stringData:" {
                inSecretSection = true
                sectionIndent = indent
                keyIndent = nil
                return line
            }
            if cleanHeader.hasPrefix("data:") || cleanHeader.hasPrefix("stringData:") {
                let prefix = cleanHeader.hasPrefix("data:") ? "data:" : "stringData:"
                let pad = String(repeating: " ", count: indent)
                inSecretSection = false
                keyIndent = nil
                return "\(pad)\(prefix) { •••••••• }"
            }
            if inSecretSection && !trimmed.isEmpty && !trimmed.hasPrefix("#") && indent <= sectionIndent {
                inSecretSection = false
                keyIndent = nil
            }
            if inSecretSection && indent > sectionIndent && !trimmed.isEmpty && !trimmed.hasPrefix("#") {
                if keyIndent == nil {
                    keyIndent = indent
                }
                if let ki = keyIndent, indent > ki {
                    let pad = String(repeating: " ", count: indent)
                    return "\(pad)••••••••"
                }
                if let colon = line.firstIndex(of: ":") {
                    return "\(line[..<colon]): \"••••••••\""
                }
                let pad = String(repeating: " ", count: indent)
                return "\(pad)••••••••"
            }
            return line
        }.joined(separator: "\n")
    }
}

@MainActor
final class JsonDiffStore: ObservableObject {
    @Published var payloadA: String = ""
    @Published var payloadB: String = ""
    @Published var diffResult: JsonDiffResultDTO? = nil
    @Published var externalEditRevision: Int = 0
    private var lastKey: String? = nil

    private struct FormatReq: Encodable { let tool = "json"; let action: String; let input: String }
    private struct DiffReq: Encodable { let tool = "json"; let action = "diff"; let a: String; let b: String }

    func runDiff(nav: NavStore) {
        if payloadA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && payloadB.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lastKey = nil
            diffResult = nil
            return
        }
        let key = payloadA + "\u{0}" + payloadB
        guard key != lastKey || diffResult == nil else { return }
        lastKey = key
        do {
            diffResult = try OdtCoreBridge.shared.eval(DiffReq(a: payloadA, b: payloadB), as: JsonDiffResultDTO.self)
        } catch {
            nav.showToast(error.localizedDescription)
        }
    }

    func formatBoth(_ mode: String, nav: NavStore) {
        do {
            var errors: [String] = []
            if !payloadA.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let a = try OdtCoreBridge.shared.eval(FormatReq(action: mode, input: payloadA), as: JsonFormatResultDTO.self)
                if a.ok { payloadA = a.output } else { errors.append("Payload A: \(a.error)") }
            }
            if !payloadB.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                let b = try OdtCoreBridge.shared.eval(FormatReq(action: mode, input: payloadB), as: JsonFormatResultDTO.self)
                if b.ok { payloadB = b.output } else { errors.append("Payload B: \(b.error)") }
            }
            externalEditRevision += 1
            if !errors.isEmpty {
                nav.showToast(errors.joined(separator: " · "))
            }
            runDiff(nav: nav)
        } catch {
            nav.showToast(error.localizedDescription)
        }
    }
}

/// Non-Observable container holding isolated per-tool stores.
@MainActor
final class AppContainer {
    let nav = NavStore()
    let sidebar = SidebarState()
    let network = NetworkProofMonitor()
    let conn = ConnStrStore()
    let env = EnvEscaperStore()
    let scrub = ScrubberStore()
    let jwt = JwtStore()
    let k8s = K8sStore()
    let json = JsonDiffStore()
    let updater = UpdaterStore()

    private struct DetectReq: Encodable {
        let tool = "detect"
        let input: String
    }

    func autoDetectClipboard() {
        openWithClipboard(target: nil)
    }

    func openWithClipboard(target: ToolID?, subtool: String = "") {
        guard let raw = PasteboardService.readString(),
              !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            if let target {
                nav.selectedTool = target
            }
            nav.showToast("Clipboard is empty")
            return
        }

        if let target {
            loadClipboardIntoTool(raw, target: target, subtool: subtool)
            nav.showToast("Loaded clipboard into \(target.title)")
            return
        }

        do {
            let res = try OdtCoreBridge.shared.eval(DetectReq(input: raw), as: DetectResultDTO.self)
            guard res.ok else {
                nav.showToast(res.reason.isEmpty ? "Could not detect clipboard format" : res.reason)
                return
            }
            let resolved: ToolID = {
                switch res.tool {
                case "connstr": return .connstr
                case "jwt": return .jwt
                case "k8s": return .k8s
                case "json": return .jsonDiff
                case "scrub": return .scrubber
                default: return .envEscaper
                }
            }()
            loadClipboardIntoTool(raw, target: resolved, subtool: res.subtool)
            nav.showToast("Auto-detected \(resolved.title) · \(res.reason)")
        } catch {
            nav.showToast(error.localizedDescription)
        }
    }

    func loadClipboardIntoTool(_ text: String, target: ToolID, subtool: String = "") {
        switch target {
        case .connstr:
            conn.updateRawInput(text, nav: nav)
            conn.externalEditRevision += 1
        case .envEscaper:
            if subtool == "diff" {
                env.tab = "diff"
                env.envLocal = text
                env.externalEditRevision += 1
                env.runEnvDiff(nav: nav)
            } else {
                env.tab = "escape"
                env.rawValue = text
                env.externalEditRevision += 1
                env.runEscape(nav: nav)
            }
        case .scrubber:
            scrub.input = text
            scrub.externalEditRevision += 1
            scrub.run(nav: nav)
        case .jwt:
            jwt.input = text
            jwt.externalEditRevision += 1
            jwt.run(nav: nav)
        case .k8s:
            if subtool == "encode" || subtool == "decode" {
                k8s.mode = subtool
            } else {
                let hasStringData = text.contains("stringData:")
                let hasData = text.contains("\ndata:") || text.hasPrefix("data:")
                if hasStringData && !hasData {
                    k8s.mode = "encode"
                } else if hasData {
                    k8s.mode = "decode"
                }
            }
            k8s.input = text
            k8s.externalEditRevision += 1
            k8s.run(nav: nav)
        case .jsonDiff:
            json.payloadA = text
            json.externalEditRevision += 1
            json.runDiff(nav: nav)
        }
        nav.selectedTool = target
    }
}
