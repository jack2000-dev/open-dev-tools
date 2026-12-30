import { execFileSync } from "node:child_process";
import { existsSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const CANDIDATE_PATHS = [
  process.env.ODT_BIN,
  "/opt/homebrew/bin/odt",
  "/usr/local/bin/odt",
  "/Applications/OpenDevTools.app/Contents/MacOS/odt",
  join(homedir(), "Applications/OpenDevTools.app/Contents/MacOS/odt"),
].filter((p): p is string => Boolean(p));

export function resolveOdtBinary(): string {
  for (const candidate of CANDIDATE_PATHS) {
    if (existsSync(candidate)) {
      return candidate;
    }
  }
  throw new Error(
    "Open Dev Tools CLI (`odt`) was not found. Install Open Dev Tools via Homebrew (`brew install --cask open-dev-tools`) or run `scripts/install-local.sh`."
  );
}

export function evalOdt<T extends { ok: boolean; error?: string }>(payload: Record<string, unknown>): T {
  const bin = resolveOdtBinary();
  let stdout = "";
  try {
    stdout = execFileSync(bin, ["eval"], {
      input: JSON.stringify(payload),
      encoding: "utf8",
      maxBuffer: 10 * 1024 * 1024,
      stdio: ["pipe", "pipe", "pipe"],
    });
  } catch (err: unknown) {
    const e = err as { stdout?: string; message?: string };
    if (e.stdout) {
      stdout = e.stdout;
    } else {
      throw new Error(e.message || "Failed to execute odt");
    }
  }

  return JSON.parse(stdout) as T;
}
