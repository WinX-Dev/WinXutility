export type Win32PriorityOption = "0x26" | "0x2A" | "0x28" | "0x02";

export interface CatalogTweakShape {
  key: string;
  type?: string;
}

export interface ProfileSelectionState {
  tweakKeys: readonly string[];
  proIds: readonly string[];
  win32Priority: Win32PriorityOption;
  hagsDisabled: boolean;
  enthusiastIds: readonly string[];
  cleanerIds: readonly string[];
  theme?: "Auto" | "Dark" | "Light";
  fontScale?: number;
}

export interface FullSuiteProfilePayload {
  profile: "WinX-Full-Suite";
  version: 1;
  exportedAt: string;
  appVersion: string;
  ui: {
    theme: "Auto" | "Dark" | "Light";
    fontScale: number;
  };
  tweaks: {
    selectedTweaks: string[];
    selectedToggles: string[];
  };
  proTweaks: {
    selectedIds: string[];
    win32Priority: Win32PriorityOption;
    hagsDisabled: boolean;
  };
  enthusiast: {
    selectedIds: string[];
  };
  cleaner: {
    enabledModuleIds: string[];
  };
}

const VALID_WIN32_PRIORITIES = new Set<Win32PriorityOption>(["0x26", "0x2A", "0x28", "0x02"]);

export function normalizeWin32Priority(value: string | undefined): Win32PriorityOption {
  const candidate = (value ?? "").trim() as Win32PriorityOption;
  return VALID_WIN32_PRIORITIES.has(candidate) ? candidate : "0x26";
}

export function dedupeAndSortIds(ids: readonly string[]): string[] {
  return Array.from(
    new Set(
      ids
        .map((id) => id.trim())
        .filter((id) => id.length > 0)
    )
  ).sort((a, b) => a.localeCompare(b));
}

export function toggleSelectionItem(current: readonly string[], id: string): string[] {
  const cleanId = id.trim();
  if (!cleanId) {
    return dedupeAndSortIds(current);
  }
  const next = new Set(current.map((item) => item.trim()).filter(Boolean));
  if (next.has(cleanId)) {
    next.delete(cleanId);
  } else {
    next.add(cleanId);
  }
  return Array.from(next).sort((a, b) => a.localeCompare(b));
}

export function mergeSelectionItems(current: readonly string[], toAdd: readonly string[]): string[] {
  return dedupeAndSortIds([...current, ...toAdd]);
}

export function excludeSelectionItems(current: readonly string[], toRemove: readonly string[]): string[] {
  const removeSet = new Set(toRemove.map((id) => id.trim()).filter(Boolean));
  return dedupeAndSortIds(current.filter((id) => !removeSet.has(id.trim())));
}

export function splitSelectedTweaksAndToggles(
  selectedKeys: readonly string[],
  catalogItems: readonly CatalogTweakShape[]
): { selectedTweaks: string[]; selectedToggles: string[] } {
  const typeByKey = new Map<string, string>();
  for (const item of catalogItems) {
    if (item.key) {
      typeByKey.set(item.key, item.type ?? "");
    }
  }

  const selectedTweaks: string[] = [];
  const selectedToggles: string[] = [];

  for (const key of dedupeAndSortIds(selectedKeys)) {
    const itemType = typeByKey.get(key);
    const isToggle = itemType === "Toggle" || (itemType === undefined && key.startsWith("WPFToggle"));
    if (isToggle) {
      selectedToggles.push(key);
    } else {
      selectedTweaks.push(key);
    }
  }

  return { selectedTweaks, selectedToggles };
}

export function buildFullSuiteProfile(
  selection: ProfileSelectionState,
  catalogItems: readonly CatalogTweakShape[],
  appVersion: string,
  exportedAt: string = new Date().toISOString()
): FullSuiteProfilePayload {
  const { selectedTweaks, selectedToggles } = splitSelectedTweaksAndToggles(selection.tweakKeys, catalogItems);
  const safeScale =
    typeof selection.fontScale === "number" && Number.isFinite(selection.fontScale)
      ? Math.round(Math.max(0.75, Math.min(2.0, selection.fontScale)) * 100) / 100
      : 1.0;

  return {
    profile: "WinX-Full-Suite",
    version: 1,
    exportedAt,
    appVersion: appVersion.trim() || "3.2",
    ui: {
      theme: selection.theme ?? "Auto",
      fontScale: safeScale,
    },
    tweaks: {
      selectedTweaks,
      selectedToggles,
    },
    proTweaks: {
      selectedIds: dedupeAndSortIds(selection.proIds),
      win32Priority: normalizeWin32Priority(selection.win32Priority),
      hagsDisabled: Boolean(selection.hagsDisabled),
    },
    enthusiast: {
      selectedIds: dedupeAndSortIds(selection.enthusiastIds),
    },
    cleaner: {
      enabledModuleIds: dedupeAndSortIds(selection.cleanerIds),
    },
  };
}

export function buildFullProfileCliCommand(filename: string = "winx-full-profile.json"): string {
  const cleanName = filename.trim().replace(/^['"]+|['"]+$/g, "") || "winx-full-profile.json";
  const pathArg = cleanName.includes("\\") || cleanName.includes("/") || cleanName.startsWith(".")
    ? cleanName
    : `.\\${cleanName}`;
  return `powershell.exe -ExecutionPolicy Bypass -File .\\WinXutility\\WinXengine\\WinX-Utility.ps1 -FullProfile "${pathArg}"`;
}
