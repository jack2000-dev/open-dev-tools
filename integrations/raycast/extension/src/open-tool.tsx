import { Action, ActionPanel, Icon, List } from "@raycast/api";

const TOOLS = [
  { id: "connstr", title: "Connection String", subtitle: "Parse, fix special characters, and export DB URIs", icon: Icon.Link },
  { id: "env", title: ".env & Escaper", subtitle: "Escape multiline secrets and audit .env files", icon: Icon.Document },
  { id: "scrub", title: "Secret Scrubber", subtitle: "Redact tokens, keys, and passwords before sharing", icon: Icon.Shield },
  { id: "jwt", title: "JWT & Auth", subtitle: "Decode JWT claims and Authorization headers offline", icon: Icon.Key },
  { id: "k8s", title: "K8s Secret", subtitle: "Convert Kubernetes Secret YAML data <-> stringData", icon: Icon.Box },
  { id: "json", title: "JSON Diff", subtitle: "Format and structurally diff JSON payloads", icon: Icon.Code },
];

export default function OpenToolCommand() {
  return (
    <List searchBarPlaceholder="Jump to an Open Dev Tools utility...">
      {TOOLS.map((tool) => (
        <List.Item
          key={tool.id}
          icon={tool.icon}
          title={tool.title}
          subtitle={tool.subtitle}
          actions={
            <ActionPanel>
              <Action.OpenInBrowser title={`Open ${tool.title}`} url={`opendevtools://${tool.id}`} />
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}
