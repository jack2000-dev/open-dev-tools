import { openAppTool } from "./lib/open-app";

export default async function AutoDetectCommand() {
  await openAppTool("auto", true);
}
