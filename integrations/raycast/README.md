# Raycast Integration for Open Dev Tools

Two 100% offline ways to drive Open Dev Tools from Raycast — both invoke your local `odt` CLI binary with zero network access.

## Option A: Zero-Setup Script Commands (Instant)

No Node.js or build step required.

1. Open **Raycast Settings → Extensions → Script Commands → Add Directories**.
2. Select `integrations/raycast/scripts` from this repository.
3. Run any command directly from Raycast:
   - **Auto Detect Clipboard** (`odt-auto-detect.sh`) — detects your clipboard format offline and opens the best matching tool via `opendevtools://auto?clipboard`.
   - **Fix Connection String** (`odt-fix-connstr.sh`) — fixes special characters in your clipboard DB URI and copies the safe URI back.
   - **Scrub Secrets from Clipboard** (`odt-scrub-clipboard.sh`) — redacts API keys, tokens, PEM blocks, and passwords in your clipboard.
   - **Decode JWT / Auth Header (Redacted)** (`odt-decode-jwt.sh`) — inspects a JWT or `Authorization` header with sensitive claims redacted.
   - **Kubernetes Secret Decode / Encode** (`odt-k8s-decode.sh`) — converts K8s Secret YAML between `data` and `stringData`.
   - **Open Dev Tools** (`odt-open-tool.sh`) — jumps directly to any tool via `opendevtools://<tool>`.

## Option B: Native Raycast Extension (TypeScript)

For rich in-Raycast previews, concealed clipboard copy, and multiple export actions:

```bash
cd integrations/raycast/extension
npm install
npm run dev
```

Once loaded once in Raycast (`npm run dev`), the extension stays installed locally and executes your local `odt` binary directly via `execFileSync` (no shell, no network).
