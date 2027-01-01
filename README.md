<div align="center">
  <img src="assets/icon.png" width="76" height="76" alt="Open Dev Tools icon" />
  <h1>Open Dev Tools</h1>
  <p>Fast, tiny, 100% offline-first native macOS developer utilities powered by <strong>Blood</strong> and <strong>SwiftUI / AppKit</strong>.</p>
  <p><code>macOS 15+ (Apple Silicon)</code> · <code>Zero Electron</code> · <code>Zero Network</code> · <code>MIT</code></p>
  <br />
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/preview-dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="assets/preview-light.png" />
    <img src="assets/preview-dark.png" alt="Open Dev Tools — Connection String" width="880" />
  </picture>
</div>

> [!WARNING]
> **Alpha software — expect heavy bugs.** Open Dev Tools is in early active development. Always verify generated configs, connection strings, and secrets before using them in production.

---

## Tools

| Tool | What it does |
| --- | --- |
| **Connection String** | Parse, highlight broken characters (`@`, `#`, `%`, `/`, `?`), break down with per-component copy buttons, auto-fix, and export across PostgreSQL, MongoDB/SRV, Redis, MySQL/MariaDB, and SQL Server (URI, `.env`, CLI, Redacted, `libpq`, JDBC, Prisma, SQLAlchemy, JSON). |
| **.env & Escaper** | Escape multiline secrets (PEM keys, quotes, `$`, newlines) for shell/Docker/JSON/URL, and audit `.env.example` vs `.env.local` for missing keys, duplicates, and public-prefix leaks. |
| **Secret Scrubber** | Redact DB URIs, PEM private keys, API keys, and tokens into safe placeholders (`<DB_PASS_1>`, `<JWT_1>`, `<STRIPE_KEY_1>`) before pasting into tickets or chat. |
| **JWT & Auth** | Decode JWT headers/claims and `Authorization: Basic` / `Bearer` headers locally with expiry status and automatic sensitive-claim redaction. |
| **K8s Secret** | Convert `kind: Secret` YAML between base64 `data:` and plaintext `stringData:` (including multiline block scalars) without touching `ConfigMap`s. |
| **JSON Diff** | Pretty-print, minify, sort keys, and structurally diff JSON payloads with 64-bit integer precision. |

## Privacy & Zero-Socket Architecture

- **Offline by construction:** The Blood core (`core/`) declares `caps: []` (zero network/FS capabilities), and the app displays live Darwin `libproc` socket counts (`0 INET sockets`). Manual **Check for Updates…** runs out-of-process only when you click it.
- **Masked by default:** Credentials start masked for screen-share safety (`⌘⇧M` to toggle); you can still copy passwords concealed without revealing them.
- **Concealed clipboard:** Sensitive copies use `ConcealedType`, `TransientType`, and `.currentHostOnly` so clipboard managers and Handoff skip them.

## Install

### Homebrew Tap (macOS 15+, Apple Silicon)

```bash
brew tap jack2000-dev/tap
brew trust jack2000-dev/tap   # required once on newer Homebrew for third-party taps
brew install --cask open-dev-tools
```

> Installs `OpenDevTools.app` and links the companion `odt` CLI on `PATH`. Tap template: [packaging/homebrew/open-dev-tools.rb](packaging/homebrew/open-dev-tools.rb).

### Direct `.dmg` Download

Download `OpenDevTools-1.2.1-arm64.dmg` from [GitHub Releases](https://github.com/jack2000-dev/open-dev-tools/releases) and drag `OpenDevTools.app` into **Applications**.

> **In-App Updates:** Open **Open Dev Tools → Check for Updates…** (or search `Check for Updates` in `⌘K`) to view changelogs and update in place — supports both **Homebrew Cask** (`brew upgrade --cask`) and **Direct Install** (SHA-256 verified).

> **First Launch (Unsigned Build):** Open Dev Tools is ad-hoc signed (not notarized with a paid Apple Developer account). If macOS Gatekeeper blocks it on first open:
> - **System Settings:** Open **System Settings → Privacy & Security**, scroll to **Security**, and click **Open Anyway** next to *Open Dev Tools*.
> - **Or Terminal:** `xattr -dr com.apple.quarantine /Applications/OpenDevTools.app`

### Build from Source

Requires macOS 15+ (Apple Silicon), Xcode Command Line Tools, and [Blood `0.0.25`](https://blood-lang.org/).

```bash
./scripts/build-app.sh
./scripts/install-local.sh
```

## CLI (`odt`) & Raycast

```bash
odt --version
pbpaste | odt detect
echo 'postgres://admin:p@ss#99@db.local:5432/app' | odt connstr fix
pbpaste | odt scrub
pbpaste | odt auth
pbpaste | odt k8s decode
```

Deep-link straight from Raycast or any launcher with `open "opendevtools://auto?clipboard"` (or `opendevtools://<tool>?clipboard`). For zero-setup Raycast Script Commands or the native TypeScript extension, see [integrations/raycast/README.md](integrations/raycast/README.md).

## Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘K` | Quick Switcher |
| `⌘⇧V` | Auto-Detect Clipboard |
| `⌘1` – `⌘6` | Switch tools |
| `⌘⇧M` | Toggle Screen-Share Mask |
| `⌘⇧C` | Copy current Connection String output |
| `⌃⌘S` | Toggle Sidebar |

## License

MIT — see [LICENSE](LICENSE).
