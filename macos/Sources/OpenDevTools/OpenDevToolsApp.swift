import AppKit
import QuartzCore
import SwiftUI

private final class SidebarVSyncProbe: NSObject {
    var lastTimestamp: CFTimeInterval = 0
    var deltas: [Double] = []

    @objc func step(_ link: CADisplayLink) {
        let now = link.timestamp
        if lastTimestamp > 0 {
            deltas.append((now - lastTimestamp) * 1000.0)
        }
        lastTimestamp = now
    }
}

@main
struct OpenDevToolsApp: App {
    @AppStorage("odt.appearance") private var appearanceRaw: String = AppAppearance.system.rawValue
    private let container = AppContainer()

    private var appearance: AppAppearance {
        AppAppearance(rawValue: appearanceRaw) ?? .system
    }

    private var snapshotOutputDir: String? {
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--snapshot"), idx + 1 < args.count {
            return args[idx + 1]
        }
        return nil
    }

    private var shouldBenchSidebar: Bool {
        CommandLine.arguments.contains("--bench-sidebar")
    }

    init() {
        NSApplication.shared.setActivationPolicy(.regular)
    }

    private func applyAppearance(_ mode: AppAppearance) {
        NSApp.appearance = mode.nsAppearance
        for window in NSApp.windows {
            window.appearance = mode.nsAppearance
        }
    }

    private func handleOpenURL(_ url: URL) {
        guard url.scheme?.lowercased() == "opendevtools" else { return }
        let host = (url.host ?? "").lowercased()
        let pathTarget = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
        let target = host.isEmpty ? pathTarget : host

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let useClipboard = components?.queryItems?.contains { item in
            let name = item.name.lowercased()
            guard name == "clipboard" else { return false }
            guard let val = item.value?.lowercased() else { return true }
            return val == "1" || val == "true" || val.isEmpty
        } ?? false

        if target == "auto" || target == "detect" {
            container.autoDetectClipboard()
        } else {
            let resolved: ToolID? = {
                switch target {
                case "connstr", "connection": return .connstr
                case "env", "escape": return .envEscaper
                case "scrub", "scrubber": return .scrubber
                case "jwt", "auth": return .jwt
                case "k8s", "secret": return .k8s
                case "json", "diff": return .jsonDiff
                default: return nil
                }
            }()
            let modeParam = components?.queryItems?.first(where: { $0.name.lowercased() == "mode" })?.value?.lowercased() ?? ""
            if let tool = resolved {
                if useClipboard {
                    container.openWithClipboard(target: tool, subtool: modeParam)
                } else {
                    if tool == .k8s && (modeParam == "encode" || modeParam == "decode") {
                        container.k8s.mode = modeParam
                    }
                    container.nav.selectedTool = tool
                }
            }
        }

        container.nav.showQuickSwitcher = false
        NSApp.activate()
        if let win = NSApp.windows.first {
            win.deminiaturize(nil)
            win.makeKeyAndOrderFront(nil)
        }
    }

    @MainActor
    private func runSnapshotSequence(outDir: String) async {
        let savedAppearance = appearanceRaw
        let fm = FileManager.default
        let dirURL = URL(fileURLWithPath: outDir, isDirectory: true)
        try? fm.createDirectory(at: dirURL, withIntermediateDirectories: true)

        // Wait for the main NSWindow to attach and finish initial layout
        try? await Task.sleep(for: .milliseconds(450))
        guard let window = NSApp.windows.first(where: { $0.isVisible }) ?? NSApp.windows.first else {
            NSApp.terminate(nil)
            return
        }
        window.setContentSize(NSSize(width: 1040, height: 660))
        window.layoutIfNeeded()

        // Capture fresh empty default launch state first
        appearanceRaw = AppAppearance.dark.rawValue
        applyAppearance(.dark)
        try? await Task.sleep(for: .milliseconds(250))
        window.layoutIfNeeded()
        window.displayIfNeeded()
        captureWindow(window, to: dirURL.appendingPathComponent("00-fresh-empty.png"))

        // Populate sample fixtures for visual regression snapshots (01..16)
        container.conn.loadPreset(.postgres, nav: container.nav)
        container.env.rawValue = "-----BEGIN PRIVATE KEY-----\nMIIEvQIBADAN$secret'quote\"line\n-----END PRIVATE KEY-----"
        container.env.envExample = "DATABASE_URL=\nREDIS_URL=\nNEXT_PUBLIC_APP_URL="
        container.env.envLocal = "DATABASE_URL=postgres://dev:localpw@localhost:5432/app\nNEXT_PUBLIC_APP_URL=http://localhost:3000\nNEXT_PUBLIC_STRIPE_SECRET=sk_live_51DemoExposedKey9911"
        container.scrub.input = """
        curl https://api.acme.internal/v1/charge \\
          -H 'Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ1c3JfNDIiLCJlbWFpbCI6ImRldkBhY21lLmlvIn0.DemoSigXYZ123'
        ERROR: postgres://prod_admin:p@ss#99%raw@db.internal:5432/billing
        STRIPE_KEY=sk_live_51N9xDemoKey94aF998877  GH=ghp_DemoTokenValue1234567890abcdef
        """
        container.jwt.input = "Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ1c3JfOGY5MmEiLCJlbWFpbCI6ImRldkBhY21lLmludGVybmFsIiwiaXNzIjoiaHR0cHM6Ly9hdXRoLmFjbWUuaW50ZXJuYWwiLCJleHAiOjE3MDAwMDAwMDAsInNjb3BlIjoicmVhZDpiaWxsaW5nIn0.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c"
        container.k8s.input = """
        apiVersion: v1
        kind: Secret
        metadata:
          name: billing-db-creds
        type: Opaque
        data:
          DATABASE_URL: cG9zdGdyZXM6Ly9hcHA6cEAzcyNkYkAxMC4wLjAuMjo1NDMyL2JpbGxpbmc=
          WEBHOOK_SECRET: d2hzZWNfZGVtb185OTg4Nzc2Ng==
        """
        container.json.payloadA = "{\n  \"service\": \"billing\",\n  \"timeoutMs\": 5000,\n  \"ssl\": { \"mode\": \"require\" }\n}"
        container.json.payloadB = "{\n  \"ssl\": { \"mode\": \"verify-full\" },\n  \"service\": \"billing\",\n  \"timeoutMs\": 8000,\n  \"region\": \"us-east-1\"\n}"

        let steps: [(name: String, mode: AppAppearance, tool: ToolID, mask: Bool, palette: Bool, sidebar: Bool)] = [
            ("01-connstr-light.png", .light, .connstr, false, false, true),
            ("02-connstr-dark.png", .dark, .connstr, false, false, true),
            ("03-connstr-masked.png", .light, .connstr, true, false, true),
            ("04-env-escaper.png", .light, .envEscaper, false, false, true),
            ("05-scrubber.png", .light, .scrubber, false, false, true),
            ("06-jwt.png", .light, .jwt, false, false, true),
            ("07-k8s.png", .light, .k8s, false, false, true),
            ("08-json-diff.png", .light, .jsonDiff, false, false, true),
            ("09-command-palette.png", .light, .connstr, false, true, true),
            ("10-sidebar-collapsed.png", .light, .connstr, false, false, false),
        ]

        for step in steps {
            appearanceRaw = step.mode.rawValue
            applyAppearance(step.mode)
            container.nav.maskSecrets = step.mask
            container.nav.selectedTool = step.tool
            container.nav.showQuickSwitcher = step.palette
            container.sidebar.setVisible(step.sidebar, animated: false)
            try? await Task.sleep(for: .milliseconds(320))
            window.layoutIfNeeded()
            window.displayIfNeeded()
            captureWindow(window, to: dirURL.appendingPathComponent(step.name))
        }

        // Stress snapshot at exact minimum size (920x580) with 8 pasted hosts + expanded Details + 5 params
        window.setContentSize(NSSize(width: 920, height: 580))
        appearanceRaw = AppAppearance.dark.rawValue
        applyAppearance(.dark)
        container.nav.maskSecrets = false
        container.nav.selectedTool = .connstr
        container.nav.showQuickSwitcher = false
        container.sidebar.setVisible(true, animated: false)
        container.conn.updateRawInput(
            "postgres://prod_admin:p@ss#99%raw@h1.acme.internal:5432,h2.acme.internal:5432,h3.acme.internal:5432,h4.acme.internal:5432,h5.acme.internal:5432,h6.acme.internal:5432,h7.acme.internal:5432,h8.acme.internal:5432/billing_prod?connect_timeout=10&sslmode=require&application_name=myapp&keepalives=1&connect_timeout=10",
            nav: container.nav
        )
        container.conn.showDetails = true
        try? await Task.sleep(for: .milliseconds(320))
        window.layoutIfNeeded()
        window.displayIfNeeded()
        captureWindow(window, to: dirURL.appendingPathComponent("11-stress-minsize.png"))

        container.conn.showDetails = false
        container.conn.loadPreset(.postgres, nav: container.nav)

        // Additional Dark & Mask Mode snapshots across secondary tools
        window.setContentSize(NSSize(width: 1040, height: 660))
        let extraSteps: [(name: String, mode: AppAppearance, tool: ToolID, mask: Bool, envTab: String?)] = [
            ("12-env-diff-light.png", .light, .envEscaper, false, "diff"),
            ("13-scrubber-dark.png", .dark, .scrubber, false, nil),
            ("14-jwt-masked-dark.png", .dark, .jwt, true, nil),
            ("15-k8s-masked-light.png", .light, .k8s, true, nil),
            ("16-json-dark.png", .dark, .jsonDiff, false, nil),
        ]
        for step in extraSteps {
            appearanceRaw = step.mode.rawValue
            applyAppearance(step.mode)
            container.nav.maskSecrets = step.mask
            container.nav.selectedTool = step.tool
            if let tab = step.envTab { container.env.tab = tab }
            container.nav.showQuickSwitcher = false
            container.sidebar.setVisible(true, animated: false)
            try? await Task.sleep(for: .milliseconds(320))
            window.layoutIfNeeded()
            window.displayIfNeeded()
            captureWindow(window, to: dirURL.appendingPathComponent(step.name))
        }

        container.env.tab = "escape"

        // Targeted verification snapshots:
        // 17: Typing credentials in CONNECTION dynamically syncs raw edition to INPUT and encoded edition to OUTPUT
        appearanceRaw = AppAppearance.light.rawValue
        applyAppearance(.light)
        container.nav.maskSecrets = false
        container.nav.selectedTool = .connstr
        container.nav.showQuickSwitcher = false
        container.sidebar.setVisible(true, animated: false)
        container.conn.updateRawInput("", nav: container.nav)
        container.conn.selectDialect(.postgres, nav: container.nav)
        container.conn.hosts = [HostPortDTO(host: "db.internal", port: "5432")]
        container.conn.database = "app_db"
        container.conn.username = "app_user"
        container.conn.password = "p@ss5432"
        container.conn.params = []
        container.conn.rebuildFromFields(nav: container.nav)
        try? await Task.sleep(for: .milliseconds(320))
        window.layoutIfNeeded()
        window.displayIfNeeded()
        captureWindow(window, to: dirURL.appendingPathComponent("17-connstr-typed-fields.png"))

        // 18: Pasting input with flags (?sslmode=require&connect_timeout=10) dynamically reflects in PARAMETERS
        container.conn.updateRawInput(
            "postgresql://app_user:p@ss5432@db.internal:5432/app_db?sslmode=require&connect_timeout=10",
            nav: container.nav
        )
        try? await Task.sleep(for: .milliseconds(320))
        window.layoutIfNeeded()
        window.displayIfNeeded()
        captureWindow(window, to: dirURL.appendingPathComponent("18-connstr-pasted-sslmode.png"))

        container.nav.showQuickSwitcher = false
        container.sidebar.setVisible(true, animated: false)
        appearanceRaw = savedAppearance
        applyAppearance(AppAppearance(rawValue: savedAppearance) ?? .system)
        Foundation.exit(0)
    }

    @MainActor
    private func runSidebarBench() async {
        try? await Task.sleep(for: .milliseconds(450))
        guard let window = NSApp.windows.first(where: { $0.isVisible }) ?? NSApp.windows.first else {
            Foundation.exit(1)
        }
        window.setContentSize(NSSize(width: 1040, height: 660))
        window.layoutIfNeeded()
        try? await Task.sleep(for: .milliseconds(150))

        let probe = SidebarVSyncProbe()
        let link = window.displayLink(target: probe, selector: #selector(SidebarVSyncProbe.step(_:)))
        link.add(to: .main, forMode: .common)

        var lastT = CACurrentMediaTime()
        var deltas: [Double] = []
        let timer = Timer(timeInterval: 1.0 / 120.0, repeats: true) { _ in
            let now = CACurrentMediaTime()
            deltas.append((now - lastT) * 1000.0)
            lastT = now
        }
        RunLoop.main.add(timer, forMode: .common)

        // 3 full close + open cycles (6 normal toggles)
        var perTogglePeaks: [String] = []
        var perToggleVsync: [String] = []
        for idx in 0..<6 {
            let startCount = deltas.count
            let startVsync = probe.deltas.count
            container.sidebar.toggle(animated: true)
            try? await Task.sleep(for: .milliseconds(350))
            let slicePeak = deltas[startCount...].max() ?? 0
            let vsyncPeak = probe.deltas[startVsync...].max() ?? 0
            perTogglePeaks.append("t\(idx + 1)=\(String(format: "%.1f", slicePeak))ms")
            perToggleVsync.append("t\(idx + 1)=\(String(format: "%.1f", vsyncPeak))ms")
        }

        // 6 rapid mid-flight interrupt toggles (70ms apart) ending visible, then verify clean settle
        for _ in 0..<6 {
            container.sidebar.toggle(animated: true)
            try? await Task.sleep(for: .milliseconds(70))
        }
        try? await Task.sleep(for: .milliseconds(260))

        link.invalidate()
        timer.invalidate()

        let settledOK: Bool = {
            guard let sv = container.sidebar.splitView else { return false }
            let sideOK = abs(sv.sidebarHost.frame.origin.x - 0) < 0.5 && !sv.sidebarHost.isHidden
            let detOK = abs(sv.detailHost.frame.origin.x - sv.sidebarWidth) < 0.5
            let noAnim = sv.sidebarHost.layer?.animation(forKey: "slide") == nil && sv.detailHost.layer?.animation(forKey: "slide") == nil
            return sideOK && detOK && noAnim
        }()

        let vSorted = probe.deltas.sorted()
        let vMax = vSorted.last ?? 0
        let vP95 = vSorted.isEmpty ? 0 : vSorted[Int(Double(vSorted.count - 1) * 0.95)]
        let vOver20 = probe.deltas.filter { $0 > 20.0 }.count
        let vTop5 = vSorted.suffix(5).map { String(format: "%.1f", $0) }.joined(separator: ",")
        print("VSYNC_BENCH: frames=\(probe.deltas.count) p95=\(String(format: "%.2f", vP95))ms max=\(String(format: "%.2f", vMax))ms >20ms=\(vOver20) top5=[\(vTop5)]")
        print("PER_TOGGLE_VSYNC: \(perToggleVsync.joined(separator: " "))")
        print("RAPID_TOGGLE_SETTLED_OK=\(settledOK)")

        let sorted = deltas.sorted()
        let maxMs = sorted.last ?? 0
        let p95 = sorted.isEmpty ? 0 : sorted[Int(Double(sorted.count - 1) * 0.95)]
        let over10 = deltas.filter { $0 > 10.0 }.count
        let over16 = deltas.filter { $0 > 16.7 }.count
        let top5 = sorted.suffix(5).map { String(format: "%.1f", $0) }.joined(separator: ",")
        print("SIDEBAR_BENCH: frames=\(deltas.count) p95=\(String(format: "%.2f", p95))ms max=\(String(format: "%.2f", maxMs))ms >10ms=\(over10) >16.7ms=\(over16) top5=[\(top5)]")
        print("PER_TOGGLE_PEAKS: \(perTogglePeaks.joined(separator: " "))")
        fflush(stdout)
        Foundation.exit(0)
    }

    @MainActor
    private func captureWindow(_ window: NSWindow, to fileURL: URL) {
        guard let target = window.contentView?.superview ?? window.contentView else { return }
        let bounds = target.bounds
        guard let rep = target.bitmapImageRepForCachingDisplay(in: bounds) else { return }
        target.cacheDisplay(in: bounds, to: rep)
        if let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: fileURL)
        }
    }

    var body: some Scene {
        Window("Open Dev Tools", id: "main") {
            ContentView(
                container: container,
                nav: container.nav,
                updater: container.updater,
                appearanceRaw: $appearanceRaw
            )
            .frame(minWidth: 920, minHeight: 580)
            .background(WindowPrivacyAccessor())
            .onAppear {
                applyAppearance(appearance)
                NSApp.activate()
                if let dir = snapshotOutputDir {
                    Task { @MainActor in
                        await runSnapshotSequence(outDir: dir)
                    }
                } else if shouldBenchSidebar {
                    Task { @MainActor in
                        await runSidebarBench()
                    }
                }
            }
            .onChange(of: appearanceRaw) { _, newValue in
                applyAppearance(AppAppearance(rawValue: newValue) ?? .system)
            }
            .onOpenURL { url in
                handleOpenURL(url)
            }
        }
        .defaultSize(width: 1040, height: 660)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") {
                    container.nav.showQuickSwitcher = false
                    container.nav.showNetworkPopover = false
                    container.updater.openAndCheck()
                }
            }
            CommandGroup(after: .toolbar) {
                Menu("Appearance") {
                    Picker("Appearance", selection: $appearanceRaw) {
                        ForEach(AppAppearance.allCases) { mode in
                            Label(mode.title, systemImage: mode.symbol)
                                .tag(mode.rawValue)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Divider()
                Button("Toggle Sidebar") {
                    container.nav.showQuickSwitcher = false
                    container.nav.showNetworkPopover = false
                    container.sidebar.toggle()
                }
                .keyboardShortcut("s", modifiers: [.command, .control])

                Button("Toggle Screen-Share Mask") {
                    container.nav.showQuickSwitcher = false
                    container.nav.maskSecrets.toggle()
                }
                .keyboardShortcut("m", modifiers: [.command, .shift])

                Button("Quick Switcher") {
                    container.nav.showQuickSwitcher.toggle()
                }
                .keyboardShortcut("k", modifiers: .command)
            }

            CommandMenu("Tools") {
                Button("Auto-Detect Clipboard") {
                    container.nav.showQuickSwitcher = false
                    container.autoDetectClipboard()
                }
                .keyboardShortcut("v", modifiers: [.command, .shift])

                Divider()

                ForEach(Array(ToolID.allCases.enumerated()), id: \.element.id) { idx, tool in
                    Button(tool.title) {
                        container.nav.showQuickSwitcher = false
                        container.nav.selectedTool = tool
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(idx + 1)")), modifiers: .command)
                }
            }
        }
    }
}
