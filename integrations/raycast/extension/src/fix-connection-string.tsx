import { Action, ActionPanel, Clipboard, Detail, Icon, Toast, showToast } from "@raycast/api";
import { useEffect, useState } from "react";
import { evalOdt } from "./lib/odt";

interface ConnStrResult {
  ok: boolean;
  error?: string;
  dialect?: string;
  scheme?: string;
  diagnostics?: Array<{ sev: string; code: string; msg: string }>;
  outputs?: {
    uri: string;
    dotenv: string;
    cli: string;
    redacted: string;
    jdbc?: string;
    prisma?: string;
    sqlalchemy?: string;
    libpq?: string;
  };
}

export default function FixConnectionStringCommand() {
  const [result, setResult] = useState<ConnStrResult | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    (async () => {
      try {
        const text = (await Clipboard.readText())?.trim() ?? "";
        if (!text) {
          setError("Clipboard is empty. Copy a database connection string first.");
          return;
        }
        const res = evalOdt<ConnStrResult>({ tool: "connstr", action: "fix", input: text });
        if (!res.ok) {
          setError(res.error || "Could not parse connection string.");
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
    return <Detail isLoading={isLoading} markdown={`## Connection String\n\n${error}`} />;
  }

  const redacted = result?.outputs?.redacted ?? "";
  const diags = result?.diagnostics ?? [];
  const markdown = [
    `## Fixed ${result?.dialect ?? "Database"} Connection String`,
    "",
    "### Redacted Preview (safe for screen share)",
    "```text",
    redacted,
    "```",
    diags.length > 0
      ? `\n### Remaining Warnings (${diags.length})\n` + diags.map((d) => `- **${d.sev}**: ${d.msg}`).join("\n")
      : "\nAll special-character and formatting issues resolved.",
  ].join("\n");

  const copyConcealed = async (label: string, value: string) => {
    await Clipboard.copy(value, { concealed: true });
    await showToast({ style: Toast.Style.Success, title: `Copied ${label} (concealed)` });
  };

  return (
    <Detail
      isLoading={isLoading}
      markdown={markdown}
      actions={
        result?.outputs ? (
          <ActionPanel>
            <Action
              title="Copy Fixed URI (Concealed)"
              icon={Icon.Clipboard}
              onAction={() => copyConcealed("Fixed URI", result.outputs!.uri)}
            />
            <Action.CopyToClipboard title="Copy Redacted URI" content={result.outputs.redacted} />
            <Action
              title="Copy .env Entry (Concealed)"
              icon={Icon.Document}
              onAction={() => copyConcealed(".env", result.outputs!.dotenv)}
            />
            <Action
              title="Copy CLI Command (Concealed)"
              icon={Icon.Terminal}
              onAction={() => copyConcealed("CLI command", result.outputs!.cli)}
            />
            {result.outputs.prisma ? (
              <Action
                title="Copy Prisma Datasource (Concealed)"
                icon={Icon.Code}
                onAction={() => copyConcealed("Prisma", result.outputs!.prisma!)}
              />
            ) : null}
            <Action.OpenInBrowser title="Open in Open Dev Tools" url="opendevtools://connstr" />
          </ActionPanel>
        ) : undefined
      }
    />
  );
}
