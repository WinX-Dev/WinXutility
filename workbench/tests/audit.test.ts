import { describe, it } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import JSZip from "jszip";

const ROOT = path.resolve(process.cwd(), "workbench");

function walkPs1(dir: string): string[] {
  const results: string[] = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const fullPath = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (entry.name === "dist" || entry.name === "tests") continue;
      results.push(...walkPs1(fullPath));
    } else if (entry.isFile() && entry.name.endsWith(".ps1")) {
      results.push(fullPath);
    }
  }
  return results;
}

function assertPowerShellBalanced(source: string, label: string): void {
  let i = 0;
  let braces = 0;
  let parens = 0;
  let brackets = 0;
  let minBraces = 0;
  let line = 1;

  while (i < source.length) {
    const ch = source[i];
    if (ch === "\n") {
      line++;
      i++;
      continue;
    }
    if (ch === "<" && source[i + 1] === "#") {
      const end = source.indexOf("#>", i + 2);
      assert.notEqual(end, -1, `${label}: unclosed block comment near line ${line}`);
      line += source.slice(i, end + 2).split("\n").length - 1;
      i = end + 2;
      continue;
    }
    if (ch === "#") {
      while (i < source.length && source[i] !== "\n") i++;
      continue;
    }
    if (
      ch === "@" &&
      (source[i + 1] === '"' || source[i + 1] === "'") &&
      (source[i + 2] === "\r" || source[i + 2] === "\n")
    ) {
      const q = source[i + 1];
      const needle = `\n${q}@`;
      const end = source.indexOf(needle, i + 2);
      assert.notEqual(end, -1, `${label}: unclosed here-string near line ${line}`);
      line += source.slice(i, end + needle.length).split("\n").length - 1;
      i = end + needle.length;
      continue;
    }
    if (ch === '"') {
      i++;
      while (i < source.length) {
        if (source[i] === "`") {
          i += 2;
          continue;
        }
        if (source[i] === "\n") line++;
        if (source[i] === '"') {
          i++;
          break;
        }
        i++;
      }
      continue;
    }
    if (ch === "'") {
      i++;
      while (i < source.length) {
        if (source[i] === "'" && source[i + 1] === "'") {
          i += 2;
          continue;
        }
        if (source[i] === "\n") line++;
        if (source[i] === "'") {
          i++;
          break;
        }
        i++;
      }
      continue;
    }
    if (ch === "{") braces++;
    else if (ch === "}") {
      braces--;
      if (braces < minBraces) minBraces = braces;
    } else if (ch === "(") parens++;
    else if (ch === ")") parens--;
    else if (ch === "[") brackets++;
    else if (ch === "]") brackets--;
    i++;
  }

  assert.equal(minBraces, 0, `${label}: unexpected closing brace`);
  assert.equal(braces, 0, `${label}: unbalanced curly braces (${braces})`);
  assert.equal(parens, 0, `${label}: unbalanced parentheses (${parens})`);
  assert.equal(brackets, 0, `${label}: unbalanced brackets (${brackets})`);
}

describe("WinX Utility workbench audit", () => {
  it("has expected workbench directory structure and .xaml conversion", () => {
    assert.equal(fs.existsSync(path.join(ROOT, "xaml/inputXML.xaml")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "xaml/inputXML.txt")), false);
    assert.equal(fs.existsSync(path.join(ROOT, "Compile.ps1")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "dist/WinX-Utility.ps1")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "functions/private/Invoke-WinXExplorerUpdate.ps1")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "functions/private/Save-WinXUiPreferences.ps1")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "functions/private/Invoke-WinXFullProfile.ps1")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "config/winx-cleaner-profile.json")), false);
  });

  it("has valid RFC 8259 JSON configuration files and consistent preset/tweak schemas", () => {
    const dns = JSON.parse(fs.readFileSync(path.join(ROOT, "config/dns.json"), "utf8"));
    const preset = JSON.parse(fs.readFileSync(path.join(ROOT, "config/preset.json"), "utf8"));
    const themes = JSON.parse(fs.readFileSync(path.join(ROOT, "config/themes.json"), "utf8"));
    const tweaks = JSON.parse(fs.readFileSync(path.join(ROOT, "config/tweaks.json"), "utf8"));

    assert.ok(Object.keys(dns).length >= 5, "dns.json should define DNS providers");
    assert.ok(themes.shared && themes.Light && themes.Dark, "themes.json should define shared, Light, Dark");

    for (const [presetName, keys] of Object.entries(preset) as [string, string[]][]) {
      assert.ok(Array.isArray(keys) && keys.length > 0, `Preset ${presetName} should be a non-empty array`);
      for (const key of keys) {
        assert.ok(tweaks[key], `Preset ${presetName} references missing tweak key: ${key}`);
      }
    }

    for (const [key, entry] of Object.entries(tweaks) as [string, Record<string, unknown>][]) {
      assert.ok(entry.category || entry.Category, `${key} missing category`);
      assert.ok(entry.Content, `${key} missing Content`);
      assert.ok(entry.Description || entry.description, `${key} missing Description`);

      for (const scriptField of ["InvokeScript", "UndoScript"]) {
        const list = entry[scriptField];
        if (Array.isArray(list)) {
          list.forEach((script, idx) => {
            assertPowerShellBalanced(String(script), `tweaks.json:${key}.${scriptField}[${idx}]`);
          });
        }
      }
    }

    const dnsComboItems = String(tweaks.WPFchangedns.ComboItems).split(/\s+/);
    for (const provider of dnsComboItems) {
      if (provider === "Default" || provider === "DHCP" || provider === "Fastest") continue;
      assert.ok(dns[provider], `WPFchangedns references missing DNS provider in dns.json: ${provider}`);
    }

    // Regression check: WPFToggleDarkMode must check thread-safe $sync.preferences.theme, not WPF ThemeButton.Content
    const darkMode = tweaks.WPFToggleDarkMode;
    const darkScripts = [...(darkMode.InvokeScript || []), ...(darkMode.UndoScript || [])].join("\n");
    assert.equal(darkScripts.includes("ThemeButton.Content"), false);
    assert.equal(darkScripts.includes("$sync.preferences.theme"), true);

    // Regression check: WPFTweaksRestorePoint, WPFOOSUbutton & cross-tab duplicates removed from Tweaks
    assert.strictEqual(tweaks.WPFTweaksRestorePoint, undefined);
    assert.strictEqual(tweaks.WPFOOSUbutton, undefined);
    assert.strictEqual(tweaks.WPFMultiplaneOverlay, undefined);
    assert.strictEqual(tweaks.WPFToggleS3Sleep, undefined);
    assert.strictEqual(tweaks.WPFToggleGameMode, undefined);
    assert.strictEqual(tweaks.WPFTweaksDiskCleanup, undefined);
    assert.strictEqual(tweaks.WPFTweaksDeleteTempFiles, undefined);
    assert.equal(preset.Standard.includes("WPFTweaksRestorePoint"), false);
    assert.equal(preset.Advanced.includes("WPFTweaksRestorePoint"), false);
    assert.equal(preset.Minimal.includes("WPFTweaksRestorePoint"), false);
    assert.equal(preset.Standard.includes("WPFTweaksDiskCleanup"), false);
    assert.equal(preset.Advanced.includes("WPFTweaksDiskCleanup"), false);
    assert.equal(preset.Standard.includes("WPFTweaksDeleteTempFiles"), false);
    assert.equal(preset.Advanced.includes("WPFTweaksDeleteTempFiles"), false);
    assert.ok(Array.isArray(tweaks.WPFTweaksWindowsAI.UndoScript) && tweaks.WPFTweaksWindowsAI.UndoScript.length > 0);
    // Regression check: no Legacy tweak InvokeScript should invoke winget (prevents auto-installing winget v2 source)
    for (const [key, entry] of Object.entries(tweaks) as [string, Record<string, unknown>][]) {
      const invokeScripts = Array.isArray(entry.InvokeScript) ? entry.InvokeScript.join("\n") : "";
      assert.equal(/\bwinget\b/i.test(invokeScripts), false, `${key}.InvokeScript should use native PowerShell instead of winget`);
    }
    const windowsAiInvoke = (tweaks.WPFTweaksWindowsAI.InvokeScript || []).join("\n");
    assert.equal(windowsAiInvoke.includes('Remove-WinXAPPX -Name "Copilot"'), true);
    assert.equal(windowsAiInvoke.includes("Remove-WinXProvisionedAPPX"), true);
    // Regression check: WPFToggleDisableLockscreen registry entry has DefaultState
    assert.strictEqual(tweaks.WPFToggleDisableLockscreen.registry[0].DefaultState, "false");
  });

  it("has valid WPF XAML with fixed resource references and required UI control names", () => {
    const xamlPath = path.join(ROOT, "xaml/inputXML.xaml");
    const xaml = fs.readFileSync(xamlPath, "utf8");

    // Validate XML structure using Python ElementTree
    execFileSync("python3", ["-c", `import xml.etree.ElementTree as ET; ET.parse(r'''${xamlPath}''')`]);

    assert.equal(xaml.includes('Title="WinX Utility"'), true);
    assert.equal(xaml.includes('Width="1280"'), true);
    assert.equal(xaml.includes('Height="760"'), true);
    assert.equal(xaml.includes('MinWidth="1024"'), true);
    assert.equal(xaml.includes('MinHeight="640"'), true);
    assert.equal(xaml.includes('TextOptions.TextFormattingMode="Ideal"'), true);
    assert.equal(xaml.includes('TextOptions.TextRenderingMode="ClearType"'), true);
    assert.equal(xaml.includes("TextOptions.DisplayColorMode"), false);
    assert.equal(xaml.includes('RenderOptions.BitmapScalingMode="HighQuality"'), true);
    assert.equal(xaml.includes('<Canvas Width="36" Height="28">'), true);
    assert.equal(xaml.includes('Text="WinX Utility" FontFamily="Segoe UI"'), true);
    assert.equal(xaml.includes("CheckBoxBulletDecoratorSize *0.85"), false);
    assert.equal(xaml.includes("{DynamicResource ScrollThumbs}"), false);
    assert.equal(xaml.includes("{StaticResource ScrollThumbs}"), true);

    const names = new Set([...xaml.matchAll(/\bName="([^"]+)"/g)].map((m) => m[1]));
    for (const requiredControl of [
      "WPFMainGrid",
      "NavLogoPanel",
      "WPFTabNav",
      "WPFCommandSidebar",
      "WPFSelectionCountLabel",
      "tweakspanel",
      "WPFTweaksbutton",
      "WPFstandard",
      "WPFminimal",
      "WPFAdvanced",
      "WPFClearTweaksSelection",
      "ThemeButton",
      "SettingsButton",
      "FontScalingValue",
      "FontScalingSlider",
      "FontScalingResetButton",
      "FontScalingApplyButton",
      "ImportFullProfileMenuItem",
      "ExportFullProfileMenuItem",
      "AboutMenuItem",
      "JobQueueButton",
      "WPFTweaksProgressBar",
      "WPFTweaksProgressLabel",
      "WPFTweaksProgressValue",
      "WPFTweaksWorkingPanel",
      "WPFTweaksWorkingLabel",
      "ProCommandSidebar",
      "ProWorkspaceContent",
      "ProWorkingPanel",
      "ProWorkingSpinner",
      "ProWorkingLabel",
      "EnthCommandSidebar",
      "EnthWorkspaceContent",
      "EnthWorkingPanel",
      "EnthWorkingSpinner",
      "EnthWorkingLabel",
      "CleanCommandSidebar",
      "CleanWorkspaceContent",
      "CleanWorkingPanel",
      "CleanWorkingSpinner",
      "CleanWorkingLabel",
      "RestoreCommandSidebar",
      "RestoreWorkspaceContent",
      "RestoreWorkingPanel",
      "RestoreWorkingSpinner",
      "RestoreWorkingLabel",
      "NavTabLegacy",
      "NavTabPro",
      "NavTabEnthusiast",
      "NavTabCleaner",
      "NavTabRestore",
      "WPFTabPro",
      "WPFTabEnthusiast",
      "WPFTabCleaner",
      "WPFTabRestore",
      "RestoreBtnFilterEnthusiast",
      "RestoreBtnScan",
      "RestoreBtnCreatePoint",
      "RestoreBtnRestoreSelected",
      "RestoreTxtSelectedCount",
      "RestoreItemsStack",
      "CleanBtnOpenRestoreTab",
      "ProBtnOpenRestoreTab",
      "ProRow01",
      "ProRow26",
      "ProBadge01",
      "ProBadge26",
      "ProBtnApplySelected",
      "ProTxtExplorerCount",
      "EnthRow01",
      "EnthRow32",
      "EnthBadge01",
      "EnthBadge32",
      "EnthChkTweak01",
      "EnthChkTweak32",
      "EnthBtnApplySelected",
      "EnthTxtSelectedCount",
      "EnthBtnOpenRestoreTab",
      "EnthBtnPresetAuto",
      "CleanModuleStack",
      "CleanBtnRun",
      "CleanProgressBar",
      "CleanChkHideUnavailable",
      "CleanTxtExplorerCount",
      "ProTxtSummaryCount",
      "EnthTxtSummaryCount",
    ]) {
      assert.equal(names.has(requiredControl), true, `Missing XAML control Name="${requiredControl}"`);
    }
    for (const removedUi of [
      "WPFUndoall",
      "WPFGetInstalledTweaks",
      "RestoreTxtPointDesc",
      "ProBtnRevertSelected",
      "ProChkDryRun",
      "RestoreBtnOpenRstrui",
      "FontScalingButton",
      "FontScalingPopup",
      "CleanCboSafety",
      "CleanBtnCatDebloat",
      "ProRow27",
      "ProRow28",
      "ProRow29",
      "ProRow30",
      "ProBadge27",
      "ProBadge28",
      "ProBadge29",
      "ProBadge30",
      "CleanChkRestorePoint",
      "ProBtnCreateBackup",
      "ProBtnRestoreDefault",
      "RestorePointsStack",
      "RestoreTxtProtectionState",
      "RestoreBtnRefreshPoints",
      "RestoreChkIncludePartial",
      "RestoreTxtStatusStrip",
      "CleanTxtSystemInfoStrip",
      "CleanTargetManifestStack",
      "CleanTxtManifestSummary",
      "ProPnlSelectedQueue",
      "ProBtnShowModified",
      "ProTxtQueueHeader",
      "ProTxtQueueSummary",
      "ProRestorePreviewBanner",
      "ProHwHint05",
      "WPFTab2BT",
      "SearchBar",
      "SearchBarIcon",
      "SearchBarClearButton",
      "DocumentationMenuItem",
    ]) {
      assert.equal(names.has(removedUi), false, `Removed XAML control Name="${removedUi}" must not exist`);
    }
    assert.equal(xaml.includes('Name="NavTabLegacy" Content="Tweaks"'), true);
    assert.equal(xaml.includes('Name="NavTabPro" Content="ProTweaks"'), true);
    assert.equal(xaml.includes('Name="ProBtnOpenRestoreTab" Content="Open Restore Tab (Restore Point)"'), true);
    assert.equal(xaml.includes('Content="Select All"'), true);
    assert.equal(xaml.includes('Content="Deselect All"'), true);
    assert.equal(xaml.includes('Text="0/26 options selected"'), true);
    assert.equal(xaml.includes('Content="Auto Hardware Scan"'), true);
    assert.equal(xaml.includes('Content="Desktop Balanced"'), true);
    assert.equal(xaml.includes('Content="Desktop Max Performance"'), true);
    assert.equal(xaml.includes('Content="Laptop Battery Safe"'), true);
    assert.equal(xaml.includes('Content="Laptop Plugged-In Max"'), true);
    assert.equal(xaml.includes('Content="All (16)"'), true);
    assert.equal(xaml.includes('Text="0/0 reversible items selected"'), true);
    assert.equal(xaml.includes('Text="{TemplateBinding SelectionBoxItem}"'), true);
    assert.equal(xaml.includes('TextBlock Name="ContentSite"'), true);
    assert.equal(xaml.includes('Foreground="{DynamicResource ComboBoxForegroundColor}"'), true);
    assert.equal(xaml.includes('<Setter TargetName="Border" Property="BorderBrush" Value="{DynamicResource MainForegroundColor}"/>'), true);
    assert.equal(xaml.includes("Tweak catalog"), false);
    assert.equal(xaml.includes("HoverTextBlockStyle"), false);
    assert.equal(xaml.includes('Name="ProTxtHeaderSubtitle"') && !xaml.includes('Name="ProTxtHeaderSubtitle"\n                                           Grid.Column="0"\n                                           Text="AUTO-DETECT: [READY] | Open ProTweaks hardware scan or press Refresh to audit all 26 tweaks."\n                                           FontFamily="Consolas"'), true);
    // Verify ProTweak & Enthusiast XAML sections use Segoe UI / SmallTextFontSize rather than Consolas / MonoFontSize
    const proTabStart = xaml.indexOf('Name="WPFTabPro"');
    const enthTabStart = xaml.indexOf('Name="WPFTabEnthusiast"');
    const proTabEnd = xaml.indexOf('Name="WPFTabCleaner"');
    assert.ok(proTabStart > 0 && enthTabStart > proTabStart && proTabEnd > enthTabStart);
    const proTabXml = xaml.slice(proTabStart, enthTabStart);
    assert.equal(proTabXml.includes("Consolas"), false);
    assert.equal(proTabXml.includes("MonoFontSize"), false);
    const enthTabXml = xaml.slice(enthTabStart, proTabEnd);
    assert.equal(enthTabXml.includes("Consolas"), false);
    assert.equal(enthTabXml.includes("MonoFontSize"), false);
    assert.equal(enthTabXml.includes('Text="0/32 options selected"'), true);
    assert.equal(enthTabXml.includes('Content="All (32)"'), true);
    assert.equal(enthTabXml.includes('Content="Auto Hadware Scan"'), true);

    // Every StaticResource referenced in XAML must be defined via x:Key
    const definedKeys = new Set([...xaml.matchAll(/x:Key="([^"]+)"/g)].map((m) => m[1]));
    for (const m of xaml.matchAll(/\{StaticResource\s+([A-Za-z0-9_]+)\}/g)) {
      assert.equal(definedKeys.has(m[1]), true, `Undefined StaticResource: ${m[1]}`);
    }

    // Every DynamicResource must be valid identifier (no math expressions) and present in XAML or themes.json
    const themes = JSON.parse(fs.readFileSync(path.join(ROOT, "config/themes.json"), "utf8"));
    const themeKeys = new Set<string>([
      ...Object.keys(themes.shared),
      ...Object.keys(themes.Light),
      ...Object.keys(themes.Dark),
      "CBorderColor",
      "CButtonBackgroundMouseoverColor",
      "CMainGradientTopColor",
      "CMainGradientBottomColor",
    ]);
    for (const m of xaml.matchAll(/\{DynamicResource\s+([^}]+)\}/g)) {
      const key = m[1].trim();
      assert.match(key, /^[A-Za-z0-9_]+$/, `Invalid DynamicResource key: ${key}`);
      assert.equal(
        definedKeys.has(key) || themeKeys.has(key),
        true,
        `DynamicResource '${key}' not found in XAML x:Key or themes.json`
      );
    }

    // Regression check: XamlReader.Load safety (no Name/x:Name on non-FrameworkElement tags, no duplicate UI names outside templates, no code-behind event attrs)
    assert.equal(xaml.includes("CleanBannerLogoRotate"), false, "CleanBannerLogoRotate must not remain in inputXML.xaml");
    assert.equal(names.has("CleanBannerLogoGrid"), true, "CleanBannerLogoGrid must exist in inputXML.xaml");

    const xamlAuditPy = `
import sys, xml.etree.ElementTree as ET
tree = ET.parse(sys.argv[1])
root = tree.getroot()
non_fe_tags = {
    "RotateTransform", "ScaleTransform", "TranslateTransform", "SkewTransform", "MatrixTransform",
    "TransformGroup", "GradientStop", "LinearGradientBrush", "RadialGradientBrush", "SolidColorBrush",
    "Geometry", "PathGeometry", "ColumnDefinition", "RowDefinition", "Setter", "Trigger",
    "DataTrigger", "DropShadowEffect"
}
template_tags = {"ControlTemplate", "DataTemplate", "ItemsPanelTemplate"}
bad_non_fe = []
dup_names = []
bad_attrs = []
seen = set()
event_attrs = {"Click", "Checked", "Unchecked", "SelectionChanged", "TextChanged", "Loaded", "Closing", "Class"}

def walk(elem, in_template=False):
    tag = elem.tag.split("}")[-1]
    tmpl = in_template or (tag in template_tags)
    name_val = None
    for k, v in elem.attrib.items():
        local = k.split("}")[-1]
        if local in ("Name",):
            name_val = v
        if local in event_attrs:
            bad_attrs.append(f"{tag}.{local}={v}")
    if name_val is not None:
        if tag in non_fe_tags:
            bad_non_fe.append(f"{tag}.Name={name_val}")
        if not tmpl:
            if name_val in seen:
                dup_names.append(name_val)
            seen.add(name_val)
    for child in elem:
        walk(child, tmpl)

walk(root)
assert not bad_non_fe, f"Non-FrameworkElement Name attributes found: {bad_non_fe}"
assert not dup_names, f"Duplicate Name attributes outside templates: {dup_names}"
assert not bad_attrs, f"Disallowed XAML event/code-behind attributes found: {bad_attrs}"
`;
    execFileSync("python3", ["-c", xamlAuditPy, xamlPath]);
  });

  it("has balanced PowerShell syntax across all scripts and no undefined helper calls", () => {
    const psFiles = walkPs1(ROOT);
    assert.ok(psFiles.length >= 68, `Expected >= 68 .ps1 files, got ${psFiles.length}`);

    const defined = new Set<string>();
    for (const file of psFiles) {
      const src = fs.readFileSync(file, "utf8");
      assertPowerShellBalanced(src, path.relative(ROOT, file));
      for (const m of src.matchAll(/\bfunction\s+([A-Za-z0-9_-]+)/gi)) {
        defined.add(m[1].toLowerCase());
      }
    }

    const tweaks = JSON.parse(fs.readFileSync(path.join(ROOT, "config/tweaks.json"), "utf8"));
    for (const file of psFiles) {
      // Strip comments so comment-only names aren't flagged
      const src = fs
        .readFileSync(file, "utf8")
        .replace(/<#[\s\S]*?#>/g, "")
        .replace(/#.*$/gm, "");
      for (const m of src.matchAll(/\b([A-Za-z]+-(?:WinX|WPF)[A-Za-z0-9_]*)\b/gi)) {
        assert.equal(
          defined.has(m[1].toLowerCase()),
          true,
          `Undefined function '${m[1]}' referenced in ${path.relative(ROOT, file)}`
        );
      }
    }

    for (const [key, entry] of Object.entries(tweaks) as [string, Record<string, unknown>][]) {
      for (const field of ["InvokeScript", "UndoScript"]) {
        const scripts = entry[field];
        if (!Array.isArray(scripts)) continue;
        for (const s of scripts) {
          for (const m of String(s).matchAll(/\b([A-Za-z]+-(?:WinX|WPF)[A-Za-z0-9_]*)\b/gi)) {
            assert.equal(defined.has(m[1].toLowerCase()), true, `Undefined function '${m[1]}' in ${key}.${field}`);
          }
        }
      }
    }

    // Verify zero legacy third-party utility references remain across all workbench and web source directories
    const forbiddenLegacyPattern = new RegExp(
      `${["win", "util"].join("")}|${["chris", "titus"].join("")}`,
      "i"
    );
    for (const relDir of ["config", "functions", "scripts", "xaml"]) {
      const stack = [path.join(ROOT, relDir)];
      while (stack.length > 0) {
        const cur = stack.pop()!;
        for (const entry of fs.readdirSync(cur, { withFileTypes: true })) {
          const full = path.join(cur, entry.name);
          if (entry.isDirectory()) {
            stack.push(full);
          } else if (entry.isFile() && /\.(ps1|psm1|psd1|cmd|xaml|json|md|txt)$/i.test(entry.name)) {
            assert.equal(forbiddenLegacyPattern.test(entry.name), false, `Forbidden filename: ${full}`);
            const text = fs.readFileSync(full, "utf8");
            assert.equal(forbiddenLegacyPattern.test(text), false, `Forbidden legacy reference in ${path.relative(ROOT, full)}`);
          }
        }
      }
    }
    for (const rootFile of ["Compile.ps1", "README.md"]) {
      const text = fs.readFileSync(path.join(ROOT, rootFile), "utf8");
      assert.equal(forbiddenLegacyPattern.test(text), false, `Forbidden legacy reference in ${rootFile}`);
    }
    const repoRoot = path.resolve(ROOT, "..");
    for (const repoFile of ["README.md", "LICENSE", "package.json", "index.html", "server.ts"]) {
      const text = fs.readFileSync(path.join(repoRoot, repoFile), "utf8");
      assert.equal(forbiddenLegacyPattern.test(text), false, `Forbidden legacy reference in ${repoFile}`);
    }
    const srcStack = [path.join(repoRoot, "src")];
    while (srcStack.length > 0) {
      const cur = srcStack.pop()!;
      for (const entry of fs.readdirSync(cur, { withFileTypes: true })) {
        const full = path.join(cur, entry.name);
        if (entry.isDirectory()) {
          srcStack.push(full);
        } else if (entry.isFile() && /\.(ts|tsx|css|json|md)$/i.test(entry.name)) {
          const text = fs.readFileSync(full, "utf8");
          assert.equal(forbiddenLegacyPattern.test(text), false, `Forbidden legacy reference in ${path.relative(repoRoot, full)}`);
        }
      }
    }
  });

  it("produces a valid UTF-8 BOM single-file build in dist/WinX-Utility.ps1", async () => {
    const distPath = path.join(ROOT, "dist/WinX-Utility.ps1");
    const rawBuf = fs.readFileSync(distPath);
    assert.equal(rawBuf[0], 0xef);
    assert.equal(rawBuf[1], 0xbb);
    assert.equal(rawBuf[2], 0xbf);

    const compiled = rawBuf.subarray(3).toString("utf8");
    assertPowerShellBalanced(compiled, "dist/WinX-Utility.ps1");

    // Verify param(...) is the first non-comment statement
    const withoutComments = compiled.replace(/<#[\s\S]*?#>/g, "").replace(/^\s+/g, "");
    assert.equal(withoutComments.startsWith("param ("), true, "Compiled script must start with param(...)");

    // Verify no leftover build placeholders or stale branding
    assert.equal(compiled.includes("#{replaceme}"), false);
    assert.equal(compiled.includes("#{islocalcompile}"), false);
    assert.equal(compiled.includes("WinX Tweak"), false);
    assert.equal(compiled.includes("WinX LegacyTweak"), false);
    assert.equal(compiled.includes("WPFOOSUbutton"), false);
    assert.equal(compiled.includes("ProChkDryRun"), false);

    // Verify embedded sections
    assert.equal(compiled.includes("$inputXML = @'"), true);
    assert.equal(compiled.includes("$sync.configs.tweaks = (@'"), true);
    assert.equal(compiled.includes("$sync.configs.preset = (@'"), true);
    assert.equal(compiled.includes("$sync.configs.dns = (@'"), true);
    assert.equal(compiled.includes("$sync.configs.themes = (@'"), true);

    // Verify HD Per-Monitor V2 DPI awareness (thread + AppContext), See You Again! console hold, and modern CMD launcher
    assert.equal(compiled.includes("Enable-WinXDpiAwareness"), true);
    assert.equal(compiled.includes("SetThreadDpiAwarenessContext"), true);
    assert.equal(compiled.includes("SetProcessDpiAwarenessContext"), true);
    assert.equal(compiled.includes("DoNotScaleForDpiChanges"), true);
    assert.equal(compiled.includes("See You Again!"), true);
    assert.equal(compiled.includes("Log saved at:"), true);

    assert.equal(fs.existsSync(path.join(ROOT, "scripts/WinX-Launcher.vbs")), false);
    assert.equal(fs.existsSync(path.join(ROOT, "dist/WinX-Launcher.vbs")), false);
    const cmdPath = path.join(ROOT, "dist/WinX-Launcher.cmd");
    assert.equal(fs.existsSync(cmdPath), true);
    const cmd = fs.readFileSync(cmdPath, "utf8");
    assert.equal(cmd.includes("%WINX_DIR%\\WinXutility"), true);
    assert.equal(cmd.includes("%WINX_ENGINE_DIR%\\WinX-Utility.ps1"), true);
    assert.equal(cmd.includes("%WINX_APP_DIR%\\WinXicon"), true);
    assert.equal(cmd.includes("SaveUi"), true);
    assert.equal(cmd.includes("WinX Launcher.lnk"), true);
    assert.equal(cmd.includes("WinX.ico"), true);
    assert.equal(cmd.includes("WinX-Utility.ico"), false);
    assert.equal(cmd.includes("IconLocation"), true);
    assert.equal(cmd.includes("Unblock-File"), true);
    assert.equal(cmd.includes("-STA -ExecutionPolicy Bypass -File"), true);
    assert.equal(cmd.includes("-NoShortcut"), true);
    assert.equal(cmd.includes("WindowsPowerShell\\v1.0\\powershell.exe"), true);
    assert.equal(cmd.includes("\r\n"), true);

    // Verify all 5 workspaces support animated working overlays & no initialized tab rescans on tab switch
    for (const spinName of ["TweaksSpin", "ProSpin", "EnthSpin", "CleanSpin", "RestoreSpin", "CleanBannerSpin"]) {
      assert.equal(compiled.includes(spinName), true, `Missing storyboard spin animation ${spinName}`);
    }
    const workingViewSrc = fs.readFileSync(path.join(ROOT, "functions/private/Set-WinXWorkingView.ps1"), "utf8");
    for (const area of ['"Tweaks"', '"ProTweaks"', '"Enthusiast"', '"Cleaner"', '"Restore"']) {
      assert.equal(workingViewSrc.includes(area), true, `Set-WinXWorkingView missing ${area}`);
    }
    const tabContentSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXTabContent.ps1"), "utf8");
    assert.equal(tabContentSrc.includes("if ($sync.InitializedTabs[$TabName]) {\r\n        return\r\n    }") || tabContentSrc.includes("if ($sync.InitializedTabs[$TabName]) {\n        return\n    }"), true);
    assert.equal(tabContentSrc.includes("Invoke-RestoreSystemScan"), false);
    assert.equal(tabContentSrc.includes("RestoreDirty"), false);
    assert.equal(tabContentSrc.includes("Invoke-CleanerScan"), false);

    // Verify zero legacy external references or (?) link controls remain in compiled script or tweaks.json
    const lowerCompiled = compiled.toLowerCase();
    assert.equal(lowerCompiled.includes(["chris", "titus"].join("")), false);
    assert.equal(lowerCompiled.includes(["win", "util"].join("")), false);
    assert.equal(lowerCompiled.includes("developerdurp"), false);
    assert.equal(compiled.includes('"(?)"'), false);
    assert.equal(compiled.includes("Tweak catalog"), false);

    // Verify Select Installed Tweaks detection accuracy and stale selection clearing
    assert.equal(compiled.includes("Test-WinXRegistryEntryMatch"), true);
    assert.equal(compiled.includes("Test-WinXScriptTweakInstalled"), true);
    assert.equal(compiled.includes("WPFTweaksRightClickMenu"), true);
    assert.equal(compiled.includes("Reset-WPFCheckBoxes -doToggles $false -checkboxfilterpattern \"WPFTweak*\""), true);

    // Verify zero LocalAppData\WinXLegacyTweak footprint and portable WinXutility/{WinXengine/SaveUi, WinXicon/WinX.ico, logs} layout
    const startPs1 = fs.readFileSync(path.join(ROOT, "scripts/start.ps1"), "utf8");
    const logPs1 = fs.readFileSync(path.join(ROOT, "functions/private/Write-WinXLog.ps1"), "utf8");
    assert.equal(startPs1.includes('$saveUiDir = Join-Path $engineDir "SaveUi"'), true);
    assert.equal(startPs1.includes('$iconDir = Join-Path $winxdir "WinXicon"'), true);
    assert.equal(startPs1.includes('$logsDir = Join-Path $winxdir "logs"'), true);
    assert.equal(startPs1.includes('Join-Path $logsDir "WinX-Utility.log"'), true);
    assert.equal(logPs1.includes('Join-Path (Join-Path $state.winxdir "logs") "WinX-Utility.log"'), true);
    assert.equal(compiled.includes("LocalAppData\\WinXLegacyTweak"), false);
    assert.equal(compiled.includes("LocalAppData/WinXLegacyTweak"), false);
    assert.equal(compiled.includes("WinX-Utility.log"), true);
    assert.equal(fs.existsSync(path.join(ROOT, "dist/WinXutility/WinXengine/WinX-Utility.ps1")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "dist/WinXutility/WinXengine/SaveUi")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "dist/WinXutility/WinXicon/WinX.ico")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "dist/WinXutility/logs")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "dist/WinX.ico")), true);
    assert.equal(fs.existsSync(path.join(ROOT, "dist/WinX-Utility.ico")), false);

    // Verify bundle zip keeps WinX-Launcher.cmd outside and WinXutility/ (WinXengine + SaveUi, WinXicon/WinX.ico, logs/) beside it
    assert.equal(compiled.includes("Initialize-WinXProTweak"), true);
    assert.equal(compiled.includes("Initialize-WinXEnthusiast"), true);
    assert.equal(compiled.includes("Initialize-WinXCleaner"), true);
    assert.equal(compiled.includes("Initialize-WinXRestore"), true);
    assert.equal(compiled.includes("Import-WinXUiPreferences"), true);
    assert.equal(compiled.includes("Save-WinXUiPreferences"), true);
    assert.equal(compiled.includes("Export-WinXFullSuiteProfile"), true);
    assert.equal(compiled.includes("Import-WinXFullSuiteProfile"), true);
    assert.equal(compiled.includes("CleanBannerLogoRotate"), false);
    assert.equal(compiled.includes("CleanBannerLogoGrid"), true);
    assert.equal(fs.existsSync(path.join(ROOT, "dist/winx-cleaner-profile.json")), false);

    const zipPath = path.join(ROOT, "dist/WinX-Utility-Bundle.zip");
    assert.equal(fs.existsSync(zipPath), true);
    const zipBuf = fs.readFileSync(zipPath);
    const parsedZip = await JSZip.loadAsync(zipBuf);
    assert.ok(parsedZip.file("WinX-Launcher.cmd"), "Bundle ZIP must contain WinX-Launcher.cmd at root");
    assert.ok(parsedZip.file("README.md"), "Bundle ZIP must contain README.md at root");
    assert.ok(parsedZip.file("WinXutility/WinXengine/WinX-Utility.ps1"), "Bundle ZIP must contain WinXutility/WinXengine/WinX-Utility.ps1");
    assert.ok(parsedZip.file("WinXutility/WinXicon/WinX.ico"), "Bundle ZIP must contain WinXutility/WinXicon/WinX.ico");
    assert.ok(parsedZip.folder(/^WinXutility\/WinXengine\/SaveUi\/$/).length > 0, "Bundle ZIP must contain WinXutility/WinXengine/SaveUi/ folder");
    assert.ok(parsedZip.folder(/^WinXutility\/logs\/$/).length > 0, "Bundle ZIP must contain WinXutility/logs/ folder");
    assert.equal(parsedZip.file("WinX-Utility.ps1"), null, "Root WinX-Utility.ps1 must be placed inside WinXutility/WinXengine/");
    assert.equal(parsedZip.file("WinXutility/WinX-Utility.ps1"), null, "WinX-Utility.ps1 must be placed inside WinXutility/WinXengine/");
    assert.equal(parsedZip.file("WinXutility/WinX-Utility.ico"), null, "WinX-Utility.ico must be renamed and placed inside WinXutility/WinXicon/WinX.ico");
    assert.equal(parsedZip.file("winx-cleaner-profile.json"), null, "winx-cleaner-profile.json must be removed");
    assert.equal(parsedZip.file("WinX-Launcher.vbs"), null, "Bundle ZIP must not contain deprecated WinX-Launcher.vbs");

    const publicDir = path.resolve(ROOT, "..", "public/downloads");
    assert.equal(fs.existsSync(path.join(publicDir, "WinX-Launcher.vbs")), false);
    assert.equal(fs.existsSync(path.join(publicDir, "winx-cleaner-profile.json")), false);
    assert.equal(fs.existsSync(path.join(publicDir, "WinX-Utility.ico")), false);
    for (const fileName of [
      "WinX-Utility-Bundle.zip",
      "WinX-Utility.ps1",
      "WinX-Launcher.cmd",
      "WinX.ico",
      "README.md",
      "Compile.ps1",
    ]) {
      assert.equal(fs.existsSync(path.join(publicDir, fileName)), true, `Missing public/downloads/${fileName}`);
    }
  });

  it("enforces RunspacePool execution, manual-only restore points, and accurate modified tweak scanning", () => {
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const cleanerSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const uiElemsSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFUIElements.ps1"), "utf8");
    const currentSysSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXCurrentSystem.ps1"), "utf8");

    // ProTweak & Enthusiast & Cleaner & Toggles run via Start-WinXJob (no legacy RunspaceFactory/DispatcherTimer in Cleaner)
    assert.equal(proSrc.includes("Start-WinXJob"), true);
    assert.equal(proSrc.includes("Invoke-WPFUIThread"), true);
    assert.equal(proSrc.includes("PreseededIfeoGames"), false);
    assert.equal(enthSrc.includes("Start-WinXJob"), true);
    assert.equal(enthSrc.includes("Invoke-WPFUIThread"), true);
    assert.equal(cleanerSrc.includes("Start-WinXJob"), true);
    assert.equal(cleanerSrc.includes("RunspaceFactory"), false);
    assert.equal(cleanerSrc.includes("DispatcherTimer"), false);
    assert.equal(cleanerSrc.includes("PendingImportModuleIds"), true);
    assert.equal(cleanerSrc.includes("Apply-CleanerProfileModuleIds"), true);
    assert.equal(uiElemsSrc.includes("Start-WinXJob"), true);

    // Checkpoint-Computer ONLY exists inside manual Restore Hub worker (never in LegacyTweak, ProTweak, Enthusiast, or Cleaner)
    const tweaksJsonRaw = fs.readFileSync(path.join(ROOT, "config/tweaks.json"), "utf8");
    assert.equal(tweaksJsonRaw.includes("Checkpoint-Computer"), false);
    assert.equal(proSrc.includes("Checkpoint-Computer"), false);
    assert.equal(enthSrc.includes("Checkpoint-Computer"), false);
    assert.equal(cleanerSrc.includes("Checkpoint-Computer"), false);
    assert.equal(restoreSrc.includes("Invoke-WinXManualRestorePointWorker"), true);
    assert.equal(restoreSrc.includes("Checkpoint-Computer"), true);

    // Accurate detection helpers & regression guard against null-index on Get-ProTweakMetadata OrderedDictionary
    assert.equal(currentSysSrc.includes("WPFTweaksWindowsAI"), true);
    assert.equal(currentSysSrc.includes("Get-WinXLegacyModifiedDetails"), true);
    assert.equal(restoreSrc.includes("Get-WinXRestoreScanPayload"), true);
    assert.equal(restoreSrc.includes("$pm.Id"), false, "Get-ProTweakMetadata returns an OrderedDictionary keyed by ID, never objects with .Id");
    assert.equal(restoreSrc.includes("$proMetaById.Contains($id)"), true);
    assert.equal(restoreSrc.includes("$meta.Cat"), true);

    // Regression checks: strict text-only hover tooltips in ProTweak/Cleaner/Restore, no Consolas in ProTweak, pure cleaner (zero registry edits)
    assert.equal(proSrc.includes("Update-ProTweakRowToolTips"), true);
    assert.equal(proSrc.includes("$titleTb.ToolTip = $tip"), true);
    assert.equal(proSrc.includes("$row.ToolTip = $tip"), false);
    assert.equal(proSrc.includes("$chk.ToolTip = $tip"), false);
    assert.equal(proSrc.includes("Consolas"), false);
    assert.equal(proSrc.includes("MonoFontSize"), false);
    assert.equal(proSrc.includes("$selectedCount/$totalCount options selected"), true);
    assert.equal(proSrc.includes("'DRY-RUN'"), false);
    assert.equal(proSrc.includes("-DryRun"), false);
    assert.equal(proSrc.includes("IsDry"), false);
    assert.equal(proSrc.includes("Win11_Latency_Backup_"), false);
    assert.equal(proSrc.includes("CurrentHagsUserApplied"), true);
    assert.equal(proSrc.includes("is16Active"), true);
    assert.equal(proSrc.includes("is26Active"), true);
    assert.equal(enthSrc.includes("Update-EnthusiastRowToolTips"), true);
    assert.equal(enthSrc.includes("$titleTb.ToolTip = $tip"), true);
    assert.equal(enthSrc.includes("$row.ToolTip = $null"), true);
    assert.equal(enthSrc.includes("$chk.ToolTip = $null"), true);
    assert.equal(enthSrc.includes("Consolas"), false);
    assert.equal(enthSrc.includes("MonoFontSize"), false);
    assert.equal(enthSrc.includes("$selected/$total options selected"), true);
    assert.equal(enthSrc.includes("Invoke-EnthusiastRevertWorker"), true);
    assert.equal(restoreSrc.includes("Invoke-EnthusiastRevertWorker"), true);
    assert.equal(restoreSrc.includes("Get-EnthusiastAllStatesData"), true);
    assert.equal(restoreSrc.includes("-IsDry"), false);
    assert.equal(restoreSrc.includes("Opacity = 0.72"), true);
    assert.equal(restoreSrc.includes("Invoke-RestoreExportRegSnapshot"), true);
    assert.equal(cleanerSrc.includes("Update-CleanerRowToolTip"), true);
    assert.equal(cleanerSrc.includes("$Entry.TitleLine.ToolTip = $tip"), true);
    assert.equal(cleanerSrc.includes("$Entry.Row.ToolTip = $null"), true);
    assert.equal(cleanerSrc.includes("Set-CleanerRegistryDword"), false);
    assert.equal(cleanerSrc.includes("RunMRU"), false);
    assert.equal(cleanerSrc.includes("Rebuild-CleanerManifest"), false);
    assert.equal(restoreSrc.includes("$titleTb.ToolTip = $tipText"), true);
    assert.equal(restoreSrc.includes("$cb.ToolTip = $tipText"), false);
    assert.equal(restoreSrc.includes("$checked/$reversibleTotal reversible items selected"), true);
    const resetChkSrc = fs.readFileSync(path.join(ROOT, "functions/private/Reset-WPFCheckBoxes.ps1"), "utf8");
    assert.equal(resetChkSrc.includes('$syncEntry.Key.StartsWith("WPFTweak")'), true);
    assert.equal(restoreSrc.includes("Invoke-RestoreImportRegOrScript"), true);
    assert.equal(restoreSrc.includes("Invoke-RestoreExportRegSnapshot"), true);
    const uiStartSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXUserInterface.ps1"), "utf8");
    assert.equal(uiStartSrc.includes("Import-WinXFullSuiteProfile"), true);
    assert.equal(uiStartSrc.includes("Export-WinXFullSuiteProfile"), true);
    assert.equal(uiStartSrc.includes("Save-WinXUiPreferences"), true);
    assert.equal(uiStartSrc.includes("BitmapFrame"), true);
    const xamlSrc = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");
    assert.equal((xamlSrc.match(/ColumnDefinition Width="276"/g) || []).length >= 5, true);
  });

  it("enforces Windows 11 26H2 tweak compatibility and DNS reliability fixes", () => {
    const tweaks = JSON.parse(fs.readFileSync(path.join(ROOT, "config/tweaks.json"), "utf8"));
    const setDnsSrc = fs.readFileSync(path.join(ROOT, "functions/private/Set-WinXDNS.ps1"), "utf8");
    const invokeTweaksSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXTweaks.ps1"), "utf8");
    const runTweaksBtnSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFtweaksbutton.ps1"), "utf8");
    const currentSysSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXCurrentSystem.ps1"), "utf8");

    // DNS fixes: loopback exclusion, valid Get-NetAdapterBinding -Name, adapter isolation, built-in DoH safety, cache flush
    assert.equal(setDnsSrc.includes("InterfaceType -ne 24"), true);
    assert.equal(setDnsSrc.includes("Get-NetAdapterBinding -InterfaceIndex"), false);
    assert.equal(setDnsSrc.includes("Get-NetAdapterBinding -Name $Adapter.Name"), true);
    assert.equal(setDnsSrc.includes("AllowFallbackToUdp"), true);
    assert.equal(setDnsSrc.includes("Clear-DnsClientCache"), true);
    assert.equal(setDnsSrc.includes("$succeededCount"), true);

    // Engine & UI button fixes: service tweaks apply explicitly and DNS failure does not abort remaining tweaks
    assert.match(invokeTweaksSrc, /\[bool\]\$KeepServiceStartup\s*=\s*\$false/);
    assert.equal(runTweaksBtnSrc.includes("SelectedItem.Content"), true);
    assert.equal(runTweaksBtnSrc.includes("continuing with remaining selected tweaks"), true);

    // Detection fixes
    assert.equal(currentSysSrc.includes("# BEGIN WinX-AdobeBlock|#New Ver"), true);
    assert.equal(currentSysSrc.includes("netsh interface teredo show state"), true);

    // Per-tweak Win11 24H2-26H2 fixes
    assert.strictEqual(tweaks.WPFToggleHideSettingsHome.registry[0].Value, "<RemoveEntry>");
    assert.strictEqual(tweaks.WPFToggleHideSettingsHome.registry[0].OriginalValue, "hide:home");
    assert.strictEqual(tweaks.WPFToggleHiddenFiles.registry[0].OriginalValue, "2");
    assert.strictEqual(tweaks.WPFToggleStickyKeys.registry[0].Type, "String");
    assert.strictEqual(tweaks.WPFToggleStickyKeys.registry[0].Value, "510");
    assert.strictEqual(tweaks.WPFToggleStickyKeys.registry[0].OriginalValue, "506");
    assert.equal(
      tweaks.WPFToggleBingSearch.registry.some((r: { Name: string }) => r.Name === "DisableSearchBoxSuggestions"),
      true
    );
    assert.equal(tweaks.WPFTweaksTeredo.registry ?? null, null);
    assert.equal(tweaks.WPFTweaksDisableStoreSearch.UndoScript.join("\n").includes("/remove:d"), true);
    assert.equal(
      tweaks.WPFTweaksWindowsAI.registry.some((r: { Name: string }) => r.Name === "TurnOffWindowsCopilot"),
      true
    );
    assert.equal(
      tweaks.WPFTweaksWindowsAI.registry.some((r: { Name: string }) => r.Name === "AllowRecallEnablement"),
      true
    );
    assert.equal(
      tweaks.WPFTweaksWindowsAI.InvokeScript.join("\n").includes("DisabledWithPayloadRemoved"),
      true
    );
    assert.equal(
      tweaks.WPFTweaksDisableBGapps.registry.some((r: { Name: string }) => r.Name === "LetAppsRunInBackground"),
      true
    );
    assert.equal(
      tweaks.WPFTweaksWidget.registry.some((r: { Name: string }) => r.Name === "AllowNewsAndInterests"),
      true
    );
    const storSvc = tweaks.WPFTweaksServices.service.find((s: { Name: string }) => s.Name === "StorSvc");
    const sharedAccess = tweaks.WPFTweaksServices.service.find((s: { Name: string }) => s.Name === "SharedAccess");
    assert.strictEqual(storSvc.OriginalType, "Manual");
    assert.strictEqual(sharedAccess.OriginalType, "Manual");
  });

  it("matches Cleaner Rescan button & typography to ProTweaks and hardens detection and execution reliability", () => {
    const xamlSrc = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");
    const cleanerSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const currentSysSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXCurrentSystem.ps1"), "utf8");
    const tabContentSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXTabContent.ps1"), "utf8");
    const provAppxSrc = fs.readFileSync(path.join(ROOT, "functions/private/Remove-WinXProvisionedAPPX.ps1"), "utf8");
    const appxSrc = fs.readFileSync(path.join(ROOT, "functions/private/Remove-WinXAPPX.ps1"), "utf8");
    const runTweaksBtnSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFtweaksbutton.ps1"), "utf8");
    const tweaks = JSON.parse(fs.readFileSync(path.join(ROOT, "config/tweaks.json"), "utf8"));

    // 1. Cleaner Rescan button placement & ProTweaks header strip styling + zero Consolas/MonoFontSize in Cleaner
    const cleanerStart = xamlSrc.indexOf('Name="WPFTabCleaner"');
    const restoreStart = xamlSrc.indexOf('Name="WPFTabRestore"');
    assert.ok(cleanerStart > 0 && restoreStart > cleanerStart);
    const cleanerXaml = xamlSrc.slice(cleanerStart, restoreStart);

    assert.equal(cleanerXaml.includes('Text="SYSTEM SCAN"'), false);
    assert.equal(cleanerXaml.includes('Text="SELECTION"'), true);
    assert.equal(cleanerXaml.includes('Name="CleanTxtHeaderSubtitle"'), true);
    assert.equal(cleanerXaml.includes('Name="CleanBtnRescan"'), true);
    assert.equal(cleanerXaml.includes('Style="{StaticResource HoverButtonStyle}"'), true);
    assert.equal(cleanerXaml.includes('FontFamily="Segoe MDL2 Assets"'), true);
    assert.equal(cleanerXaml.includes('Content="&#xE72C;"'), true);
    assert.equal(cleanerXaml.includes("Consolas"), false);
    assert.equal(cleanerXaml.includes("MonoFontSize"), false);
    assert.equal(cleanerSrc.includes("Consolas"), false);
    assert.equal(cleanerSrc.includes("MonoFontSize"), false);
    assert.equal(cleanerSrc.includes("CleanTxtHeaderSubtitle"), true);
    assert.equal(cleanerSrc.includes("Get-CleanerSteamRoot"), true);

    // 2. Accurate & locale-independent auto-scan detection
    assert.equal(currentSysSrc.includes("FileSystemRights]::Write"), true);
    assert.equal(currentSysSrc.includes("Get-NetTeredoConfiguration"), true);
    assert.equal(currentSysSrc.includes("Win32_ComputerSystem"), true);
    assert.equal(currentSysSrc.includes('SettingsPageVisibility -match \'aicomponents\''), true);
    assert.equal(proSrc.includes("PowerSchemes"), true);
    assert.equal(proSrc.includes("DefaultPowerSchemes"), true);
    assert.equal(proSrc.includes("ACSettingIndex"), true);
    assert.equal(tabContentSrc.includes("Invoke-RestoreSystemScan"), false);

    // 3. Resilient tweak execution (no spurious stdout aborts or unhandled sub-step crashes)
    assert.equal(provAppxSrc.includes("-or $null -ne $removalOutput"), false);
    assert.equal(appxSrc.includes("falling back to current user"), true);
    assert.equal(runTweaksBtnSrc.includes("continuing with remaining selected tweaks"), true);
    assert.match(proSrc, /ErrorCount\s*=\s*\$errorCount/);
    assert.equal(proSrc.includes("Disable-MMAgent -MemoryCompression -PageCombining -ErrorAction Stop"), true);
    assert.equal(tweaks.WPFTweaksRazerBlock.InvokeScript.join("\n").includes("$LASTEXITCODE -ne 0"), true);
    assert.equal(tweaks.WPFTweaksTeredo.InvokeScript.join("\n").includes("$LASTEXITCODE -ne 0"), true);
    assert.equal(tweaks.WPFTweaksRemoveEdge.UndoScript.join("\n").includes("--accept-package-agreements"), true);
    assert.equal(tweaks.WPFTweaksRemoveOneDrive.UndoScript.join("\n").includes("--accept-package-agreements"), true);
    assert.equal(tweaks.WPFTweaksReservedStorage.InvokeScript.join("\n").includes("$LASTEXITCODE -ne 0"), true);
  });

  it("ships one-line run.ps1 bootstrapper, portable .ps1 + .cmd bundle with .ico icon, and Windows CI", async () => {
    const startSrc = fs.readFileSync(path.join(ROOT, "scripts/start.ps1"), "utf8");
    const mainSrc = fs.readFileSync(path.join(ROOT, "scripts/main.ps1"), "utf8");
    const runSrc = fs.readFileSync(path.join(ROOT, "scripts/run.ps1"), "utf8");
    const cleanerSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const publicRootRun = path.resolve(ROOT, "..", "public/run.ps1");
    const publicRootWin = path.resolve(ROOT, "..", "public/win");
    const publicDownloadsRun = path.resolve(ROOT, "..", "public/downloads/run.ps1");
    const publicDownloadsDir = path.resolve(ROOT, "..", "public/downloads");

    assert.equal(startSrc.includes("WINX_SOURCE_URL"), true);
    assert.equal(startSrc.includes("WINX_SKIP_SHORTCUT"), true);
    assert.equal(startSrc.includes("WINX_PORTABLE_DIR"), true);
    assert.equal(startSrc.includes("WinX Launcher.lnk"), true);
    assert.equal(startSrc.includes("IconLocation"), true);
    assert.equal(startSrc.includes("[System.IO.Path]::GetTempPath()"), true);
    assert.equal(cleanerSrc.includes("winx-cleaner-profile.json"), false);
    assert.equal(mainSrc.includes("WINX_NO_CONSOLE_HOLD"), true);
    assert.equal(mainSrc.includes("Import-WinXUiPreferences"), true);
    assert.equal(mainSrc.includes("Clear-Host"), false);
    assert.equal(mainSrc.includes("Log saved at:"), true);

    assert.equal(runSrc.includes("WINX_SOURCE_URL"), true);
    assert.equal(runSrc.includes("winx-cleaner-profile.json"), false);
    assert.equal(runSrc.includes("WindowsPowerShell\\v1.0\\powershell.exe"), true);
    assert.equal(fs.existsSync(publicRootRun), true);
    assert.equal(fs.existsSync(publicRootWin), true);
    assert.equal(fs.existsSync(publicDownloadsRun), true);
    const stampedRun = fs.readFileSync(publicRootWin, "utf8");
    assert.equal(stampedRun.includes("#{winx_base_url}"), false);
    assert.equal(stampedRun.includes("https://WinX.com"), true);

    // Verify .exe / C# launcher development has been removed cleanly while keeping WinX.ico for WinX Launcher.lnk
    assert.equal(fs.existsSync(path.join(ROOT, "launcher")), false);
    assert.equal(fs.existsSync(path.join(publicDownloadsDir, "WinX-Portable-Exe-Builder.zip")), false);
    assert.equal(fs.existsSync(path.join(publicDownloadsDir, "Build-PortableExe.ps1")), false);
    assert.equal(fs.existsSync(path.join(publicDownloadsDir, "WinX-Utility.exe")), false);

    const icoPath = path.join(ROOT, "scripts/WinX.ico");
    assert.equal(fs.existsSync(icoPath), true);
    assert.equal(fs.existsSync(path.join(ROOT, "scripts/WinX-Utility.ico")), false);
    const icoBuf = fs.readFileSync(icoPath);
    assert.equal(icoBuf.readUInt16LE(0), 0);
    assert.equal(icoBuf.readUInt16LE(2), 1);
    assert.ok(icoBuf.readUInt16LE(4) >= 4, "ICO must embed multiple icon resolutions");

    assert.equal(fs.existsSync(path.join(publicDownloadsDir, "WinX.ico")), true);
    assert.equal(fs.existsSync(path.join(publicDownloadsDir, "WinX-Utility.ico")), false);
    const publicBundleZip = await JSZip.loadAsync(
      fs.readFileSync(path.join(publicDownloadsDir, "WinX-Utility-Bundle.zip"))
    );
    assert.ok(publicBundleZip.file("WinX-Launcher.cmd"));
    assert.ok(publicBundleZip.file("README.md"));
    assert.ok(publicBundleZip.file("WinXutility/WinXengine/WinX-Utility.ps1"));
    assert.ok(publicBundleZip.file("WinXutility/WinXicon/WinX.ico"));
    assert.ok(publicBundleZip.folder(/^WinXutility\/WinXengine\/SaveUi\/$/).length > 0);
    assert.ok(publicBundleZip.folder(/^WinXutility\/logs\/$/).length > 0);
    assert.equal(publicBundleZip.file("Build-PortableExe.ps1"), null);
    assert.equal(publicBundleZip.file("launcher/WinXLauncher.csproj"), null);
    assert.equal(publicBundleZip.file("config/winx-cleaner-profile.json"), null);

    const ciPath = path.resolve(ROOT, "..", ".github/workflows/windows-ci.yml");
    assert.equal(fs.existsSync(ciPath), true);
    const ciYaml = fs.readFileSync(ciPath, "utf8");
    assert.equal(ciYaml.includes("runs-on: windows-latest"), true);
    assert.equal(ciYaml.includes("WinXLauncher.csproj"), false);
    assert.equal(ciYaml.includes("WinX-Utility.exe"), false);
    assert.equal(ciYaml.includes("Compile.ps1"), true);
    assert.equal(ciYaml.includes("action-gh-release"), true);
  });

  it("enforces self-healing embedded icon, SaveUi persistence, Full Suite Profile, WPF-owned dialogs, and Cleaner progress accuracy", () => {
    const startSrc = fs.readFileSync(path.join(ROOT, "scripts/start.ps1"), "utf8");
    const compileSrc = fs.readFileSync(path.join(ROOT, "Compile.ps1"), "utf8");
    const compiled = fs.readFileSync(path.join(ROOT, "dist/WinX-Utility.ps1"), "utf8");
    const impexSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFImpex.ps1"), "utf8");
    const nextQueueSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXNextQueuedJob.ps1"), "utf8");
    const uiStartSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXUserInterface.ps1"), "utf8");
    const cleanerSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const saveUiSrc = fs.readFileSync(path.join(ROOT, "functions/private/Save-WinXUiPreferences.ps1"), "utf8");
    const fullProfileSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXFullProfile.ps1"), "utf8");

    // 1. Embedded Base64 .ico fallback + self-healing when WinXutility\WinXicon\WinX.ico is missing
    assert.equal(compiled.includes("#{iconbase64}"), false);
    assert.equal(compileSrc.includes("#{iconbase64}"), true);
    assert.equal(startSrc.includes("WriteAllBytes($icoTargetPath"), true);
    assert.equal(uiStartSrc.includes("BitmapCacheOption]::OnLoad"), true);
    assert.equal(uiStartSrc.includes("WinXutility\\logs\\WinX-Utility.log"), true);
    assert.equal(uiStartSrc.includes("WinXutility\\WinXengine\\SaveUi\\"), true);
    assert.equal(uiStartSrc.includes("WinXutility\\WinXicon\\WinX.ico"), true);

    // 2. Portable UI Preferences (SaveUi) + Unified Full Suite Profile export/import
    assert.equal(saveUiSrc.includes("ui-preferences.json"), true);
    assert.equal(fullProfileSrc.includes('"WinX-Full-Suite"'), true);
    assert.equal(fullProfileSrc.includes("PendingImportModuleIds"), true);
    assert.equal(fullProfileSrc.includes("ShowDialog($sync.Form)"), true);

    // 3. Cancelled queued jobs restore tab UI state cleanly & all workers guarantee finally cleanup
    assert.equal(nextQueueSrc.includes("Reset-WinXCancelledJobUiState"), true);
    assert.equal(proSrc.includes("ProTweaks apply failed:"), true);
    assert.equal(enthSrc.includes("Enthusiast apply failed:"), true);
    assert.equal(restoreSrc.includes("Restore completed with an error:"), true);

    // 4. Native WPF dialogs owned by $sync.Form (no WinForms dialogs) & Cleaner $Total progress accuracy
    assert.equal(impexSrc.includes("System.Windows.Forms"), false);
    assert.equal(impexSrc.includes("Microsoft.Win32.SaveFileDialog"), true);
    assert.equal(impexSrc.includes("ShowDialog($sync.Form)"), true);
    assert.equal(restoreSrc.includes("System.Windows.Forms"), false);
    assert.equal(restoreSrc.includes("ShowDialog($sync.Form)"), true);
    assert.equal(proSrc.includes("ShowDialog($sync.Form)"), true);
    assert.equal(enthSrc.includes("ShowDialog($sync.Form)"), true);
    assert.equal(cleanerSrc.includes("ShowDialog($sync.Form)"), true);
    assert.equal(cleanerSrc.includes('"{0} / {0}" -f $sync.Cleaner.ModuleCheckboxes.Count'), false);
    assert.equal(cleanerSrc.includes('"{0} / {0}" -f $Total'), true);
    assert.equal(cleanerSrc.includes("$dismProc.ExitCode -ne 0"), true);
  });

  it("enforces deep audit fixes across tweaks.json, WPF sync, MTA clipboard, DNS, logging, and web delivery", () => {
    const tweaks = JSON.parse(fs.readFileSync(path.join(ROOT, "config/tweaks.json"), "utf8"));
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const uiStartSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXUserInterface.ps1"), "utf8");
    const uiElemsSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFUIElements.ps1"), "utf8");
    const setDnsSrc = fs.readFileSync(path.join(ROOT, "functions/private/Set-WinXDNS.ps1"), "utf8");
    const cleanerSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const logSrc = fs.readFileSync(path.join(ROOT, "functions/private/Write-WinXLog.ps1"), "utf8");
    const customDialogSrc = fs.readFileSync(path.join(ROOT, "functions/private/Show-CustomDialog.ps1"), "utf8");
    const indexHtml = fs.readFileSync(path.resolve(ROOT, "..", "index.html"), "utf8");
    const serverTs = fs.readFileSync(path.resolve(ROOT, "..", "server.ts"), "utf8");
    const appTsx = fs.readFileSync(path.resolve(ROOT, "..", "src/App.tsx"), "utf8");

    // 1. Registry correctness: Activity History disabled (0) & New Outlook migration toggle consistency
    const actFeed = tweaks.WPFTweaksActivity.registry.find((r: { Name: string }) => r.Name === "EnableActivityFeed");
    assert.strictEqual(actFeed.Value, "0");
    const outlookMig = tweaks.WPFToggleNewOutlook.registry.find((r: { Name: string }) => r.Name === "DoNewOutlookAutoMigration");
    assert.strictEqual(outlookMig.Value, "<RemoveEntry>");
    assert.strictEqual(outlookMig.DefaultState, "true");

    // 2. Restore Hub UI syncs Legacy checkboxes + DNS combobox safely under SyncRoot
    assert.equal(restoreSrc.includes("-SyncLegacySelections"), true);
    assert.equal(restoreSrc.includes("[System.Threading.Monitor]::Enter($sync.SyncRoot)"), true);
    assert.equal(restoreSrc.includes("WPFchangedns"), true);

    // 3. WPF UI & worker safety: DragMove guard, HwndSource check, popup target guard, Toggle right dock, CustomDialog Owner
    assert.equal(uiStartSrc.includes("ButtonState]::Pressed"), true);
    assert.equal(uiStartSrc.includes("$null -ne $hwndSource"), true);
    assert.equal(uiStartSrc.includes("Test-WinXPopupTargetHit"), true);
    assert.equal(uiElemsSrc.includes('DockPanel]::SetDock($checkBox, "Right")'), true);
    assert.equal(uiElemsSrc.includes("$null -ne $comboBox.SelectedItem"), true);
    assert.equal(customDialogSrc.includes("$dialog.Owner = $sync.Form"), true);

    // 4. DNS adapter count guard, Cleaner STA clipboard clearing, Log teardown sync
    assert.equal(setDnsSrc.includes("$adapterUpdated = $true"), true);
    assert.equal(cleanerSrc.includes("ApartmentState]::STA"), true);
    assert.equal(logSrc.includes("System.ObjectDisposedException"), true);
    assert.equal(logSrc.includes("[System.Threading.Monitor]::Enter($state.SyncRoot)"), true);

    // 5. Dead legacy cleanup + web metadata & script header hardening
    assert.equal(fs.existsSync(path.join(ROOT, "functions/public/Invoke-WPFundoall.ps1")), false);
    assert.equal(fs.existsSync(path.resolve(ROOT, "..", "public/assets/aistudio")), false);
    assert.equal(indexHtml.includes("Unified 5-in-1"), true);
    assert.equal(indexHtml.includes("Unified 4-in-1"), false);
    assert.equal(serverTs.includes('app.get("/win"'), true);
    assert.equal(serverTs.includes("text/plain; charset=utf-8"), true);
    assert.equal(appTsx.includes('document.execCommand("copy")'), true);
  });

  it("enforces all 6 system upgrades: JSON schemas, transaction rollback, SHA-256 verification, dry-run, pre-flight detection, and incremental caching", async () => {
    const crypto = await import("node:crypto");
    const compiled = fs.readFileSync(path.join(ROOT, "dist/WinX-Utility.ps1"), "utf8");
    const proMeta = JSON.parse(fs.readFileSync(path.join(ROOT, "config/protweaks.json"), "utf8"));
    const enthMeta = JSON.parse(fs.readFileSync(path.join(ROOT, "config/enthusiast.json"), "utf8"));
    const cleanerMeta = JSON.parse(fs.readFileSync(path.join(ROOT, "config/cleaner.json"), "utf8"));

    // 1. Centralized JSON schemas & embedded bundle configs
    assert.equal(Array.isArray(proMeta) && proMeta.length === 26, true);
    assert.equal(Array.isArray(enthMeta) && enthMeta.length === 32, true);
    assert.equal(Array.isArray(cleanerMeta) && cleanerMeta.length === 16, true);
    assert.equal(cleanerMeta.some((item: { id: string }) => item.id.startsWith("deb-")), false);
    assert.equal(compiled.includes("$sync.configs.protweaks = (@'"), true);
    assert.equal(compiled.includes("$sync.configs.enthusiast = (@'"), true);
    assert.equal(compiled.includes("$sync.configs.cleaner = (@'"), true);

    // 2. Pre-apply transaction snapshots & 1-click Rollback UI in Restore Hub
    const txSrc = fs.readFileSync(path.join(ROOT, "functions/private/WinXTransactions.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const xamlSrc = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");
    assert.equal(txSrc.includes("New-WinXTransactionSnapshot"), true);
    assert.equal(txSrc.includes("Invoke-WinXTransactionRollback"), true);
    assert.equal(restoreSrc.includes("RestoreCboTransactions"), true);
    assert.equal(restoreSrc.includes("Invoke-RestoreSelectedTransaction"), true);
    assert.equal(xamlSrc.includes('Name="RestoreCboTransactions"'), true);
    assert.equal(xamlSrc.includes('Name="RestoreBtnRollbackTx"'), true);

    const zipPath = path.join(ROOT, "dist/WinX-Utility-Bundle.zip");
    const parsedZip = await JSZip.loadAsync(fs.readFileSync(zipPath));
    assert.ok(parsedZip.folder(/^WinXutility\/backups\/$/).length > 0, "Bundle ZIP must include WinXutility/backups/ folder");

    // 3. SHA-256 self-verification manifests & signing CI hook
    const publicDownloadsDir = path.resolve(ROOT, "..", "public/downloads");
    const expectedSha = crypto
      .createHash("sha256")
      .update(fs.readFileSync(path.join(ROOT, "dist/WinX-Utility.ps1")))
      .digest("hex");
    const distShaFile = fs.readFileSync(path.join(ROOT, "dist/WinX-Utility.sha256"), "utf8").trim();
    const pubShaFile = fs.readFileSync(path.join(publicDownloadsDir, "WinX-Utility.sha256"), "utf8").trim();
    assert.equal(distShaFile.startsWith(expectedSha), true);
    assert.equal(pubShaFile.startsWith(expectedSha), true);
    const checksumManifest = JSON.parse(fs.readFileSync(path.join(publicDownloadsDir, "checksums.json"), "utf8"));
    assert.strictEqual(checksumManifest.files["WinX-Utility.ps1"], expectedSha);

    const runSrc = fs.readFileSync(path.join(ROOT, "scripts/run.ps1"), "utf8");
    assert.equal(runSrc.includes("[switch]$SkipChecksumVerify"), true);
    assert.equal(runSrc.includes("[switch]$DryRun"), true);
    assert.equal(runSrc.includes("SHA-256 verification failed"), true);

    // 4. Dry-run non-mutating guards & Windows PowerShell engine tests + CI
    const envSrc = fs.readFileSync(path.join(ROOT, "functions/private/Get-WinXEnvironmentProfile.ps1"), "utf8");
    const cacheSrc = fs.readFileSync(path.join(ROOT, "functions/private/WinXStateCache.ps1"), "utf8");
    const tipSrc = fs.readFileSync(path.join(ROOT, "functions/private/Get-WinXEntryToolTip.ps1"), "utf8");
    const setRegSrc = fs.readFileSync(path.join(ROOT, "functions/private/Set-WinXRegistry.ps1"), "utf8");
    const engineTestsSrc = fs.readFileSync(path.join(ROOT, "tests/WinX.Engine.Tests.ps1"), "utf8");
    const ciYaml = fs.readFileSync(path.resolve(ROOT, "..", ".github/workflows/windows-ci.yml"), "utf8");

    assert.equal(envSrc.includes("Get-WinXEnvironmentProfile"), true);
    assert.equal(envSrc.includes("Test-WinXSimulationMode"), true);
    assert.equal(tipSrc.includes("Get-WinXEntryEnvironmentNote"), true);
    assert.equal(cacheSrc.includes("Get-WinXCachedState"), true);
    assert.equal(cacheSrc.includes("Clear-WinXStateCache"), true);
    assert.equal(setRegSrc.includes("Test-WinXSimulationMode"), true);
    assert.equal(engineTestsSrc.includes("Assert-WinXTrue"), true);
    assert.equal(ciYaml.includes("WinX.Engine.Tests.ps1"), true);
    assert.equal(ciYaml.includes("Set-AuthenticodeSignature"), true);
    assert.equal(ciYaml.includes("WinX-Utility.sha256"), true);
  });

  it("enforces deep audit fixes: CI metadata notes, live theme sync, DryRun workers & STA, HAGS/IFEO isolation, HKCR/HKCC transactions, and UAC checksums", () => {
    const envSrc = fs.readFileSync(path.join(ROOT, "functions/private/Get-WinXEnvironmentProfile.ps1"), "utf8");
    const themeChangeSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXThemeChange.ps1"), "utf8");
    const cleanerSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const txSrc = fs.readFileSync(path.join(ROOT, "functions/private/WinXTransactions.ps1"), "utf8");
    const toggleSelSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFToggleSelections.ps1"), "utf8");
    const ultPerfSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFUltimatePerformance.ps1"), "utf8");
    const regComboSrc = fs.readFileSync(path.join(ROOT, "functions/private/Set-WinXRegistryComboState.ps1"), "utf8");
    const explorerSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXExplorerUpdate.ps1"), "utf8");
    const runSrc = fs.readFileSync(path.join(ROOT, "scripts/run.ps1"), "utf8");
    const startSrc = fs.readFileSync(path.join(ROOT, "scripts/start.ps1"), "utf8");

    // 1. Get-WinXEntryEnvironmentNote supports both -Key and -Metadata cleanly and surfaces in ProTweaks/Enthusiast tooltips
    assert.equal(envSrc.includes("$Metadata = $null"), true);
    assert.equal(envSrc.includes("Reboot Required after applying or reverting."), true);
    assert.equal(proSrc.includes("Get-WinXEntryEnvironmentNote -Metadata $meta"), true);
    assert.equal(enthSrc.includes("Get-WinXEntryEnvironmentNote -Metadata $meta"), true);

    // 2. Auto theme resolution always bypasses startup toggle cache
    assert.equal(themeChangeSrc.includes("Get-WinXToggleStatus WPFToggleDarkMode -BypassCache"), true);
    assert.equal(cleanerSrc.includes("Get-WinXToggleStatus WPFToggleDarkMode -BypassCache"), true);
    assert.equal(restoreSrc.includes("Get-WinXToggleStatus WPFToggleDarkMode -BypassCache"), true);

    // 3. DryRun preserves -STA for GUI and prevents all worker mutations
    assert.equal(runSrc.includes("if (-not $isHeadlessRun)"), true);
    assert.equal(runSrc.includes("[string]::IsNullOrWhiteSpace($ProPreset)"), true);
    assert.equal(ultPerfSrc.includes("Test-WinXSimulationMode"), true);
    assert.equal(regComboSrc.includes("Test-WinXSimulationMode"), true);
    assert.equal(explorerSrc.includes("Test-WinXSimulationMode"), true);
    assert.equal(restoreSrc.includes("would create Windows Restore Point"), true);
    assert.equal(restoreSrc.includes("would import/execute backup target"), true);
    assert.equal(proSrc.includes("skipped removing IFEO PerfOptions"), true);
    assert.equal(proSrc.includes("skipped Desktop .reg snapshot directory"), true);

    // 4. HagsUserApplied cache isolation & interactive IFEO Add/Remove panel even when #26 is active
    assert.equal(proSrc.includes("[bool]$cached.HagsUserApplied -eq [bool]$HagsUserApplied"), true);
    assert.equal(proSrc.includes("$sync.ProPnlIfeoGames.IsEnabled = $true"), true);
    assert.equal(proSrc.includes("Clear-WinXStateCache -Scopes @('ProTweaks')"), true);

    // 5. Complete HKCR/HKCC transaction paths, toggle snapshot coverage, and UAC SourceUrl SHA-256 verification
    assert.equal(txSrc.includes("Registry::HKEY_CLASSES_ROOT\\"), true);
    assert.equal(txSrc.includes("Registry::HKEY_CURRENT_CONFIG\\"), true);
    assert.equal(toggleSelSrc.includes("New-WinXLegacyTransactionSnapshot"), true);
    assert.equal(toggleSelSrc.includes("Clear-WinXStateCache -Scopes @('LegacyTweaks')"), true);
    assert.equal(runSrc.includes("WINX_SKIP_CHECKSUM_VERIFY"), true);
    assert.equal(startSrc.includes("SkipChecksumVerify"), true);
    assert.equal(startSrc.includes("SHA-256 verification failed for WinX-Utility.ps1"), true);
  });

  it("enforces v3.2 upgrade, MIT license, and isolates system/hardware specifications strictly to ProTweaks and Enthusiast tabs", () => {
    const pkg = JSON.parse(fs.readFileSync(path.resolve(ROOT, "..", "package.json"), "utf8"));
    const releaseCatalog = JSON.parse(
      fs.readFileSync(path.resolve(ROOT, "..", "src/data/releaseCatalog.json"), "utf8")
    );
    const compiled = fs.readFileSync(path.join(ROOT, "dist/WinX-Utility.ps1"), "utf8");
    const uiStartSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXUserInterface.ps1"), "utf8");
    const rootLicense = fs.readFileSync(path.resolve(ROOT, "..", "LICENSE"), "utf8");
    const tipSrc = fs.readFileSync(path.join(ROOT, "functions/private/Get-WinXEntryToolTip.ps1"), "utf8");
    const envSrc = fs.readFileSync(path.join(ROOT, "functions/private/Get-WinXEnvironmentProfile.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const appTsx = fs.readFileSync(path.resolve(ROOT, "..", "src/App.tsx"), "utf8");

    // 1. Version 3.2 alignment & MIT License
    assert.equal(pkg.version, "3.2.0");
    assert.equal(pkg.license, "MIT");
    assert.equal(releaseCatalog.version, "3.2");
    assert.equal(compiled.includes('$sync.version = "3.2"'), true);
    assert.equal(rootLicense.includes("MIT License"), true);
    assert.equal(uiStartSrc.includes("License: MIT License"), true);
    assert.equal(fs.existsSync(path.resolve(ROOT, "..", "public/downloads/WinX-Utility-Source.zip")), true);

    // 2. Tweaks tab suppresses detected specs while ProTweaks and Enthusiast show them
    assert.equal(envSrc.includes("[switch]$HideDetectedSpecs"), true);
    assert.equal(tipSrc.includes("Get-WinXEntryEnvironmentNote -Key $Key -HideDetectedSpecs"), true);
    assert.equal(proSrc.includes('$sync.ProTxtHeaderSubtitle.Text = "SPECS ['), true);
    assert.equal(enthSrc.includes('$sync.EnthTxtHeaderSubtitle.Text = "SPECS ['), true);
    assert.equal(cleanSrc.includes("CleanTxtSystemInfoStrip"), false);

    // 3. Web catalog shows spec strips exclusively in ProTweaks and Enthusiast
    assert.equal(appTsx.includes('data-testid="pro-specs-strip"'), true);
    assert.equal(appTsx.includes('data-testid="enthusiast-specs-strip"'), true);
  });

  it("implements full-suite headless CLI, isolated ProTweaks/Enthusiast live benchmarks, web profile builder, and free -SelfSign compilation", () => {
    const startSrc = fs.readFileSync(path.join(ROOT, "scripts/start.ps1"), "utf8");
    const mainSrc = fs.readFileSync(path.join(ROOT, "scripts/main.ps1"), "utf8");
    const runSrc = fs.readFileSync(path.join(ROOT, "scripts/run.ps1"), "utf8");
    const autoRunSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXAutoRun.ps1"), "utf8");
    const fullProfSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXFullProfile.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const xamlSrc = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");
    const compileSrc = fs.readFileSync(path.join(ROOT, "Compile.ps1"), "utf8");
    const appTsx = fs.readFileSync(path.resolve(ROOT, "..", "src/App.tsx"), "utf8");
    const builderTs = fs.readFileSync(path.resolve(ROOT, "..", "src/utils/profileBuilder.ts"), "utf8");

    // 1. Headless CLI params & routing across start, run, main, AutoRun, and FullProfile
    for (const paramName of ["$ProPreset", "$EnthusiastPreset", "$CleanerPreset", "$FullProfile"]) {
      assert.equal(startSrc.includes(paramName), true, `start.ps1 missing ${paramName}`);
      assert.equal(runSrc.includes(paramName), true, `run.ps1 missing ${paramName}`);
      assert.equal(mainSrc.includes(paramName), true, `main.ps1 missing ${paramName}`);
    }
    assert.equal(autoRunSrc.includes("Invoke-ProTweakHeadlessApply"), true);
    assert.equal(autoRunSrc.includes("Invoke-EnthusiastHeadlessApply"), true);
    assert.equal(autoRunSrc.includes("Invoke-CleanerHeadlessExecute"), true);
    assert.equal(fullProfSrc.includes("function Import-WinXFullSuiteProfileHeadless"), true);
    assert.equal(proSrc.includes("function Get-ProTweakPresetIds"), true);
    assert.equal(enthSrc.includes("function Get-EnthusiastPresetIds"), true);
    assert.equal(cleanSrc.includes("function Get-CleanerPresetModuleIds"), true);

    // 2. System Benchmarks completely removed across all tabs (ProTweaks, Enthusiast, Cleaner, Restore)
    assert.equal(xamlSrc.includes("ProBtnBenchmark"), false);
    assert.equal(xamlSrc.includes("EnthBtnBenchmark"), false);
    assert.equal(xamlSrc.includes("CleanBtnBenchmark"), false);
    assert.equal(xamlSrc.includes("RestoreBtnBenchmark"), false);
    assert.equal(proSrc.includes("Benchmark"), false);
    assert.equal(enthSrc.includes("Benchmark"), false);
    assert.equal(cleanSrc.includes("Benchmark"), false);
    assert.equal(restoreSrc.includes("Benchmark"), false);

    // 3. Zero local self-signed certificate creation or CurrentUser\Root trust prompts across launchers/compiler
    const cmdSrc = fs.readFileSync(path.join(ROOT, "scripts/WinX-Launcher.cmd"), "utf8");
    for (const [label, src] of [
      ["Compile.ps1", compileSrc],
      ["WinX-Launcher.cmd", cmdSrc],
      ["run.ps1", runSrc],
      ["start.ps1", startSrc],
    ]) {
      assert.equal(src.includes("New-SelfSignedCertificate"), false, `${label} must not create self-signed certificates`);
      assert.equal(src.includes("Set-AuthenticodeSignature"), false, `${label} must not run Set-AuthenticodeSignature locally`);
      assert.equal(src.includes("TrustedPublisher"), false, `${label} must not install TrustedPublisher certificates`);
      assert.equal(src.includes("X509Store"), false, `${label} must not modify Windows certificate stores`);
    }
    assert.equal(compileSrc.includes("[switch]$SelfSign"), false);

    // 4. Web Interactive Full Suite Profile Builder
    assert.equal(builderTs.includes("buildFullSuiteProfile"), true);
    assert.equal(builderTs.includes("WinX-Full-Suite"), true);
    assert.equal(appTsx.includes('data-testid="profile-builder-bar"'), true);
    assert.equal(appTsx.includes('data-testid="export-full-profile"'), true);
    assert.equal(appTsx.includes('data-testid="copy-full-profile-cli"'), true);
  });

  it("enforces Monochrome Studio alerts, live-scanned exports, Enthusiast Auto Hardware Scan, Settings font scaling, and Debloat-free Cleaner", () => {
    const showMsgSrc = fs.readFileSync(path.join(ROOT, "functions/private/Show-WinXMessage.ps1"), "utf8");
    const uiStartSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXUserInterface.ps1"), "utf8");
    const impexSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFImpex.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const fullProfSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXFullProfile.ps1"), "utf8");
    const runSrc = fs.readFileSync(path.join(ROOT, "scripts/run.ps1"), "utf8");
    const startSrc = fs.readFileSync(path.join(ROOT, "scripts/start.ps1"), "utf8");

    // 1. Monochrome Studio themed alerts (zero Windows.MessageBox in PowerShell functions)
    assert.equal(showMsgSrc.includes("Windows.MessageBox"), false);
    assert.equal(showMsgSrc.includes("MainBackgroundColor"), true);
    assert.equal(showMsgSrc.includes("$dialog.Owner = $sync.Form"), true);
    for (const psFile of walkPs1(path.join(ROOT, "functions"))) {
      const content = fs.readFileSync(psFile, "utf8");
      assert.equal(content.includes("Windows.MessageBox"), false, `${path.relative(ROOT, psFile)} must use Show-WinXMessage instead of System.Windows.MessageBox`);
    }

    // 2. Live PC detection during single-tab and Full Suite Exports (works even when logs were deleted)
    assert.equal(impexSrc.includes("-BypassToggleStatusCache"), true);
    assert.equal(impexSrc.includes("Show-WinXMessage"), true);
    assert.equal(proSrc.includes("Get-ProTweakAllStatesData -HagsUserApplied ([bool]$pt.HagsUserApplied) -ForceRefresh"), true);
    assert.equal(proSrc.includes("Show-WinXMessage"), true);
    assert.equal(enthSrc.includes("Get-EnthusiastAllStatesData -ForceRefresh"), true);
    assert.equal(enthSrc.includes("Show-WinXMessage"), true);
    assert.equal(cleanSrc.includes("Show-WinXMessage"), true);
    assert.equal(fullProfSrc.includes("Invoke-WinXCurrentSystem -CheckBox \"tweaks\" -BypassToggleStatusCache"), true);
    assert.equal(fullProfSrc.includes("Get-ProTweakAllStatesData -HagsUserApplied $hagsFlag -ForceRefresh"), true);
    assert.equal(fullProfSrc.includes("Get-EnthusiastAllStatesData -ForceRefresh"), true);
    assert.equal(fullProfSrc.includes("Show-WinXMessage"), true);

    // 3. Enthusiast Auto: Hardware Scan preset + Settings-embedded font scaling + Cleaner Debloat/Safety removal
    assert.equal(enthSrc.includes("function Get-EnthusiastHardwareScanPresetData"), true);
    assert.equal(enthSrc.includes("'auto'    { (Get-EnthusiastHardwareScanPresetData).Numbers }"), true);
    assert.match(runSrc, /ValidateSet\(["']auto["'][^)]*\)\]\s*\[string\]\$EnthusiastPreset/);
    assert.match(startSrc, /ValidateSet\(["']auto["'][^)]*\)\]\s*\[string\]\$EnthusiastPreset/);
    assert.equal(uiStartSrc.includes('"FontScaling"'), false);
    assert.equal(cleanSrc.includes("Remove-CleanerAppxList"), false);
    assert.equal(cleanSrc.includes("CleanCboSafety"), false);
    assert.equal(cleanSrc.includes("SafetySafe"), false);
    assert.equal(cleanSrc.includes("CleanBtnCatDebloat"), false);
  });

  it("enforces UAC path resolution, headless ProTweaks override checks, job area mappings, and async import race guards", () => {
    const runSrc = fs.readFileSync(path.join(ROOT, "scripts/run.ps1"), "utf8");
    const startSrc = fs.readFileSync(path.join(ROOT, "scripts/start.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const fullProfSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXFullProfile.ps1"), "utf8");
    const nextQueueSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXNextQueuedJob.ps1"), "utf8");
    const startJobSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXJob.ps1"), "utf8");
    const toggleSelSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFToggleSelections.ps1"), "utf8");

    // 1. Relative -Config and -FullProfile paths resolve before UAC elevation
    assert.equal(runSrc.includes("GetUnresolvedProviderPathFromPSPath($Config)"), true);
    assert.equal(runSrc.includes("GetUnresolvedProviderPathFromPSPath($FullProfile)"), true);
    assert.equal(startSrc.includes("GetUnresolvedProviderPathFromPSPath([string]$paramVal)"), true);

    // 2. Headless ProTweaks checks explicit Win32PrioritySeparation (#02) and HAGS (#10) overrides
    assert.equal(proSrc.includes("differs from requested $Win32Tag; applying override."), true);
    assert.equal(proSrc.includes("differs from requested HwSchMode=$expectedHagsVal; applying override."), true);

    // 3. Complete job area mappings for Preference * and RestoreTransaction
    assert.equal(nextQueueSrc.includes('"Preference *"            { return "Tweaks" }'), true);
    assert.equal(nextQueueSrc.includes('"RestoreTransaction"      { return "Restore" }'), true);
    assert.equal(startJobSrc.includes('"Preference *"            { "Tweaks" }'), true);
    assert.equal(startJobSrc.includes("RestoreDirty"), false);

    // 4. Queued toggles & async PendingImportProfile protection on ProTweaks and Enthusiast
    assert.equal(toggleSelSrc.includes('Start-WinXJob -Name "Toggles" -Description "Applying toggles" -QueueIfBusy'), true);
    assert.equal(proSrc.includes("PendingImportProfile"), true);
    assert.equal(enthSrc.includes("PendingImportProfile"), true);
    assert.equal(fullProfSrc.includes("$sync.ProTweak.PendingImportProfile"), true);
    assert.equal(fullProfSrc.includes("$sync.Enthusiast.PendingImportProfile"), true);
  });

  it("auto-hides job progress bar on completion/queue-drain and eliminates stock false positives in Enthusiast, ProTweaks, Restore, and Tweaks detection", () => {
    const stepJobSrc = fs.readFileSync(path.join(ROOT, "functions/private/Step-WinXJob.ps1"), "utf8");
    const startJobSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXJob.ps1"), "utf8");
    const nextQueueSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXNextQueuedJob.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const curSysSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXCurrentSystem.ps1"), "utf8");

    // 1. Progress bar hides automatically when a job finishes without a queued next job (and preserves taskbar -State/-Overlay)
    assert.equal(stepJobSrc.includes("if (-not $HasState -and $sync.Form -and $sync.Form.TaskbarItemInfo)"), true);
    assert.equal(startJobSrc.includes('Step-WinXJob -Hide -State "None" -Overlay "checkmark"'), true);
    assert.equal(startJobSrc.includes('Step-WinXJob -Hide -State "Paused" -Overlay "warning"'), true);
    assert.equal(startJobSrc.includes('Step-WinXJob -Hide -State "Error" -Overlay "warning"'), true);
    assert.equal(nextQueueSrc.includes("Step-WinXJob -Hide"), true);

    // 2. Enthusiast auto-scan & live state accuracy
    assert.equal(enthSrc.includes("IsOnBattery"), false);
    assert.equal(enthSrc.includes("$envProf.OnBattery"), true);
    assert.equal(enthSrc.includes("function Get-EnthusiastRscCapableAdapters"), true);
    assert.equal(enthSrc.includes("[bool]$TcpTuningUserApplied = $false"), true);
    assert.equal(enthSrc.includes("$hasSataOrAhciDisk"), true);
    assert.equal(enthSrc.includes("(Test-EnthusiastBinaryZero $ci)"), true);
    assert.equal(enthSrc.includes("(Test-EnthusiastBinaryZero $pi)"), true);

    // 3. ProTweaks auto-scan & false-positive/isolation fixes
    assert.equal(proSrc.includes("Get-WinXEnvironmentProfile -ForceRefresh"), true);
    assert.equal(proSrc.includes("$exeName.ToLowerInvariant() -in @('csrss.exe', 'dwm.exe')"), true);
    assert.equal(proSrc.includes("$pci.Category -eq 'NIC' -and $msiVal -eq 1"), false);
    assert.equal(proSrc.includes("Set-ProTweakRegDwordSafe $pci.MsiPath 'MSISupported' 0"), false);
    assert.equal(proSrc.includes("[bool]$LargeSystemCacheUserApplied = $false"), true);
    assert.equal(proSrc.includes("$fsOut -match '=\\s*(1|3)'"), false);
    assert.equal(proSrc.includes("$fsOut -match '=\\s*1\\b'"), true);
    assert.equal(proSrc.includes("HasNvmeDisk"), true);

    // 4. Restore Hub flag sync, safe manual RP cleanup, and Tweaks <RemoveEntry> phantom-match guard
    assert.equal(restoreSrc.includes("[bool]$LargeSystemCacheUserApplied = $false"), true);
    assert.equal(restoreSrc.includes("[bool]$TcpTuningUserApplied = $false"), true);
    assert.equal(restoreSrc.includes("$sync.Enthusiast.TcpTuningUserApplied = $false"), true);
    assert.match(restoreSrc, /function Invoke-RestoreCreateManualPoint[\s\S]*finally\s*\{[\s\S]*Invoke-WPFUIThread/);
    assert.equal(curSysSrc.includes("([string]$reg.Value -eq '<RemoveEntry>') -and ([string]$reg.OriginalValue -eq '<RemoveEntry>')"), true);
  });

  it("highlights active preset buttons across Tweaks/ProTweaks/Enthusiast, darkens Restore buttons, cleans category copy, and unifies tab layouts", () => {
    const xaml = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");
    const tweaks = JSON.parse(fs.readFileSync(path.join(ROOT, "config/tweaks.json"), "utf8"));
    const wpfBtnSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFButton.ps1"), "utf8");
    const wpfPresetsSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFPresets.ps1"), "utf8");
    const wpfSelSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFSelectedCheckboxesUpdate.ps1"), "utf8");
    const themeSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXThemeChange.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");

    // 1. Tweaks categories and sidebar copy cleanup (Custom Powerplan at bottom of Panel 2)
    assert.equal(tweaks.WPFAddUltPerf.category, "z__Custom Powerplan");
    assert.equal(tweaks.WPFRemoveUltPerf.category, "z__Custom Powerplan");
    const panel2Cats = Array.from(
      new Set(
        Object.values(tweaks)
          .filter((entry) => (entry as { panel?: string }).panel === "2")
          .map((entry) => String((entry as { category?: string }).category ?? ""))
      )
    ).sort();
    assert.equal(panel2Cats[panel2Cats.length - 1], "z__Custom Powerplan");
    for (const entry of Object.values(tweaks) as Array<{ category?: string }>) {
      const cat = String(entry.category ?? "");
      assert.equal(cat.includes("CAUTION"), false, `Unexpected CAUTION category: ${cat}`);
      assert.equal(cat.includes("NOT FOR LAPTOPS"), false, `Unexpected NOT FOR LAPTOPS category: ${cat}`);
    }
    assert.equal(xaml.includes("CAUTION"), false);
    assert.equal(xaml.includes('Content="Auto Hadware Scan"'), true);
    assert.equal(enthSrc.includes('Summary = "Auto Hadware Scan ['), true);

    // 2. Restore theme-aware buttons (white in Light mode, dark in Dark mode) & removed restore point description box
    const restoreStart = xaml.indexOf('Name="WPFTabRestore"');
    assert.ok(restoreStart > 0);
    const restoreXaml = xaml.slice(restoreStart);
    assert.equal(restoreXaml.includes("Restore Point Description"), false);
    assert.match(restoreXaml, /Name="RestoreBtnRestoreSelected"[^>]*Style="\{StaticResource CleanStudioBtn\}"/);
    assert.match(restoreXaml, /Name="RestoreBtnCreatePoint"[^>]*Style="\{StaticResource CleanStudioBtn\}"/);
    assert.equal(/Name="RestoreBtnRestoreSelected"[^>]*Background="#18181B"/.test(restoreXaml), false);
    assert.equal(/Name="RestoreBtnCreatePoint"[^>]*Background="#18181B"/.test(restoreXaml), false);
    assert.equal(restoreXaml.includes('Margin="22,18,22,18"'), true);

    // 3. Active preset button white highlight wiring across Tweaks, ProTweaks & Enthusiast
    assert.equal(wpfBtnSrc.includes("function Update-WinXTweaksPresetStyles"), true);
    assert.equal(wpfPresetsSrc.includes("SuppressPresetStyleReset"), true);
    assert.equal(wpfSelSrc.includes("Update-WinXTweaksPresetStyles"), true);
    assert.equal(themeSrc.includes("Update-WinXTweaksPresetStyles"), true);
    assert.equal(proSrc.includes("function Update-ProTweakPresetButtonsStyle"), true);
    assert.equal(proSrc.includes("Update-ProTweakPresetButtonsStyle"), true);
    assert.equal(enthSrc.includes("function Update-EnthusiastPresetButtonsStyle"), true);
    assert.equal(enthSrc.includes("Update-EnthusiastPresetButtonsStyle"), true);
    assert.equal(cleanSrc.includes("CleanTxtExplorerCount"), true);

    // 4. Unified Cleaner / ProTweaks / Enthusiast layout matching Tweaks + comprehensive UI & detection hardening
    const cleanStart = xaml.indexOf('Name="WPFTabCleaner"');
    const cleanXaml = xaml.slice(cleanStart, restoreStart);
    assert.equal(cleanXaml.includes('HorizontalContentAlignment="Left"'), false);
    assert.equal(cleanXaml.includes('Padding="18,13,18,11"'), true);
    assert.equal(cleanXaml.includes('Margin="22,18,22,18"'), true);

    const currentSysSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXCurrentSystem.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const getInstalledSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFGetInstalled.ps1"), "utf8");
    const impexSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFImpex.ps1"), "utf8");
    assert.equal(currentSysSrc.includes("([string]$svc.StartupType) -eq ([string]$svc.OriginalType)"), true);
    assert.equal(cleanSrc.includes("$entry.CheckBox.IsEnabled = ($enabled -and [bool]$entry.Available)"), true);
    assert.equal(restoreSrc.includes("SetResourceReference([Windows.Controls.TextBlock]::FontSizeProperty, 'FontSize')"), true);
    assert.equal(getInstalledSrc.includes('$sync.ActiveTweaksPreset = ""'), true);
    assert.equal(impexSrc.includes('$sync.ActiveTweaksPreset = ""'), true);
  });

  it("persists SaveUi theme/fontScale/activeTab/window atomically, protects WinX paths in Cleaner, and keeps UI popups/menu styles consistent", () => {
    const saveUiSrc = fs.readFileSync(path.join(ROOT, "functions/private/Save-WinXUiPreferences.ps1"), "utf8");
    const uiStartSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXUserInterface.ps1"), "utf8");
    const themeSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXThemeChange.ps1"), "utf8");
    const tabSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFTab.ps1"), "utf8");
    const fullProfSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXFullProfile.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const startSrc = fs.readFileSync(path.join(ROOT, "scripts/start.ps1"), "utf8");
    const xaml = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");

    // 1. Atomic, thread-safe, locale-safe SaveUi persistence (theme, fontScale, activeTab, window)
    assert.equal(saveUiSrc.includes("function ConvertTo-WinXInvariantDouble"), true);
    assert.equal(saveUiSrc.includes("function Sync-WinXWindowPreferencesSnapshot"), true);
    assert.equal(saveUiSrc.includes("Monitor]::Enter($sync.SaveUiLock)"), true);
    assert.equal(saveUiSrc.includes('$tempPath = "$prefsPath.tmp"'), true);
    assert.equal(saveUiSrc.includes("activeTab = $resolvedTab"), true);
    assert.equal(saveUiSrc.includes("RestoreBounds"), true);

    // 2. UI scaling (apply-only via Apply/Reset, no premature apply on drag/keyup/close), startup restore, window close flush, and popup dismissal
    assert.equal(uiStartSrc.includes("Save-WinXUiPreferences -CaptureWindow"), true);
    assert.match(uiStartSrc, /FontScalingResetButton"\]\.Add_Click\(\{[\s\S]*Invoke-WinXFontScaling -ScaleFactor 1\.0/);
    assert.equal(uiStartSrc.includes('FontScalingSlider"].Add_PreviewMouseLeftButtonUp'), false);
    assert.equal(uiStartSrc.includes('FontScalingSlider"].Add_KeyUp'), false);
    assert.match(uiStartSrc, /SettingsPopup"\]\.Add_Closed\(\{[\s\S]*?\$committedScale[\s\S]*?\}\)/);
    const closedPopupMatch = uiStartSrc.match(/\$sync\["SettingsPopup"\]\.Add_Closed\(\{([\s\S]*?)\n    \}\)/);
    assert.ok(closedPopupMatch, "SettingsPopup.Add_Closed handler must exist");
    assert.equal(closedPopupMatch[1].includes("Invoke-WinXFontScaling"), false, "Closing SettingsPopup without Apply must not apply font scaling");
    assert.equal(uiStartSrc.includes("PendingRestoreMaximized"), true);
    assert.equal(uiStartSrc.includes("function Update-WinXThemeMenuStyles"), true);
    assert.equal(uiStartSrc.includes("Add_PreviewMouseLeftButtonDown"), true);
    assert.equal(uiStartSrc.includes("[Windows.WindowState]::Normal -and"), true);

    // 3. Theme validation, first-open SaveUi, no mid-session SaveUi spam, and full profile SaveUi integration
    assert.equal(themeSrc.includes("Update-WinXThemeMenuStyles"), true);
    assert.equal(tabSrc.includes("Save-WinXUiPreferences"), false);
    assert.equal(fullProfSrc.includes("ConvertTo-WinXInvariantDouble"), true);
    assert.equal(fullProfSrc.includes("Save-WinXUiPreferences -CaptureWindow"), true);

    // 4. Cleaner excludes WinX runtime/SaveUi directories + start.ps1 preserves PortableDir & trims trailing slashes
    assert.equal(cleanSrc.includes("function Get-CleanerProtectedWinXPaths"), true);
    assert.equal(cleanSrc.includes("function Test-CleanerProtectedWinXPath"), true);
    assert.equal(startSrc.includes("PortableDir"), true);
    assert.equal(startSrc.includes(".TrimEnd('\\', '/')"), true);

    // 5. Monochrome Studio MenuItem template and dynamic SmallTextFontSize on Settings labels
    assert.equal(xaml.includes('TargetType="{x:Type MenuItem}"'), true);
    assert.equal(xaml.includes('x:Name="CheckMark"'), true);
    assert.equal(xaml.includes('Text="Small" FontSize="{DynamicResource SmallTextFontSize}"'), true);
    assert.equal(xaml.includes('Text="Large" FontSize="{DynamicResource SmallTextFontSize}"'), true);
  });

  it("excludes Cleaner from the Restore tab and applies full-audit thread-safety, theme contrast, and SaveUi fixes", () => {
    const xaml = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const uiStartSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXUserInterface.ps1"), "utf8");
    const saveUiSrc = fs.readFileSync(path.join(ROOT, "functions/private/Save-WinXUiPreferences.ps1"), "utf8");
    const getInstalledSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFGetInstalled.ps1"), "utf8");
    const toggleStatusSrc = fs.readFileSync(path.join(ROOT, "functions/private/Get-WinXToggleStatus.ps1"), "utf8");
    const syncReleaseSrc = fs.readFileSync(path.resolve(process.cwd(), "scripts/sync-release.mjs"), "utf8");

    // 1. Cleaner completely removed from Restore tab
    const restoreStart = xaml.indexOf('Name="WPFTabRestore"');
    const restoreXaml = xaml.slice(restoreStart);
    assert.equal(restoreXaml.includes("RestoreBtnFilterCleaner"), false);
    assert.equal(restoreSrc.includes("RestoreBtnFilterCleaner"), false);
    assert.equal(restoreSrc.includes("Get-CleanerReversibleStatusItems"), false);
    assert.equal(restoreSrc.includes("Invoke-CleanerModuleRestoreWorker"), false);
    assert.equal(restoreSrc.includes("'Cleaner'"), false);
    assert.equal(cleanSrc.includes("Get-CleanerReversibleStatusItems"), false);
    assert.equal(cleanSrc.includes("Invoke-CleanerModuleRestoreWorker"), false);
    assert.equal(syncReleaseSrc.includes("restore-scan-cleaner"), false);

    // 2. Full-audit fixes: top-level theme menu style helper + readable Light highlight, SettingsPopup.Closed commit, SyncRoot lock, Synchronized ToggleStatusCache
    assert.match(uiStartSrc, /^function Update-WinXThemeMenuStyles \{/m);
    assert.equal(uiStartSrc.includes('"ButtonBackgroundMouseoverColor"'), true);
    assert.equal(uiStartSrc.includes('SettingsPopup"].Add_Closed('), true);
    assert.equal(uiStartSrc.includes("Monitor]::Enter($sync.SyncRoot)"), true);
    assert.equal(getInstalledSrc.includes("Monitor]::Enter($sync.SyncRoot)"), true);
    assert.equal(toggleStatusSrc.includes("[hashtable]::Synchronized(@{})"), true);
    assert.equal(saveUiSrc.includes("($sync.Form -and $sync.Form.IsLoaded)"), true);
  });

  it("enforces clickable Theme & Settings popups, removes RescanMenuItem, saves UI only on first launch or diff, and prevents tab-switch rescans", () => {
    const xaml = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");
    const uiStartSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXUserInterface.ps1"), "utf8");
    const tabSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFTab.ps1"), "utf8");
    const saveUiSrc = fs.readFileSync(path.join(ROOT, "functions/private/Save-WinXUiPreferences.ps1"), "utf8");
    const tabContentSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXTabContent.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const cacheSrc = fs.readFileSync(path.join(ROOT, "functions/private/WinXStateCache.ps1"), "utf8");

    // 1. Settings & Theme popup clicks preserved across PopupRoot visual/logical tree boundary
    assert.equal(uiStartSrc.includes("function Test-WinXPopupTargetHit"), true);
    assert.equal(uiStartSrc.includes('$sync["ThemePopup"].Child'), true);
    assert.equal(uiStartSrc.includes('$sync["SettingsPopup"].Child'), true);
    assert.equal(uiStartSrc.includes("[System.Windows.LogicalTreeHelper]::GetParent($cur)"), true);
    assert.match(uiStartSrc, /Add_MouseLeftButtonDown\(\{[\s\S]*Test-WinXPopupTargetHit[\s\S]*DragMove\(\)/);

    // 2. Rescan option removed cleanly from Settings popup
    assert.equal(xaml.includes("RescanMenuItem"), false);
    assert.equal(uiStartSrc.includes("RescanMenuItem"), false);

    // 3. Initial SaveUi on first launch + no mid-session repeated saves + disk diff guard
    assert.equal(uiStartSrc.includes("Get-WinXUiPreferencesPath"), true);
    assert.equal(uiStartSrc.includes("-not (Test-Path -LiteralPath $initialPrefsPath -PathType Leaf)"), true);
    assert.equal(tabSrc.includes("Save-WinXUiPreferences"), false);
    assert.match(uiStartSrc, /DarkThemeMenuItem"\]\.Add_Click\(\{[\s\S]*Invoke-WinXThemeChange -theme "Dark"\s*\}\)/);
    assert.match(uiStartSrc, /FontScalingApplyButton"\]\.Add_Click\(\{[\s\S]*Invoke-WinXFontScaling -ScaleFactor \$scaleFactor -SkipSave/);
    assert.equal(saveUiSrc.includes("if ($sameTheme -and $sameScale -and $sameTab -and $sameWindow)"), true);

    // 4. Zero tab-switch rescans once any tab has been initialized
    assert.equal(tabContentSrc.includes("RestoreDirty"), false);
    assert.equal(cacheSrc.includes("RestoreDirty"), false);
    assert.match(restoreSrc, /if \(\$sync\.Restore\) \{\s*Update-RestoreFilterButtonStyles\s*return\s*\}/);

    // 5. All interactive controls in Theme/Settings popups and workspace action buttons are wired
    const wpfBtnSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFButton.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const combinedHandlers = [uiStartSrc, wpfBtnSrc, proSrc, enthSrc, cleanSrc, restoreSrc].join("\n");
    for (const controlName of [
      "ThemeButton",
      "AutoThemeMenuItem",
      "DarkThemeMenuItem",
      "LightThemeMenuItem",
      "SettingsButton",
      "ImportFullProfileMenuItem",
      "ExportFullProfileMenuItem",
      "FontScalingSlider",
      "FontScalingResetButton",
      "FontScalingApplyButton",
      "AboutMenuItem",
      "WPFTweaksbutton",
      "ProBtnApplySelected",
      "EnthBtnApplySelected",
      "CleanBtnRun",
      "RestoreBtnRestoreSelected",
      "RestoreBtnScan",
    ]) {
      assert.equal(combinedHandlers.includes(controlName), true, `Missing handler binding for ${controlName}`);
    }
    assert.equal(xaml.includes("ImportMenuItem"), false);
    assert.equal(xaml.includes("ExportMenuItem"), false);
    assert.equal(uiStartSrc.includes("ImportMenuItem"), false);
    assert.equal(uiStartSrc.includes("ExportMenuItem"), false);
    assert.match(xaml, /<Popup Name="JobQueuePopup"[\s\S]*?AllowsTransparency="True"/);
    assert.match(xaml, /<Popup Name="ThemePopup"[\s\S]*?AllowsTransparency="True"/);
    assert.match(xaml, /<Popup Name="SettingsPopup"[\s\S]*?AllowsTransparency="True"/);
    assert.equal(xaml.includes('TargetType="{x:Type Separator}"'), true);
  });

  it("runs 6-stage startup scan with percentage readout, keeps Cleaner preset manual, removes System Benchmark, and runs hidden WinX-Launcher.cmd", () => {
    const xaml = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");
    const startupScanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXStartupScan.ps1"), "utf8");
    const stepJobSrc = fs.readFileSync(path.join(ROOT, "functions/private/Step-WinXJob.ps1"), "utf8");
    const tabSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFTab.ps1"), "utf8");
    const tabContentSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXTabContent.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const uiStartSrc = fs.readFileSync(path.join(ROOT, "functions/private/Start-WinXUserInterface.ps1"), "utf8");
    const saveUiSrc = fs.readFileSync(path.join(ROOT, "functions/private/Save-WinXUiPreferences.ps1"), "utf8");
    const cmdSrc = fs.readFileSync(path.join(ROOT, "scripts/WinX-Launcher.cmd"), "utf8");

    // 1. Full-window startup loading overlay with enlarged WinX logo, headline, step text, live % percentage, and smooth progress bar
    assert.equal(xaml.includes('Name="StartupScanOverlay"'), true);
    assert.equal(xaml.includes('Name="StartupScanLogoHost"'), true);
    assert.equal(xaml.includes('Text="Waiting for Scans Compatibility"'), true);
    assert.equal(xaml.includes('Name="StartupScanStepText"'), true);
    assert.equal(xaml.includes('Name="StartupScanPercentText"'), true);
    assert.equal(xaml.includes('Name="StartupScanProgress"'), true);
    assert.equal(uiStartSrc.includes('Invoke-WinXAssets -Type "logo" -Size 76'), true);
    assert.equal(stepJobSrc.includes("StartupScanOverlay.Visibility"), true);
    assert.equal(startupScanSrc.includes('StartupScanPercentText'), true);

    // 2. Strictly sequential 6-stage scan order: Hardware -> Tweak -> ProTweak -> Enthusiast -> Cleaner -> Restore + smooth blend-out animation
    const iHw = startupScanSrc.indexOf('-StepLabel "Hardware"');
    const iTwk = startupScanSrc.indexOf('-StepLabel "Tweak"');
    const iPro = startupScanSrc.indexOf('-StepLabel "ProTweak"');
    const iEnth = startupScanSrc.indexOf('-StepLabel "Enthusiast"');
    const iClean = startupScanSrc.indexOf('-StepLabel "Cleaner"');
    const iRestore = startupScanSrc.indexOf('-StepLabel "Restore"');
    assert.ok(iHw > 0 && iTwk > iHw && iPro > iTwk && iEnth > iPro && iClean > iEnth && iRestore > iClean, "Startup stages must execute strictly sequentially through Restore");
    assert.equal(startupScanSrc.includes("DoubleAnimation"), true);
    assert.equal(startupScanSrc.includes("Complete-WinXStartupScanOverlay"), true);
    assert.equal(uiStartSrc.includes("Start-WinXStartupCompatibilityScan"), true);

    // 3. SkipAutoScan support across all scanned tabs including Restore avoids duplicate per-tab scan queues
    assert.equal(tabSrc.includes("[switch]$SkipAutoScan"), true);
    assert.equal(tabContentSrc.includes("-SkipAutoScan:$SkipAutoScan"), true);
    assert.equal(proSrc.includes("param([switch]$SkipAutoScan)"), true);
    assert.equal(enthSrc.includes("param([switch]$SkipAutoScan)"), true);
    assert.equal(cleanSrc.includes("param([switch]$SkipAutoScan)"), true);
    assert.equal(restoreSrc.includes("param([switch]$SkipAutoScan)"), true);

    // 4. Cleaner presets remain unselected by default until user manually activates one
    assert.equal(cleanSrc.includes("ActivePresetId          = ''"), true);
    assert.equal(cleanSrc.includes("$cb.IsChecked = $false"), true);
    assert.equal(cleanSrc.includes("CleanBtnPresetSafe.Add_Click({ Select-CleanerPresetById 'safe-daily'"), true);
    assert.equal(cleanSrc.includes("Load-CleanerProfileJson -JsonPath $AutoLoadProfilePath\r\n                        } elseif (-not $PreserveSelection) {\r\n                            Select-CleanerPresetById"), false);
    assert.equal(cleanSrc.includes("Load-CleanerProfileJson -JsonPath $AutoLoadProfilePath\n                        } elseif (-not $PreserveSelection) {\n                            Select-CleanerPresetById"), false);
    assert.equal(startupScanSrc.includes("Select-CleanerPresetById 'safe-daily'"), false);

    // 5. SaveUi stores strictly UI keys and clears session tweak/protweak/enthusiast/cleaner state on Exit
    assert.equal(saveUiSrc.includes('$allowedUiKeys = @("schema", "version", "updatedAt", "theme", "fontScale", "activeTab", "window")'), true);
    assert.equal(saveUiSrc.includes("function Clear-WinXSessionConfigOnExit"), true);
    assert.equal(uiStartSrc.includes("Clear-WinXSessionConfigOnExit"), true);

    // 6. GUI-subsystem wscript.exe SW_HIDE setup compiles WinX Launcher.exe locally via .NET csc.exe with embedded WinX.ico, self-deletes WinX-Launcher.cmd, and flushes Explorer icon cache
    assert.equal(cmdSrc.includes("wscript.exe"), true);
    assert.equal(cmdSrc.includes("sh.Run sh.ExpandEnvironmentStrings"), true);
    assert.equal(cmdSrc.includes(", 0, False"), true);
    assert.equal(cmdSrc.includes("WINX_SELF_CMD=%~f0"), true);
    assert.equal(cmdSrc.includes("WINX_CS_SRC="), true);
    assert.equal(cmdSrc.includes("WINX_BOOT_PRE="), true);
    assert.equal(cmdSrc.includes("New-WinXDibIco"), true);
    assert.equal(cmdSrc.includes("WinX-Launcher.log"), true);
    assert.equal(cmdSrc.includes("WinX Launcher.exe"), true);
    assert.equal(cmdSrc.includes("/target:winexe"), true);
    assert.equal(cmdSrc.includes("/win32icon:"), true);
    assert.equal(cmdSrc.includes("Remove-Item -LiteralPath $selfCmd -Force"), true);
    assert.equal(cmdSrc.includes("WinXShellNotify"), true);
    assert.equal(cmdSrc.includes("SHChangeNotify(0x00002000,0x1005"), true);
    assert.equal(cmdSrc.includes("SHChangeNotify(0x00001000,0x1005"), true);
    assert.equal(cmdSrc.includes("SHChangeNotify(0x08000000"), true);
    assert.equal(cmdSrc.includes("IconBase64"), true);
    assert.equal(cmdSrc.includes("exit /b 0"), true);
    for (const cmdLine of cmdSrc.split(/\r?\n/)) {
      assert.ok(cmdLine.length < 7000, `WinX-Launcher.cmd line exceeds safe cmd.exe limit (${cmdLine.length} chars)`);
    }

    const startSrc = fs.readFileSync(path.join(ROOT, "scripts/start.ps1"), "utf8");
    assert.equal(startSrc.includes("WinXShellNotify"), true);
    assert.equal(startSrc.includes("0x1005"), true);
    assert.equal(startSrc.includes("WinX Launcher.exe"), true);
    assert.equal(startSrc.includes("staleLnk"), true);

    // 7. Verify WinX.ico encodes <256px frames as uncompressed 32-bit DIBs and 256px as PNG across scripts/dist/public
    for (const icoRel of [
      path.join(ROOT, "scripts/WinX.ico"),
      path.join(ROOT, "dist/WinX.ico"),
      path.join(ROOT, "dist/WinXutility/WinXicon/WinX.ico"),
      path.resolve(ROOT, "..", "public/downloads/WinX.ico"),
    ]) {
      const buf = fs.readFileSync(icoRel);
      assert.equal(buf.readUInt16LE(0), 0, `${icoRel} invalid reserved header`);
      assert.equal(buf.readUInt16LE(2), 1, `${icoRel} must be ICO type=1`);
      const count = buf.readUInt16LE(4);
      assert.equal(count, 6, `${icoRel} must contain 6 icon sizes`);
      const dims: number[] = [];
      for (let i = 0; i < count; i++) {
        const entryOff = 6 + i * 16;
        const w = buf[entryOff] === 0 ? 256 : buf[entryOff];
        const h = buf[entryOff + 1] === 0 ? 256 : buf[entryOff + 1];
        const sz = buf.readUInt32LE(entryOff + 8);
        const off = buf.readUInt32LE(entryOff + 12);
        assert.equal(w, h, `${icoRel} entry ${i} must be square`);
        dims.push(w);
        if (w < 256) {
          assert.notEqual(buf.subarray(off, off + 4).toString("latin1"), "\x89PNG", `${icoRel} ${w}px must be BMP DIB, not PNG`);
          assert.equal(buf.readUInt32LE(off), 40, `${icoRel} ${w}px must start with 40-byte BITMAPINFOHEADER`);
          assert.equal(buf.readInt32LE(off + 4), w, `${icoRel} ${w}px DIB width mismatch`);
          assert.equal(buf.readInt32LE(off + 8), w * 2, `${icoRel} ${w}px DIB height must equal 2*dim`);
          assert.equal(buf.readUInt16LE(off + 14), 32, `${icoRel} ${w}px DIB must be 32bpp`);
          const expectedAndStride = Math.ceil(w / 32) * 4;
          assert.equal(sz, 40 + w * w * 4 + expectedAndStride * w, `${icoRel} ${w}px DIB byte size mismatch`);
        } else {
          assert.equal(buf.subarray(off, off + 4).toString("latin1"), "\x89PNG", `${icoRel} 256px must be PNG`);
        }
      }
      assert.deepEqual(dims, [16, 24, 32, 48, 64, 256], `${icoRel} dimensions mismatch`);
    }
  });

  it("disables and dims Run/Apply primary action buttons to Opacity 0.42 across Tweaks, ProTweaks, Enthusiast, and Cleaner when 0 options are selected", () => {
    const xaml = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");
    const selSummarySrc = fs.readFileSync(path.join(ROOT, "functions/private/Update-WinXSelectionSummary.ps1"), "utf8");
    const uiElemsSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFUIElements.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");

    // Disabled trigger opacity 0.42 exists on default Button, ProStudioButton (ProPrimaryButton), and CleanStudioBtn
    const opacityMatches = xaml.match(/<Trigger Property="IsEnabled" Value="False">\s*<Setter[^>]*Property="Opacity" Value="0\.42"\/>/g) || [];
    assert.ok(opacityMatches.length >= 3, "Expected IsEnabled=False Opacity=0.42 triggers across studio button templates");

    // All 4 primary action buttons start disabled in XAML until selections exist
    assert.match(xaml, /<Button Name="WPFTweaksbutton"[\s\S]*?IsEnabled="False"/);
    assert.match(xaml, /<Button Name="ProBtnApplySelected"[\s\S]*?IsEnabled="False"/);
    assert.match(xaml, /<Button Name="EnthBtnApplySelected"[\s\S]*?IsEnabled="False"/);
    assert.match(xaml, /<Button Name="CleanBtnRun"[\s\S]*?IsEnabled="False"/);

    // Selection summary & busy state updates preserve empty-selection gating
    assert.equal(selSummarySrc.includes("$sync.WPFTweaksbutton.IsEnabled = ($count -gt 0) -or $hasDnsSelection"), true);
    assert.equal(uiElemsSrc.includes('[string]$this.Name -eq "WPFchangedns"'), true);

    assert.equal(proSrc.includes("$sync.ProBtnApplySelected.IsEnabled = ($selectedCount -gt 0) -and (-not [bool]$pt.IsBusy)"), true);
    assert.equal(proSrc.includes("'ProBtnApplySelected', 'ProBtnOpenRestoreTab'"), false);

    assert.equal(enthSrc.includes("$sync.EnthBtnApplySelected.IsEnabled = ($selected -gt 0) -and (-not [bool]$en.IsBusy)"), true);
    assert.equal(enthSrc.includes("'EnthBtnApplySelected',\n"), false);
    assert.equal(enthSrc.includes("'EnthBtnApplySelected',\r\n"), false);

    assert.equal(cleanSrc.includes("$sync.CleanBtnRun.IsEnabled = ($checkedCount -gt 0) -and (-not $cl.IsExecuting)"), true);
  });

  it("launches classic PowerShell via conhost.exe and ships pure black background WinX.ico", () => {
    const cmdSrc = fs.readFileSync(path.join(ROOT, "scripts/WinX-Launcher.cmd"), "utf8");
    const startSrc = fs.readFileSync(path.join(ROOT, "scripts/start.ps1"), "utf8");

    // 1. Classic conhost.exe routing in WinX Launcher.exe, WinX-Launcher.cmd, and start.ps1 GUI paths
    assert.equal(cmdSrc.includes("System32\\\\conhost.exe"), true);
    assert.equal(cmdSrc.includes("System32\\conhost.exe"), true);
    assert.equal(cmdSrc.includes("ProcessWindowStyle.Normal"), true);
    assert.equal(startSrc.includes("System32\\conhost.exe"), true);

    // 2. Verify WinX.ico 32x32 & 64x64 DIBs use pure black (0,0,0,255) background, not dark blue
    for (const icoRel of [
      path.join(ROOT, "scripts/WinX.ico"),
      path.join(ROOT, "dist/WinX.ico"),
      path.join(ROOT, "dist/WinXutility/WinXicon/WinX.ico"),
      path.resolve(ROOT, "..", "public/downloads/WinX.ico"),
    ]) {
      const buf = fs.readFileSync(icoRel);
      const count = buf.readUInt16LE(4);
      let checked64 = false;
      for (let i = 0; i < count; i++) {
        const entryOff = 6 + i * 16;
        const w = buf[entryOff] === 0 ? 256 : buf[entryOff];
        const off = buf.readUInt32LE(entryOff + 12);
        if (w === 64) {
          checked64 = true;
          // Sample interior background pixel at (x=12, y=32) in bottom-up BGRA DIB
          const pxOff = off + 40 + (32 * 64 + 12) * 4;
          const b = buf[pxOff];
          const g = buf[pxOff + 1];
          const r = buf[pxOff + 2];
          const a = buf[pxOff + 3];
          assert.equal(a, 255, `${icoRel} 64px background alpha must be 255`);
          assert.equal(r, 0, `${icoRel} 64px background R must be 0 (pure black), got ${r}`);
          assert.equal(g, 0, `${icoRel} 64px background G must be 0 (pure black), got ${g}`);
          assert.equal(b, 0, `${icoRel} 64px background B must be 0 (pure black), got ${b}`);
        }
      }
      assert.equal(checked64, true, `${icoRel} missing 64x64 entry`);
    }
  });

  it("enforces universal hardware/OS/powercfg compatibility detection, row dimming, inline badges, and OEM powercfg warning handling across all tabs", () => {
    const envSrc = fs.readFileSync(path.join(ROOT, "functions/private/Get-WinXEnvironmentProfile.ps1"), "utf8");
    const uiElemsSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFUIElements.ps1"), "utf8");
    const tweaksBtnSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFtweaksbutton.ps1"), "utf8");
    const toggleSelSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFToggleSelections.ps1"), "utf8");
    const updateSelSrc = fs.readFileSync(path.join(ROOT, "functions/private/Update-WinXSelections.ps1"), "utf8");
    const resetCbSrc = fs.readFileSync(path.join(ROOT, "functions/private/Reset-WPFCheckBoxes.ps1"), "utf8");
    const curSysSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXCurrentSystem.ps1"), "utf8");
    const scanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXStartupScan.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const xaml = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");

    // 1. Environment & powercfg ACPI capability helpers
    for (const fn of [
      "function Get-WinXActivePowerSchemeGuid",
      "function Get-WinXPowerCapabilities",
      "function Test-WinXPowerSettingSupport",
      "function Get-WinXTweakCompatibility",
      "function Get-WinXAllTweaksCompatibilityMap",
    ]) {
      assert.equal(envSrc.includes(fn), true, `Missing ${fn}`);
    }
    assert.equal(envSrc.includes("[Alias('DesiredIndex')]"), true);
    assert.equal(envSrc.includes("ee12f906-d277-404b-b6da-e5fa1a576df5"), true);
    assert.equal(envSrc.includes("[NO S0 ASPM]"), true);
    assert.equal(envSrc.includes("[WIN11 ONLY]"), true);
    assert.equal(envSrc.includes("[NO BATTERY]"), true);
    assert.equal(envSrc.includes("[NO S0 STANDBY]"), true);
    assert.equal(envSrc.includes("[NO HIBERNATE]"), true);

    // 2. OEM powercfg /setacvalueindex firmware rejections log as [WARN] instead of fatal [ERROR]
    assert.equal(proSrc.includes("[switch]$WarnOnError"), true);
    assert.match(proSrc, /Invoke-ProTweakExternalToolSafe\s+'powercfg\.exe'[^\n]+-WarnOnError/);
    assert.match(enthSrc, /Invoke-ProTweakExternalToolSafe\s+'powercfg\.exe'\s+@\('\/setacvalueindex'[^\n]+-WarnOnError/);

    // 3. Universal dimming (Opacity = 0.48), checkbox disabling, badges, and selection filtering
    assert.equal(uiElemsSrc.includes("function Apply-WinXTweaksCompatibilityToUi"), true);
    assert.equal(uiElemsSrc.includes(".Opacity = 0.48"), true);
    assert.equal(proSrc.includes(".Opacity = 0.48"), true);
    assert.equal(enthSrc.includes("elseif (-not $isSupported) { 0.48 }"), true);
    assert.equal(cleanSrc.includes("$entry.Row.Opacity = 0.48"), true);
    assert.equal(cleanSrc.includes("$entry.CompatBadge.Text"), true);
    assert.equal(scanSrc.includes("Apply-WinXTweaksCompatibilityToUi -ForceRefresh"), true);
    assert.equal(tweaksBtnSrc.includes("Get-WinXTweakCompatibility"), true);
    assert.equal(toggleSelSrc.includes("Get-WinXTweakCompatibility"), true);
    assert.equal(updateSelSrc.includes("Get-WinXTweakCompatibility"), true);
    assert.equal(resetCbSrc.includes("Get-WinXTweakCompatibility"), true);
    assert.equal(curSysSrc.includes("Get-WinXTweakCompatibility"), true);
    assert.equal(restoreSrc.includes("$proSnapshot.Supported.ContainsKey($id)"), true);
    assert.equal(restoreSrc.includes("$enthSnapshot.Supported.ContainsKey($id)"), true);
    assert.equal(xaml.includes('Name="CleanChkHideUnavailable"'), true);
    assert.equal(cleanSrc.includes("Get-CleanerFirefoxProfileRoots"), true);
    assert.equal(cleanSrc.includes("Get-CleanerSpotifyStorageDirs"), true);
  });

  it("unifies GPU VRAM/Optimus/MUX detection, syncs ProTweaks HAGS=1 (Off) vs 2 (On), and fixes disabled/popup UI styling", () => {
    const envSrc = fs.readFileSync(path.join(ROOT, "functions/private/Get-WinXEnvironmentProfile.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const xaml = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");

    // 1. Single source of truth GPU & Optimus/MUX detection in Get-WinXEnvironmentProfile
    assert.equal(envSrc.includes("function Get-WinXGpuEnvironmentInfo"), true);
    assert.equal(envSrc.includes("Sort-Object VramBytes -Descending"), true);
    assert.equal(envSrc.includes("VEN_[0-9A-F]{4}&DEV_[0-9A-F]{4}"), true);
    assert.equal(envSrc.includes("WmiMonitorConnectionParams"), true);
    assert.equal(envSrc.includes("Hybrid (Optimus)"), true);
    assert.equal(envSrc.includes("MUX Switch (dGPU Direct)"), true);
    assert.equal(envSrc.includes("RecHags"), true);
    assert.equal(envSrc.includes("HagsMode"), true);

    // 2. ProTweaks HAGS=1 (Off) vs HAGS=2 (On) live readout, radio sync, and PCI/NVMe guards
    assert.equal(proSrc.includes("'[ACTIVE: HAGS=1 (Off)]'"), true);
    assert.equal(proSrc.includes("'[ACTIVE: HAGS=2 (On)]'"), true);
    assert.equal(proSrc.includes("LiveHagsVal"), true);
    assert.equal(proSrc.includes("ProBtnRescanPci.IsEnabled = ((-not $IsActive) -and (-not [bool]$pt.IsBusy))"), true);
    assert.equal(proSrc.includes("DetectedHasNvmeDisk"), true);
    assert.equal(proSrc.includes("Hybrid (Optimus)"), true);

    // 3. Cross-tab sync: Enthusiast, Cleaner, and Restore surface accurate guidance & clean titles
    assert.equal(enthSrc.includes("GpuSpec"), true);
    assert.equal(enthSrc.includes("$isMuxSwitch -and $canPcieAspm"), true);
    assert.equal(enthSrc.includes("[GPU Topology]"), true);
    assert.equal(cleanSrc.includes("AMD\\OglCache"), true);
    assert.equal(cleanSrc.includes("AUTO-DETECT: $availCount/"), true);
    assert.equal(cleanSrc.includes("$privTag"), false);
    assert.equal(cleanSrc.includes("$gpuTag"), false);
    assert.equal(restoreSrc.includes("(Disabled / HAGS Off)"), true);
    assert.equal(restoreSrc.includes("2 = Enabled/On; clears 1 = Disabled override"), true);

    // 4. XAML UI fixes: disabled triggers, popup foreground inheritance, HAGS copy, titles, and ProStudioListBoxItem wrapping
    assert.equal(xaml.includes('<Trigger Property="IsEnabled" Value="False">\r\n                                <Setter TargetName="Border" Property="Opacity" Value="0.45"/>') || xaml.includes('<Trigger Property="IsEnabled" Value="False">\n                                <Setter TargetName="Border" Property="Opacity" Value="0.45"/>'), true);
    assert.equal(xaml.includes('TargetName="TextBoxBorder" Property="Opacity" Value="0.48"'), true);
    assert.equal((xaml.match(/TextElement\.Foreground="\{DynamicResource MainForegroundColor\}"/g) || []).length >= 3, true);
    assert.equal(xaml.includes('Content="1 - Disabled (HAGS Off, &lt;8GB / iGPU)"'), true);
    assert.equal(xaml.includes('Content="2 - Enabled (HAGS On, 8GB+ VRAM)"'), true);
    assert.equal(xaml.includes('Text="Enthusiast Safe Optimizations"'), true);
    assert.equal(xaml.includes('Enthusiast Safe Optimizations (32)'), false);
    assert.equal(xaml.includes('Text="Cleaner Optimizations"'), true);
    assert.equal(xaml.includes('Cleaner Modules (16)'), false);
    assert.equal(xaml.includes('x:Key="ProStudioListBoxItem"'), true);
    assert.equal(xaml.includes('TextWrapping="Wrap"'), true);

    // 5. PnP CIM queries replace noisy Get-PnpDevice warnings & mutable List[int] preset avoids fixed-size Remove crashes
    assert.equal(envSrc.includes('Win32_PnPEntity'), true);
    assert.equal(proSrc.includes('Win32_PnPEntity'), true);
    assert.equal(proSrc.includes('Get-PnpDevice fallback active'), false);
    assert.equal(proSrc.includes('$list.AddRange([int[]]'), true);
  });

  it("caches Enthusiast hardware presets, unifies Cleaner tab UI sizing/defaults, and hardens Restore active-tweak accuracy", () => {
    const xaml = fs.readFileSync(path.join(ROOT, "xaml/inputXML.xaml"), "utf8");
    const enthSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXEnthusiast.ps1"), "utf8");
    const cleanSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXCleaner.ps1"), "utf8");
    const proSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXProTweak.ps1"), "utf8");
    const restoreSrc = fs.readFileSync(path.join(ROOT, "functions/private/Initialize-WinXRestore.ps1"), "utf8");
    const cacheSrc = fs.readFileSync(path.join(ROOT, "functions/private/WinXStateCache.ps1"), "utf8");
    const envSrc = fs.readFileSync(path.join(ROOT, "functions/private/Get-WinXEnvironmentProfile.ps1"), "utf8");
    const curSysSrc = fs.readFileSync(path.join(ROOT, "functions/private/Invoke-WinXCurrentSystem.ps1"), "utf8");
    const txSrc = fs.readFileSync(path.join(ROOT, "functions/private/WinXTransactions.ps1"), "utf8");
    const tweaksBtnSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFtweaksbutton.ps1"), "utf8");
    const toggleSelSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFToggleSelections.ps1"), "utf8");
    const uiElemsSrc = fs.readFileSync(path.join(ROOT, "functions/public/Invoke-WPFUIElements.ps1"), "utf8");

    // 1. Enthusiast Auto Hardware Scan uses cached startup preset without triggering redundant background rescan
    assert.equal(enthSrc.includes("EnthusiastHardwarePreset"), true);
    assert.equal(enthSrc.includes("Get-WinXCachedState -Scope 'EnthusiastHardwarePreset'"), true);
    assert.equal(enthSrc.includes("Enth12TcpTuning"), true);

    // 2. Cleaner UI sizing parity across ProTweaks, Enthusiast, and Restore + default checked Hide Unavailable Options
    assert.equal(xaml.includes('Name="CleanChkHideUnavailable" Grid.Column="1" Style="{StaticResource CleanStudioCheck}" Content="Hide Unavailable Options" IsChecked="True"'), true);
    assert.equal(cleanSrc.includes("$sync.CleanChkHideUnavailable.IsChecked = $true"), true);
    assert.equal(xaml.includes('<Button Name="ProBtnCatAll" Content="All (26)" Style="{StaticResource CleanSegTabBtn}"'), true);
    assert.equal(xaml.includes('<Button Name="EnthBtnCatAll" Content="All (32)" Style="{StaticResource CleanSegTabBtn}"'), true);
    assert.equal(xaml.includes('<Button Name="RestoreBtnFilterAll" Content="All" Style="{StaticResource CleanSegTabBtn}"'), true);
    assert.equal(xaml.includes('Name="RestoreTxtHeaderSubtitle"'), true);
    assert.equal(xaml.includes('Name="RestoreBtnRefreshStrip"'), true);
    assert.equal(restoreSrc.includes("'RestoreBtnRefreshStrip'"), true);
    assert.equal(restoreSrc.includes("AUTO-DETECT: $($Payload.Counts.Total) active ($($Payload.Counts.Reversible) reversible)"), true);

    // 3. Accurate Restore active-tweak detection across Tweaks, ProTweaks, and Enthusiast
    assert.equal(cacheSrc.includes("$sync.ScanStateCache.Remove('LegacyTweaks_Partial')"), true);
    assert.equal(envSrc.includes("HibernateEnabled"), true);
    assert.equal(curSysSrc.includes("$key -ne 'WPFTweaksHiber'"), true);
    assert.equal(proSrc.includes("Pro10Hags"), true);
    assert.equal(proSrc.includes("Pro19Lsc"), true);
    assert.equal(txSrc.includes("Remove-ItemProperty -LiteralPath 'HKCU:\\Software\\WinXUtility\\AppliedFlags' -Name 'Pro10Hags'"), true);
    assert.equal(txSrc.includes("Remove-ItemProperty -LiteralPath 'HKCU:\\Software\\WinXUtility\\AppliedFlags' -Name 'Pro19Lsc'"), true);
    assert.equal(txSrc.includes("Remove-ItemProperty -LiteralPath 'HKCU:\\Software\\WinXUtility\\AppliedFlags' -Name 'Enth12TcpTuning'"), true);
    assert.equal(tweaksBtnSrc.includes("Apply-RestoreScanToUi -Payload $RestorePayload"), true);
    assert.equal(toggleSelSrc.includes("Apply-RestoreScanToUi -Payload $RestorePayload"), true);
    assert.equal(uiElemsSrc.includes("Clear-WinXStateCache -Scopes @('LegacyTweaks')"), true);
    assert.equal(uiElemsSrc.includes("Apply-RestoreScanToUi -Payload $RestorePayload"), true);

    // 4. Standalone dialogs (About WinX Utility & WinXMessage) inherit 6px Slim ScrollBars without up/down arrows
    const slimSbSrc = fs.readFileSync(path.join(ROOT, "functions/private/Set-WinXSlimScrollBar.ps1"), "utf8");
    const customDialogSrc = fs.readFileSync(path.join(ROOT, "functions/private/Show-CustomDialog.ps1"), "utf8");
    const msgDialogSrc = fs.readFileSync(path.join(ROOT, "functions/private/Show-WinXMessage.ps1"), "utf8");
    assert.equal(slimSbSrc.includes("function Set-WinXSlimScrollBar"), true);
    assert.equal(slimSbSrc.includes("[System.Windows.Controls.Primitives.ScrollBar]"), true);
    assert.equal(slimSbSrc.includes("ScrollBarBackgroundColor"), true);
    assert.equal(customDialogSrc.includes("Set-WinXSlimScrollBar -ScrollViewer $scrollViewer -Window $dialog"), true);
    assert.equal(msgDialogSrc.includes("Set-WinXSlimScrollBar -ScrollViewer $bodyScroll -Window $dialog"), true);
    assert.equal(xaml.includes('<Setter Property="MinWidth" Value="0"/>'), true);
  });
});


