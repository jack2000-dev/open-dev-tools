import { getApplications, open, showToast, Toast } from "@raycast/api";

const APP_BUNDLE_ID = "dev.opendevtools.app";
const APP_NAME = "Open Dev Tools";
const DOWNLOAD_URL = "https://github.com/jack2000-dev/open-dev-tools/releases";

export async function openAppTool(tool: string, useClipboard = true): Promise<void> {
  const apps = await getApplications();
  const app = apps.find((a) => a.bundleId === APP_BUNDLE_ID || a.name === APP_NAME);

  if (!app) {
    await showToast({
      style: Toast.Style.Failure,
      title: "Open Dev Tools is not installed",
      message: "Install Open Dev Tools via Homebrew or GitHub Releases.",
      primaryAction: {
        title: "Download App",
        onAction: async (toast) => {
          await open(DOWNLOAD_URL);
          await toast.hide();
        },
      },
    });
    return;
  }

  const url = useClipboard ? `opendevtools://${tool}?clipboard` : `opendevtools://${tool}`;
  await open(url);
}
