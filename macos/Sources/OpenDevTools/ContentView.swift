import SwiftUI

struct ContentView: View {
    let container: AppContainer
    @ObservedObject var nav: NavStore
    @ObservedObject var updater: UpdaterStore
    @Binding var appearanceRaw: String

    private var appearance: AppAppearance {
        AppAppearance(rawValue: appearanceRaw) ?? .system
    }

    var body: some View {
        ZStack(alignment: .top) {
            SmoothSplitView(
                sidebarState: container.sidebar,
                sidebarWidth: 204,
                makeSidebar: { SidebarView(nav: container.nav, network: container.network, updater: container.updater) },
                makeDetail: { DetailRootView(container: container, nav: container.nav) }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(nav.selectedTool.title)
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button {
                        if nav.showQuickSwitcher {
                            nav.showQuickSwitcher = false
                        }
                        if nav.showNetworkPopover {
                            nav.showNetworkPopover = false
                        }
                        container.sidebar.toggle()
                    } label: {
                        Label("Toggle Sidebar", systemImage: "sidebar.left")
                    }
                    .labelStyle(.iconOnly)
                    .help("Toggle Sidebar (⌃⌘S)")
                }

                ToolbarItem(placement: .automatic) {
                    if nav.selectedTool == .connstr {
                        Picker("Database", selection: Binding(
                            get: { nav.selectedDialect },
                            set: {
                                nav.showQuickSwitcher = false
                                container.conn.selectDialect($0, nav: nav)
                            }
                        )) {
                            ForEach(DatabaseDialect.allCases) { db in
                                Text(db.title).tag(db)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(width: 170)
                    }
                }

                if #available(macOS 26.0, *) {
                    ToolbarSpacer(.flexible)
                } else {
                    ToolbarItem(placement: .automatic) {
                        Spacer()
                    }
                }

                ToolbarItemGroup(placement: .primaryAction) {
                    // Single unified Appearance toggle button cycling System -> Light -> Dark
                    Button {
                        nav.showQuickSwitcher = false
                        appearanceRaw = appearance.next.rawValue
                    } label: {
                        Label("Appearance", systemImage: appearance.symbol)
                    }
                    .labelStyle(.iconOnly)
                    .help("Appearance: \(appearance.title) — click for \(appearance.next.title)")

                    // Clean icon-only Mask button directly next to Search (eye = visible, eye.slash = masked)
                    Button {
                        nav.showQuickSwitcher = false
                        nav.maskSecrets.toggle()
                    } label: {
                        Label(
                            nav.maskSecrets ? "Unmask Secrets" : "Mask Secrets",
                            systemImage: nav.maskSecrets ? "eye.slash" : "eye"
                        )
                    }
                    .labelStyle(.iconOnly)
                    .help(
                        nav.maskSecrets
                            ? "Credentials masked — click to reveal (⌘⇧M)"
                            : "Mask secrets on screen (⌘⇧M)"
                    )

                    Button {
                        if nav.showQuickSwitcher {
                            nav.showQuickSwitcher = false
                        } else {
                            nav.quickSwitcherQuery = ""
                            nav.quickSwitcherIndex = 0
                            nav.showQuickSwitcher = true
                        }
                    } label: {
                        Label("Search", systemImage: "magnifyingglass")
                    }
                    .labelStyle(.iconOnly)
                    .help("Quick Switcher (⌘K)")
                }
            }

            if nav.showQuickSwitcher {
                Color.black.opacity(0.18)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {
                        nav.showQuickSwitcher = false
                    }
                    .zIndex(10)

                QuickSwitcherPanel(
                    container: container,
                    nav: nav,
                    appearanceRaw: $appearanceRaw
                )
                .padding(.top, 52)
                .zIndex(11)
            }
        }
        .sheet(isPresented: $updater.showSheet) {
            UpdateSheetView(updater: updater)
        }
    }
}

private struct DetailRootView: View {
    let container: AppContainer
    @ObservedObject var nav: NavStore

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            activeToolView
                .disabled(nav.showQuickSwitcher)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            ToastOverlay(
                message: nav.toastMessage,
                bottomPadding: nav.selectedTool == .connstr ? 58 : 16
            )
        }
        .background(Color(nsColor: .windowBackgroundColor))
    }

    @ViewBuilder
    private var activeToolView: some View {
        switch nav.selectedTool {
        case .connstr:
            ConnectionStringView(store: container.conn, nav: nav)
        case .envEscaper:
            EnvEscaperView(store: container.env, nav: nav)
        case .scrubber:
            ScrubberView(store: container.scrub, nav: nav)
        case .jwt:
            JwtAuthView(store: container.jwt, nav: nav)
        case .k8s:
            K8sSecretView(store: container.k8s, nav: nav)
        case .jsonDiff:
            JsonDiffView(store: container.json, nav: nav)
        }
    }
}

private struct SidebarView: View {
    @ObservedObject var nav: NavStore
    @ObservedObject var network: NetworkProofMonitor
    @ObservedObject var updater: UpdaterStore

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    sidebarSection("Strings & Config", tools: [.connstr, .envEscaper, .scrubber])
                    sidebarSection("Inspect & Decode", tools: [.jwt, .k8s, .jsonDiff])
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 12)
            }

            Divider()

            Button {
                network.refresh(forceTimestamp: true)
                nav.showNetworkPopover.toggle()
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(network.inetSocketCount == 0 ? Color.green : Color.red)
                        .frame(width: 6, height: 6)
                    Text("\(network.inetSocketCount) INET sockets")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(network.totalFdCount) FDs")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .help("Live Darwin libproc socket check (PID \(network.pid)) — click for details")
            .popover(isPresented: $nav.showNetworkPopover, arrowEdge: .top) {
                NetworkProofPopover(network: network, onCheckUpdates: {
                    nav.showNetworkPopover = false
                    updater.openAndCheck()
                })
            }
        }
        .disabled(nav.showQuickSwitcher)
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private func sidebarSection(_ title: String, tools: [ToolID]) -> some View {
        let isCollapsed = nav.collapsedSections.contains(title)
        return VStack(alignment: .leading, spacing: 2) {
            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    nav.toggleSection(title)
                }
            } label: {
                HStack(spacing: 5) {
                    Text(title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.tertiary)
                        .rotationEffect(.degrees(isCollapsed ? 0 : 90))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !isCollapsed {
                ForEach(tools) { tool in
                    sidebarRow(tool)
                }
            }
        }
    }

    private func sidebarRow(_ tool: ToolID) -> some View {
        let isSelected = nav.selectedTool == tool
        return Button {
            nav.selectedTool = tool
        } label: {
            HStack(spacing: 8) {
                Image(systemName: tool.symbol)
                    .font(.system(size: 13))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .frame(width: 16, alignment: .center)

                Text(tool.title)
                    .font(.system(size: 13, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if tool == .connstr && nav.connIssueCount > 0 {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 6, height: 6)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                isSelected ? Color.accentColor.opacity(0.14) : Color.clear,
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct NetworkProofPopover: View {
    @ObservedObject var network: NetworkProofMonitor
    let onCheckUpdates: () -> Void

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text("Network Traffic Monitor")
                    .font(.caption.weight(.semibold))
                Spacer()
                HStack(spacing: 4) {
                    Circle()
                        .fill(network.inetSocketCount == 0 ? Color.green : Color.red)
                        .frame(width: 6, height: 6)
                    Text(network.inetSocketCount == 0 ? "0 Active Sockets" : "\(network.inetSocketCount) Active Sockets")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(network.inetSocketCount == 0 ? .green : .red)
                }
            }

            Divider()

            VStack(spacing: 6) {
                metricRow("Process PID", value: "\(network.pid)")
                metricRow("Open INET/INET6 Sockets", value: "\(network.inetSocketCount) (libproc)")
                metricRow("Peak INET Sockets Seen", value: "\(network.peakInetSockets)")
                metricRow("Open File Descriptors", value: "\(network.totalFdCount)")
                metricRow("Core Capabilities", value: "[] (Zero Net / Zero FS)")
                metricRow("Last Checked", value: Self.timeFormatter.string(from: network.lastChecked))
            }

            Divider()

            HStack(spacing: 8) {
                Button("Check for Updates…") {
                    onCheckUpdates()
                }
                .buttonStyle(.borderless)
                .font(.caption2.weight(.medium))
                Spacer()
                Button("Re-check") {
                    network.refresh(forceTimestamp: true)
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }
        }
        .padding(12)
        .frame(width: 280)
    }

    private func metricRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.caption.monospaced())
                .foregroundStyle(.primary)
        }
    }
}

private struct ToastOverlay: View {
    let message: String?
    let bottomPadding: CGFloat

    var body: some View {
        Group {
            if let message {
                Text(message)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
                    )
                    .padding(.trailing, 16)
                    .padding(.bottom, bottomPadding)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .allowsHitTesting(false)
        .animation(.easeOut(duration: 0.16), value: message)
    }
}

struct QuickSwitcherPanel: View {
    let container: AppContainer
    @ObservedObject var nav: NavStore
    @Binding var appearanceRaw: String
    @FocusState private var isSearchFocused: Bool

    struct CommandRow: Identifiable {
        let id: String
        let group: String
        let title: String
        let symbol: String
        let action: () -> Void
    }

    private var commands: [CommandRow] {
        var list: [CommandRow] = [
            CommandRow(
                id: "clipboard-auto-detect",
                group: "Clipboard",
                title: "Auto-Detect Clipboard (⌘⇧V)",
                symbol: "wand.and.stars"
            ) {
                container.autoDetectClipboard()
            }
        ]
        list.append(contentsOf: ToolID.allCases.map { tool in
            CommandRow(id: "tool-\(tool.id)", group: "Tools", title: tool.title, symbol: tool.symbol) {
                nav.selectedTool = tool
            }
        })
        list.append(contentsOf: DatabaseDialect.allCases.map { db in
            CommandRow(id: "preset-\(db.id)", group: "Database Presets", title: "Load \(db.title) Example", symbol: "cylinder") {
                container.conn.loadPreset(db, nav: nav)
            }
        })
        list.append(contentsOf: AppAppearance.allCases.map { mode in
            CommandRow(id: "appearance-\(mode.id)", group: "Appearance", title: "Appearance: \(mode.title)", symbol: mode.symbol) {
                appearanceRaw = mode.rawValue
            }
        })
        list.append(CommandRow(
            id: "privacy-mask",
            group: "Privacy",
            title: nav.maskSecrets ? "Reveal Secrets" : "Mask Secrets",
            symbol: nav.maskSecrets ? "eye" : "eye.slash"
        ) {
            nav.maskSecrets.toggle()
        })
        list.append(CommandRow(
            id: "app-check-updates",
            group: "App",
            title: "Check for Updates & Changelog…",
            symbol: "arrow.down.circle"
        ) {
            container.updater.openAndCheck()
        })
        return list
    }

    private var filtered: [CommandRow] {
        let q = nav.quickSwitcherQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return commands }
        return commands.filter { $0.title.lowercased().contains(q) || $0.group.lowercased().contains(q) }
    }

    private func close() {
        nav.showQuickSwitcher = false
    }

    private func runSelected() {
        let list = filtered
        guard !list.isEmpty else { return }
        let idx = min(max(0, nav.quickSwitcherIndex), list.count - 1)
        list[idx].action()
        close()
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Jump to tool, preset, or appearance…", text: $nav.quickSwitcherQuery)
                    .textFieldStyle(.plain)
                    .font(.body)
                    .focused($isSearchFocused)
                    .onSubmit { runSelected() }
                Button("Esc") { close() }
                    .buttonStyle(.borderless)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(14)

            Divider()

            if filtered.isEmpty {
                VStack {
                    Spacer()
                    Text("No matching commands")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { idx, item in
                                Button {
                                    item.action()
                                    close()
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: item.symbol)
                                            .frame(width: 18)
                                            .foregroundStyle(.secondary)
                                        Text(item.title)
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        Text(item.group)
                                            .font(.caption)
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(
                                        idx == nav.quickSwitcherIndex
                                            ? Color.accentColor.opacity(0.16)
                                            : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    )
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .id(item.id)
                            }
                        }
                        .padding(6)
                    }
                    .onChange(of: nav.quickSwitcherIndex) { _, newIdx in
                        let list = filtered
                        if newIdx >= 0 && newIdx < list.count {
                            proxy.scrollTo(list[newIdx].id, anchor: .center)
                        }
                    }
                }
            }
        }
        .frame(width: 480, height: 340)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.22), radius: 24, y: 10)
        .onAppear {
            nav.quickSwitcherIndex = 0
            DispatchQueue.main.async {
                isSearchFocused = true
            }
        }
        .onDisappear {
            nav.quickSwitcherQuery = ""
            nav.quickSwitcherIndex = 0
        }
        .onChange(of: nav.quickSwitcherQuery) { _, _ in
            nav.quickSwitcherIndex = 0
        }
        .onExitCommand { close() }
        .onKeyPress(.escape) {
            close()
            return .handled
        }
        .onKeyPress(.downArrow) {
            let maxIdx = max(0, filtered.count - 1)
            nav.quickSwitcherIndex = min(nav.quickSwitcherIndex + 1, maxIdx)
            return .handled
        }
        .onKeyPress(.upArrow) {
            nav.quickSwitcherIndex = max(nav.quickSwitcherIndex - 1, 0)
            return .handled
        }
    }
}
