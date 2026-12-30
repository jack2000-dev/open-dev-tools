import { Action, ActionPanel, Clipboard, Detail, Icon, Toast, showToast } from "@raycast/api";
import { useEffect, useState } from "react";
import { evalOdt } from "./lib/odt";

interface K8sResult {
  ok: boolean;
  error?: string;
  converted?: number;
  output?: string;
}

export default function K8sSecretCommand() {
  const [mode, setMode] = useState<"decode" | "encode">("decode");
  const [result, setResult] = useState<K8sResult | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    (async () => {
      setIsLoading(true);
      setError(null);
      try {
        const text = (await Clipboard.readText()) ?? "";
        if (!text.trim()) {
          setError("Clipboard is empty. Copy a Kubernetes Secret YAML manifest first.");
          return;
        }
        const res = evalOdt<K8sResult>({ tool: "k8s", action: mode, input: text });
        if (!res.ok) {
          setError(res.error || "Invalid Kubernetes Secret YAML.");
          return;
        }
        setResult(res);
      } catch (e) {
        setError(e instanceof Error ? e.message : String(e));
      } finally {
        setIsLoading(false);
      }
    })();
  }, [mode]);

  if (error) {
    return <Detail isLoading={isLoading} markdown={`## Kubernetes Secret Codec\n\n${error}`} />;
  }

  const label = mode === "decode" ? "Decoded (`data` -> `stringData`)" : "Encoded (`stringData` -> `data`)";
  const markdown = [
    `## K8s Secret — ${label}`,
    `Converted **${result?.converted ?? 0}** key(s).`,
    "",
    "```yaml",
    result?.output ?? "",
    "```",
  ].join("\n");

  return (
    <Detail
      isLoading={isLoading}
      markdown={markdown}
      actions={
        <ActionPanel>
          <Action
            title="Copy YAML (Concealed)"
            icon={Icon.Clipboard}
            onAction={async () => {
              await Clipboard.copy(result?.output ?? "", { concealed: true });
              await showToast({ style: Toast.Style.Success, title: "Copied YAML (concealed)" });
            }}
          />
          <Action
            title={mode === "decode" ? "Switch to Encode Mode" : "Switch to Decode Mode"}
            icon={Icon.Switch}
            onAction={() => setMode(mode === "decode" ? "encode" : "decode")}
          />
          <Action.OpenInBrowser title="Open in Open Dev Tools" url="opendevtools://k8s" />
        </ActionPanel>
      }
    />
  );
}
