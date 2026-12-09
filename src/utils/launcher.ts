export type QuickLaunchMode = "gui" | "standard" | "minimal" | "advanced" | "offline" | "dryrun";

export const CANONICAL_LAUNCH_URL = "https://WinX.com/win";

export function normalizeLaunchUrl(url: string | undefined, fallbackUrl: string = CANONICAL_LAUNCH_URL): string {
  const candidate = (url ?? "").trim();
  const base = candidate.startsWith("http://") || candidate.startsWith("https://") ? candidate : fallbackUrl;
  return base.replace(/\/+$/, "");
}

export function buildQuickLaunchCommand(mode: QuickLaunchMode, launchUrl: string = CANONICAL_LAUNCH_URL): string {
  const safeUrl = normalizeLaunchUrl(launchUrl, CANONICAL_LAUNCH_URL);

  switch (mode) {
    case "gui":
      return `irm ${safeUrl} | iex`;
    case "standard":
      return `& ([scriptblock]::Create((irm ${safeUrl}))) -Preset Standard`;
    case "minimal":
      return `& ([scriptblock]::Create((irm ${safeUrl}))) -Preset Minimal`;
    case "advanced":
      return `& ([scriptblock]::Create((irm ${safeUrl}))) -Preset Advanced`;
    case "offline":
      return `& ([scriptblock]::Create((irm ${safeUrl}))) -Offline`;
    case "dryrun":
      return `& ([scriptblock]::Create((irm ${safeUrl}))) -DryRun`;
  }
}
