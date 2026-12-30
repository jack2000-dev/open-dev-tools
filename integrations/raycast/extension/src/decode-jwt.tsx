import { Action, ActionPanel, Clipboard, Detail } from "@raycast/api";
import { useEffect, useState } from "react";
import { evalOdt } from "./lib/odt";

interface AuthResult {
  ok: boolean;
  error?: string;
  kind?: string;
  alg?: string;
  summary?: string;
  redacted_json?: string;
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
          setError(res.error || "Not a valid JWT or Authorization header.");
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

  const markdown = [
    `## ${result?.kind ?? "Auth"} Inspection (Redacted)`,
    result?.alg ? `**Algorithm:** \`${result.alg}\`` : "",
    result?.summary ? `**Summary:** ${result.summary}` : "",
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
