import { Action, ActionPanel, Clipboard, Detail } from "@raycast/api";
import { useEffect, useState } from "react";
import { evalOdt } from "./lib/odt";

interface AuthResult {
  ok: boolean;
  error?: string;
  scheme?: string;
  left_title?: string;
  left_json?: string;
  right_title?: string;
  redacted_json?: string;
  status?: string;
  is_error?: boolean;
}

export default function DecodeJwtCommand() {
  const [result, setResult] = useState<AuthResult | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    (async () => {
      try {
        const text = (await Clipboard.readText())?.trim() ?? "";
        if (!text) {
          setError("Clipboard is empty. Copy a JWT or Authorization header first.");
          return;
        }
        const res = evalOdt<AuthResult>({ tool: "auth", input: text });
        if (!res.ok) {
          setError(res.status || res.error || "Not a valid JWT or Authorization header.");
          return;
        }
        setResult(res);
      } catch (e) {
        setError(e instanceof Error ? e.message : String(e));
      } finally {
        setIsLoading(false);
      }
    })();
  }, []);

  if (error) {
    return <Detail isLoading={isLoading} markdown={`## JWT & Auth Inspector\n\n${error}`} />;
  }

  let pretty = result?.redacted_json ?? "";
  try {
    pretty = JSON.stringify(JSON.parse(pretty), null, 2);
  } catch {
    // Keep raw redacted string
  }

  let alg = "";
  if (result?.left_json) {
    try {
      const hdr = JSON.parse(result.left_json) as { alg?: string };
      if (hdr.alg) alg = String(hdr.alg);
    } catch {
      // Non-JSON header
    }
  }

  const markdown = [
    `## ${(result?.scheme ?? "auth").toUpperCase()} Inspection (Redacted)`,
    alg ? `**Algorithm:** \`${alg}\`` : "",
    result?.status ? `**Status:** ${result.is_error ? "⚠️ " : ""}${result.status}` : "",
    "",
    "```json",
    pretty,
    "```",
  ]
    .filter(Boolean)
    .join("\n");

  return (
    <Detail
      isLoading={isLoading}
      markdown={markdown}
      actions={
        <ActionPanel>
          <Action.CopyToClipboard title="Copy Redacted JSON" content={pretty} />
          <Action.OpenInBrowser title="Open in Open Dev Tools" url="opendevtools://jwt" />
        </ActionPanel>
      }
    />
  );
}
