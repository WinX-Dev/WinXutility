import assert from "node:assert/strict";
import { describe, it } from "node:test";
import {
  buildFullProfileCliCommand,
  buildFullSuiteProfile,
  excludeSelectionItems,
  mergeSelectionItems,
  normalizeWin32Priority,
  splitSelectedTweaksAndToggles,
  toggleSelectionItem,
} from "./profileBuilder.ts";

describe("profileBuilder utilities", () => {
  const sampleCatalog = [
    { key: "WPFTweaksTelemetry", type: "CheckBox" },
    { key: "WPFTweaksEdgeDebloat", type: "CheckBox" },
    { key: "WPFToggleDarkMode", type: "Toggle" },
    { key: "WPFToggleVerboseLogon", type: "Toggle" },
  ];

  it("toggles, merges, and excludes items deterministically without duplicates", () => {
    const added = toggleSelectionItem(["03", "01"], "02");
    assert.deepEqual(added, ["01", "02", "03"]);

    const removed = toggleSelectionItem(added, "02");
    assert.deepEqual(removed, ["01", "03"]);

    const merged = mergeSelectionItems(["01", "03"], ["03", "04", " 05 "]);
    assert.deepEqual(merged, ["01", "03", "04", "05"]);

    const excluded = excludeSelectionItems(merged, ["03", "05"]);
    assert.deepEqual(excluded, ["01", "04"]);
  });

  it("splits Tweaks and Toggles accurately using catalog metadata with WPFToggle fallback", () => {
    const split = splitSelectedTweaksAndToggles(
      ["WPFTweaksTelemetry", "WPFToggleDarkMode", "WPFToggleCustomFallback", "WPFTweaksTelemetry"],
      sampleCatalog
    );

    assert.deepEqual(split.selectedTweaks, ["WPFTweaksTelemetry"]);
    assert.deepEqual(split.selectedToggles, ["WPFToggleCustomFallback", "WPFToggleDarkMode"]);
  });

  it("builds a complete WinX-Full-Suite JSON payload with clamped UI scale and normalized Win32Priority", () => {
    assert.equal(normalizeWin32Priority("0x2A"), "0x2A");
    assert.equal(normalizeWin32Priority("invalid"), "0x26");

    const payload = buildFullSuiteProfile(
      {
        tweakKeys: ["WPFTweaksEdgeDebloat", "WPFToggleDarkMode"],
        proIds: ["14", "01", "14"],
        win32Priority: "0x2A",
        hagsDisabled: true,
        enthusiastIds: ["22", "05"],
        cleanerIds: ["win-temp", "browser-edge"],
        theme: "Dark",
        fontScale: 3.5,
      },
      sampleCatalog,
      "3.2",
      "2026-12-06T00:00:00.000Z"
    );

    assert.equal(payload.profile, "WinX-Full-Suite");
    assert.equal(payload.version, 1);
    assert.equal(payload.appVersion, "3.2");
    assert.equal(payload.exportedAt, "2026-12-06T00:00:00.000Z");
    assert.deepEqual(payload.ui, { theme: "Dark", fontScale: 2.0 });
    assert.deepEqual(payload.tweaks, {
      selectedTweaks: ["WPFTweaksEdgeDebloat"],
      selectedToggles: ["WPFToggleDarkMode"],
    });
    assert.deepEqual(payload.proTweaks, {
      selectedIds: ["01", "14"],
      win32Priority: "0x2A",
      hagsDisabled: true,
    });
    assert.deepEqual(payload.enthusiast, { selectedIds: ["05", "22"] });
    assert.deepEqual(payload.cleaner, { enabledModuleIds: ["browser-edge", "win-temp"] });
  });

  it("generates portable headless CLI command for -FullProfile", () => {
    assert.equal(
      buildFullProfileCliCommand("winx-full-profile.json"),
      'powershell.exe -ExecutionPolicy Bypass -File .\\WinXutility\\WinXengine\\WinX-Utility.ps1 -FullProfile ".\\winx-full-profile.json"'
    );
    assert.equal(
      buildFullProfileCliCommand("D:\\Profiles\\gaming.json"),
      'powershell.exe -ExecutionPolicy Bypass -File .\\WinXutility\\WinXengine\\WinX-Utility.ps1 -FullProfile "D:\\Profiles\\gaming.json"'
    );
  });
});
