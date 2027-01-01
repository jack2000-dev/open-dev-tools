import { Action, ActionPanel, Icon, List } from "@raycast/api";
import { openAppTool } from "./lib/open-app";

const TOOLS = [
  { id: "auto", title: "Auto Detect Clipboard", subtitle: "Classify clipboard text and jump to the best matching tool", icon: Icon.Wand },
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
              <Action
                title={tool.id === "auto" ? "Auto Detect from Clipboard" : `Open ${tool.title} with Clipboard`}
                icon={Icon.Clipboard}
                onAction={() => openAppTool(tool.id, true)}
              />
              {tool.id !== "auto" && (
                <Action
                  title={`Open ${tool.title} Empty`}
                  icon={Icon.AppWindow}
                  onAction={() => openAppTool(tool.id, false)}
                />
              )}
            </ActionPanel>
          }
        />
      ))}
    </List>
  );
}
