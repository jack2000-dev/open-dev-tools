import { Action, ActionPanel, Clipboard, Detail, Icon, Toast, showToast } from "@raycast/api";
import { useEffect, useState } from "react";
import { evalOdt } from "./lib/odt";

interface ScrubResult {
  ok: boolean;
  error?: string;
  scrubbed?: string;
  findings?: Array<{ kind: string; token: string }>;
}

export default function ScrubSecretsCommand() {
  const [result, setResult] = useState<ScrubResult | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    (async () => {
      try {
        const text = (await Clipboard.readText()) ?? "";
        if (!text.trim()) {
          setError("Clipboard is empty.");
          return;
        }
        const res = evalOdt<ScrubResult>({ tool: "scrub", input: text });
        if (!res.ok) {
          setError(res.error || "Scrub failed.");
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
    return <Detail isLoading={isLoading} markdown={`## Secret Scrubber\n\n${error}`} />;
  }

  const count = result?.findings?.length ?? 0;
  const markdown = [
    `## Secret Scrubber — ${count} Secret${count === 1 ? "" : "s"} Redacted`,
    "",
    "```text",
    result?.scrubbed ?? "",
    "```",
  ].join("\n");

  return (
    <Detail
      isLoading={isLoading}
      markdown={markdown}
      actions={
        result?.scrubbed !== undefined ? (
          <ActionPanel>
            <Action
              title="Copy Scrubbed Text"
              icon={Icon.Clipboard}
              onAction={async () => {
                await Clipboard.copy(result.scrubbed ?? "");
                await showToast({ style: Toast.Style.Success, title: "Copied scrubbed text" });
              }}
            />
            <Action.OpenInBrowser title="Open in Open Dev Tools" url="opendevtools://scrub" />
          </ActionPanel>
        ) : undefined
      }
    />
  );
}
