import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import JSZip from "jszip";

const repoRoot = process.cwd();
const workbenchDir = path.join(repoRoot, "workbench");
const distDir = path.join(workbenchDir, "dist");
const publicDownloadsDir = path.join(repoRoot, "public", "downloads");
const srcDataDir = path.join(repoRoot, "src", "data");

const VERSION = process.env.WINX_VERSION || "3.2";
const IS_LOCAL_COMPILE = process.env.WINX_LOCAL === "true";
const DEFAULT_PUBLIC_URL = (
  process.env.WINX_PUBLIC_URL ||
  "https://WinX.com"
).replace(/\/+$/, "");

function sha256Hex(buffer) {
  return crypto.createHash("sha256").update(buffer).digest("hex");
}

// 1. Read & validate inputs
const startRaw = fs.readFileSync(path.join(workbenchDir, "scripts/start.ps1"), "utf8");
const mainRaw = fs.readFileSync(path.join(workbenchDir, "scripts/main.ps1"), "utf8");
const runRaw = fs.readFileSync(path.join(workbenchDir, "scripts/run.ps1"), "utf8");
const xamlRaw = fs.readFileSync(path.join(workbenchDir, "xaml/inputXML.xaml"), "utf8");
const launcherRaw = fs.readFileSync(path.join(workbenchDir, "scripts/WinX-Launcher.cmd"), "utf8");
const icoBuffer = fs.readFileSync(path.join(workbenchDir, "scripts/WinX.ico"));
const compileRaw = fs.readFileSync(path.join(workbenchDir, "Compile.ps1"), "utf8");
const readmeRaw = fs.readFileSync(path.join(workbenchDir, "README.md"), "utf8");
const licenseRaw = fs.readFileSync(path.join(repoRoot, "LICENSE"), "utf8");

if (/^'@/m.test(xamlRaw)) {
  throw new Error("Here-string hazard in xaml/inputXML.xaml");
}

const configNames = ["dns", "preset", "themes", "tweaks", "protweaks", "enthusiast", "cleaner"];
const configPayloads = {};
const parsedConfigs = {};

for (const name of configNames) {
  const raw = fs.readFileSync(path.join(workbenchDir, "config", `${name}.json`), "utf8");
  parsedConfigs[name] = JSON.parse(raw);
  if (/^'@/m.test(raw)) {
    throw new Error(`Here-string hazard in config/${name}.json`);
  }
  configPayloads[name] = raw.trimEnd();
}

// 2. Assemble compiled single-file template & stamped output
const parts = [startRaw.trimEnd(), ""];
let functionCount = 0;

for (const sub of ["functions/private", "functions/public"]) {
  const dir = path.join(workbenchDir, sub);
  const files = fs.readdirSync(dir).filter((f) => f.endsWith(".ps1")).sort();
  for (const file of files) {
    const content = fs.readFileSync(path.join(dir, file), "utf8").trimEnd();
    parts.push(`#region ${file}`, content, `#endregion ${file}`, "");
    functionCount++;
  }
}

parts.push("#region Embedded XAML and Configuration");
parts.push("$inputXML = @'", xamlRaw.trimEnd(), "'@", "");
for (const name of configNames) {
  parts.push(`$sync.configs.${name} = (@'`, configPayloads[name], "'@ | ConvertFrom-Json)", "");
}
parts.push("#endregion Embedded XAML and Configuration", "");
parts.push("#region main.ps1", mainRaw.trimEnd(), "#endregion main.ps1", "");

const iconBase64 = icoBuffer.toString("base64");
const templateScript = parts.join("\r\n");
const compiledScript = templateScript
  .replaceAll("#{replaceme}", VERSION)
  .replaceAll("#{islocalcompile}", IS_LOCAL_COMPILE ? "true" : "false")
  .replaceAll("#{iconbase64}", iconBase64);

const bom = Buffer.from([0xef, 0xbb, 0xbf]);
const compiledPs1Buffer = Buffer.concat([bom, Buffer.from(compiledScript, "utf8")]);
const runCrlf = runRaw.replaceAll("#{winx_base_url}", DEFAULT_PUBLIC_URL).replace(/\r?\n/g, "\r\n");
const runBuffer = Buffer.concat([bom, Buffer.from(runCrlf, "utf8")]);
const launcherCrlf = launcherRaw.replace(/\r?\n/g, "\r\n");
const launcherBuffer = Buffer.from(launcherCrlf, "utf8");
const compileBuffer = Buffer.concat([bom, Buffer.from(compileRaw.replace(/\r?\n/g, "\r\n"), "utf8")]);

// 3. Create production ZIP bundle (WinX-Launcher.cmd outside + WinXutility/{WinXengine/{ps1,SaveUi},WinXicon/WinX.ico,logs} beside it)
const readmeBuffer = Buffer.from(readmeRaw.replace(/\r?\n/g, "\r\n"), "utf8");
const licenseBuffer = Buffer.from(licenseRaw.replace(/\r?\n/g, "\r\n"), "utf8");

const zip = new JSZip();
zip.file("WinX-Launcher.cmd", launcherBuffer);
zip.file("README.md", readmeBuffer);
zip.file("LICENSE", licenseBuffer);
zip.file("WinXutility/WinXengine/WinX-Utility.ps1", compiledPs1Buffer);
zip.folder("WinXutility/WinXengine/SaveUi");
zip.file("WinXutility/WinXicon/WinX.ico", icoBuffer);
zip.folder("WinXutility/logs");
zip.folder("WinXutility/backups");
const zipBuffer = await zip.generateAsync({
  type: "nodebuffer",
  compression: "DEFLATE",
  compressionOptions: { level: 9 },
});

// 4. Write to workbench/dist and public/downloads
fs.mkdirSync(distDir, { recursive: true });
fs.mkdirSync(path.join(distDir, "WinXutility", "WinXengine", "SaveUi"), { recursive: true });
fs.mkdirSync(path.join(distDir, "WinXutility", "WinXicon"), { recursive: true });
fs.mkdirSync(path.join(distDir, "WinXutility", "logs"), { recursive: true });
fs.mkdirSync(path.join(distDir, "WinXutility", "backups"), { recursive: true });
fs.mkdirSync(publicDownloadsDir, { recursive: true });
fs.mkdirSync(srcDataDir, { recursive: true });

for (const stale of [
  "WinX-Launcher.vbs",
  "WinX-LegacyTweak-Bundle.zip",
  "WinX-LegacyTweak.ps1",
  "WinX-LegacyTweak.template.ps1",
  "winx-cleaner-profile.json",
  "WinX Utility.lnk",
  "WinX-Portable-Exe-Builder.zip",
  "Build-PortableExe.ps1",
  "WinX-Utility.exe",
  "WinX-Utility.ico",
  path.join("WinXutility", "WinX-Utility.ps1"),
  path.join("WinXutility", "WinX-Utility.ico"),
]) {
  fs.rmSync(path.join(distDir, stale), { force: true });
  fs.rmSync(path.join(publicDownloadsDir, stale), { force: true });
}
fs.rmSync(path.join(distDir, "logs"), { recursive: true, force: true });

const catalogArtifactsPrefix = [
  { name: "WinX-Utility-Bundle.zip", buffer: zipBuffer, copyToDist: true },
  { name: "WinX-Utility.ps1", buffer: compiledPs1Buffer, copyToDist: true },
  { name: "run.ps1", buffer: runBuffer, copyToDist: true },
  { name: "WinX-Launcher.cmd", buffer: launcherBuffer, copyToDist: true },
  { name: "WinX.ico", buffer: icoBuffer, copyToDist: true },
  { name: "Compile.ps1", buffer: compileBuffer, copyToDist: false },
];

for (const art of catalogArtifactsPrefix) {
  if (art.copyToDist) {
    fs.writeFileSync(path.join(distDir, art.name), art.buffer);
  }
  fs.writeFileSync(path.join(publicDownloadsDir, art.name), art.buffer);
}
fs.writeFileSync(path.join(distDir, "WinXutility", "WinXengine", "WinX-Utility.ps1"), compiledPs1Buffer);
fs.writeFileSync(path.join(distDir, "WinXutility", "WinXicon", "WinX.ico"), icoBuffer);

// Also publish root /run.ps1 and /win so `irm https://WinX.com/win | iex` resolves cleanly
fs.writeFileSync(path.join(repoRoot, "public", "run.ps1"), runBuffer);
fs.writeFileSync(path.join(repoRoot, "public", "win"), runBuffer);

fs.writeFileSync(
  path.join(publicDownloadsDir, "README.md"),
  Buffer.from(readmeRaw.replace(/\r?\n/g, "\r\n"), "utf8")
);
fs.writeFileSync(path.join(distDir, "LICENSE"), licenseBuffer);
fs.writeFileSync(path.join(publicDownloadsDir, "LICENSE"), licenseBuffer);

// Write un-stamped template for browser custom-version recompilation
fs.writeFileSync(
  path.join(publicDownloadsDir, "WinX-Utility.template.ps1"),
  Buffer.from(templateScript, "utf8")
);

const ps1Sha256 = sha256Hex(compiledPs1Buffer);
const zipSha256 = sha256Hex(zipBuffer);
const runSha256 = sha256Hex(runBuffer);
const launcherSha256 = sha256Hex(launcherBuffer);
const icoSha256 = sha256Hex(icoBuffer);

const sha256TextBuffer = Buffer.from(`${ps1Sha256} *WinX-Utility.ps1\r\n`, "utf8");
const checksumsManifestBuffer = Buffer.from(
  JSON.stringify(
    {
      version: VERSION,
      builtAt: new Date().toISOString(),
      algorithm: "SHA-256",
      files: {
        "WinX-Utility.ps1": ps1Sha256,
        "WinX-Utility-Bundle.zip": zipSha256,
        "run.ps1": runSha256,
        "WinX-Launcher.cmd": launcherSha256,
        "WinX.ico": icoSha256,
      },
    },
    null,
    2
  ) + "\r\n",
  "utf8"
);

fs.writeFileSync(path.join(distDir, "WinX-Utility.sha256"), sha256TextBuffer);
fs.writeFileSync(path.join(publicDownloadsDir, "WinX-Utility.sha256"), sha256TextBuffer);
fs.writeFileSync(path.join(distDir, "checksums.json"), checksumsManifestBuffer);
fs.writeFileSync(path.join(publicDownloadsDir, "checksums.json"), checksumsManifestBuffer);

// 5. Load ProTweak (26), Enthusiast (32), and Cleaner (16) metadata directly from JSON schemas
const proTweaksCatalog = parsedConfigs.protweaks.map((item) => ({
  id: String(item.id),
  category: String(item.category),
  title: String(item.title),
  target: String(item.target),
  restore: String(item.restore),
  search: String(item.search),
}));
if (proTweaksCatalog.length !== 26) {
  throw new Error(`Expected 26 ProTweak entries in config/protweaks.json, found ${proTweaksCatalog.length}`);
}

const enthusiastTweaksCatalog = parsedConfigs.enthusiast.map((item) => ({
  id: String(item.id),
  category: String(item.category),
  title: String(item.title),
  target: String(item.target),
  restore: String(item.restore),
  search: String(item.search),
}));
if (enthusiastTweaksCatalog.length !== 32) {
  throw new Error(`Expected 32 Enthusiast entries in config/enthusiast.json, found ${enthusiastTweaksCatalog.length}`);
}

const cleanerModulesCatalog = parsedConfigs.cleaner.map((item) => ({
  id: String(item.id),
  index: Number(item.index),
  category: String(item.category),
  studioCategory: String(item.studioCategory),
  title: String(item.title),
  safety: String(item.safety),
  safetyLabel: String(item.safetyLabel),
  presets: Array.isArray(item.presets) ? item.presets.map(String) : [],
  estimated: String(item.estimated),
  targetPreview: String(item.targetPreview),
  requiresAdmin: Boolean(item.requiresAdmin),
  defaultChecked: Boolean(item.defaultChecked),
}));
if (cleanerModulesCatalog.length !== 16) {
  throw new Error(`Expected 16 Cleaner modules in config/cleaner.json, found ${cleanerModulesCatalog.length}`);
}

// 6. Generate real metadata catalog for the web frontend
const presetMap = parsedConfigs.preset;
const tweaksCatalog = Object.entries(parsedConfigs.tweaks).map(([key, value]) => {
  const categoryRaw = String(value.category || value.Category || "General");
  const category = categoryRaw.replace(/^.*?__/, "");
  const presets = Object.entries(presetMap)
    .filter(([, keys]) => Array.isArray(keys) && keys.includes(key))
    .map(([presetName]) => presetName);

  return {
    key,
    content: Array.isArray(value.Content) ? value.Content.join(" / ") : String(value.Content || key),
    description: String(value.Description || value.description || ""),
    category,
    type: String(value.Type || value.type || "CheckBox"),
    panel: String(value.panel || value.Panel || "0"),
    presets,
    hasRegistry: Array.isArray(value.registry) && value.registry.length > 0,
    hasService: Array.isArray(value.service) && value.service.length > 0,
    hasScript:
      (Array.isArray(value.InvokeScript) && value.InvokeScript.length > 0) ||
      (Array.isArray(value.UndoScript) && value.UndoScript.length > 0),
    link: typeof value.link === "string" ? value.link : null,
  };
});

const catalogArtifacts = [
  {
    id: "bundle",
    filename: "WinX-Utility-Bundle.zip",
    url: "/downloads/WinX-Utility-Bundle.zip",
    kind: "Portable 5-in-1 ZIP Bundle (.zip)",
    summary:
      "Keeps WinX-Launcher.cmd outside alongside WinXutility/ (WinXengine/{WinX-Utility.ps1, SaveUi/}, WinXicon/WinX.ico, logs/) and locally compiles WinX Launcher.exe with embedded WinX.ico.",
    bytes: zipBuffer.length,
    sha256: sha256Hex(zipBuffer),
    primary: true,
  },
  {
    id: "ps1",
    filename: "WinX-Utility.ps1",
    url: "/downloads/WinX-Utility.ps1",
    kind: "Single-File Script (.ps1)",
    summary: `Compiled PowerShell 5.1 script (UTF-8 BOM) with 5 workspaces in 1 WPF UI: Tweaks (${tweaksCatalog.length}), ProTweaks (${proTweaksCatalog.length}), Enthusiast (${enthusiastTweaksCatalog.length}), Cleaner (${cleanerModulesCatalog.length}), and Restore Hub.`,
    bytes: compiledPs1Buffer.length,
    sha256: sha256Hex(compiledPs1Buffer),
    primary: false,
  },
  {
    id: "run",
    filename: "run.ps1",
    url: "/run.ps1",
    kind: "One-Line Bootstrapper (.ps1)",
    summary: "Zero-extract PowerShell bootstrapper for `irm https://WinX.com/win | iex`: verifies SHA-256, clears MOTW, supports PS 5.1 & PS 7 handoff, UAC, and headless presets.",
    bytes: runBuffer.length,
    sha256: sha256Hex(runBuffer),
    primary: false,
  },
  {
    id: "cmd",
    filename: "WinX-Launcher.cmd",
    url: "/downloads/WinX-Launcher.cmd",
    kind: "Offline Admin Launcher (.cmd)",
    summary: "Clears MOTW download blocks, prepares WinXutility\\WinXengine\\SaveUi\\, WinXicon\\ & logs\\, locally compiles WinX Launcher.exe via .NET csc.exe with embedded WinX.ico, and elevates via UAC (-ExecutionPolicy Bypass).",
    bytes: launcherBuffer.length,
    sha256: sha256Hex(launcherBuffer),
    primary: false,
  },
  {
    id: "ico",
    filename: "WinX.ico",
    url: "/downloads/WinX.ico",
    kind: "Multi-Resolution Icon (.ico)",
    summary: "6-resolution Windows icon (16–64px 32-bit DIB + 256px PNG) stored in WinXutility\\WinXicon\\WinX.ico and embedded into WinX Launcher.exe.",
    bytes: icoBuffer.length,
    sha256: sha256Hex(icoBuffer),
    primary: false,
  },
  {
    id: "compiler",
    filename: "Compile.ps1",
    url: "/downloads/Compile.ps1",
    kind: "Source Compiler (.ps1)",
    summary: "Modular build script that validates JSON/XAML and recompiles WinX-Utility.ps1 locally into WinXutility\\WinXengine\\.",
    bytes: compileBuffer.length,
    sha256: sha256Hex(compileBuffer),
    primary: false,
  },
];

const releaseCatalog = {
  version: VERSION,
  builtAt: new Date().toISOString(),
  functionCount,
  tweakCount: tweaksCatalog.length,
  proTweakCount: proTweaksCatalog.length,
  enthusiastCount: enthusiastTweaksCatalog.length,
  cleanerModuleCount: cleanerModulesCatalog.length,
  totalModuleCount:
    tweaksCatalog.length +
    proTweaksCatalog.length +
    enthusiastTweaksCatalog.length +
    cleanerModulesCatalog.length,
  dnsProviderCount: Object.keys(parsedConfigs.dns).length,
  presets: Object.fromEntries(
    Object.entries(presetMap).map(([name, items]) => [name, Array.isArray(items) ? items.length : 0])
  ),
  proTweakPresets: [
    { id: "auto", label: "Auto Hardware Scan", summary: "Adaptive profile matching PC/Laptop form factor, P+E CPU cores, VRAM, and RAM." },
    { id: "pc-safe", label: "Desktop Balanced", summary: "18 stable desktop tweaks without breaking core OS features." },
    { id: "pc-max", label: "Desktop Max Performance", summary: "25 low-latency tweaks tuned for competitive desktop gaming." },
    { id: "laptop-safe", label: "Laptop Battery Safe", summary: "14 power-aware and thermally safe laptop optimizations." },
    { id: "laptop-max", label: "Laptop Plugged-In Max", summary: "20 full-performance tweaks tuned for plugged-in AC laptops." },
  ],
  enthusiastPresets: [
    { id: "auto", label: "Auto Hadware Scan", summary: "Adaptive hardware profile detecting desktop/laptop/battery, NVMe/SSD vs HDD, active NIC capabilities, HD Audio power paths & Win11." },
    { id: "safe", label: "Safe Essential", summary: "17 daily-driver tweaks with zero boot or hardware risks." },
    { id: "gaming", label: "Competitive Gaming", summary: "28 low-latency kernel, TCP/IP, storage & DirectX optimizations." },
    { id: "audio", label: "Audio / Studio", summary: "11 jitter-free MMCSS Audio/Pro Audio & DAC idle sleep fixes." },
    { id: "network", label: "Network & TCP Stack", summary: "8 per-NIC Nagle, RSC, Flow Control, QoS & AFD optimizations." },
    { id: "storage", label: "Storage & Kernel", summary: "12 NTFS fsutil, SysMain, AHCI LPM & cold-boot optimizations." },
  ],
  cleanerPresets: [
    { id: "safe-daily", label: "Safe Daily", count: cleanerModulesCatalog.filter((m) => m.presets.includes("safe-daily")).length, summary: "Clears temp files, browser caches (login-safe), GPU shaders, and Recycle Bin." },
    { id: "deep-system", label: "Deep System", count: cleanerModulesCatalog.filter((m) => m.presets.includes("deep-system")).length, summary: "Full cleanup including Windows Update cache, Delivery Optimization, DISM, and SSD ReTrim." },
    { id: "gaming-fps", label: "Gaming & GPU", count: cleanerModulesCatalog.filter((m) => m.presets.includes("gaming-fps")).length, summary: "Refreshes DirectX/NVIDIA/AMD shaders and clears game launcher & temp caches." },
    { id: "privacy", label: "Privacy", count: cleanerModulesCatalog.filter((m) => m.presets.includes("privacy-debloat") || m.presets.includes("privacy")).length, summary: "Clears Recent Files traces, DNS, and Clipboard caches without editing the registry." },
  ],
  restoreCapabilities: [
    {
      id: "restore-scan-legacy",
      area: "Tweaks Detection",
      title: `Scan ${tweaksCatalog.length} Tweaks, Live Toggles & Static DNS`,
      behavior: "Accurately flags ACTIVE vs PARTIAL (X/Y checks) status and marks permanent operations as ONE-WAY so users see why automatic undo is disabled.",
    },
    {
      id: "restore-scan-pro",
      area: "ProTweaks Detection",
      title: "Real-Time Audit of 26 Kernel, GPU, PCI MSI, USB/NIC & IFEO Tweaks",
      behavior: "Displays live detected details for active tweaks (e.g., Win32PrioritySeparation values, PCI device counts, or IFEO executables) and restores asynchronously via RunspacePool.",
    },
    {
      id: "restore-scan-enthusiast",
      area: "Enthusiast Detection",
      title: `Real-Time Audit of ${enthusiastTweaksCatalog.length} Kernel, TCP/IP, NTFS, Input & MMCSS Tweaks`,
      behavior: "Audits BCD flags, per-NIC adapter settings, fsutil filesystem flags, HD Audio idle timeout & MMCSS Audio profiles with 100% selective one-click revert.",
    },
    {
      id: "restore-manual-checkpoint",
      area: "Windows Restore Point (Manual)",
      title: "Manual Restore Point Creation in Restore Tab",
      behavior: "Manual Windows Restore Point creation and tweak recovery are 100% centralized inside the Restore tab.",
    },
    {
      id: "restore-reg-snapshot",
      area: "Registry Snapshots (.reg)",
      title: "Desktop Hive Export & .reg / Revert_To_Default.ps1 Import",
      behavior: "Exports .reg hive backups and Revert_To_Default.ps1 to the Desktop with direct import support inside the Restore tab.",
    },
    {
      id: "restore-tx-rollback",
      area: "Pre-Apply Transaction Rollback",
      title: "Automatic Per-Apply State Snapshots & 1-Click Session Rollback",
      behavior: "Captures exact prior registry values and service startup types into WinXutility\\backups\\tx-*.json before every apply batch and restores any saved session in 1 click.",
    },
  ],
  artifacts: catalogArtifacts,
  defaultPublicUrl: DEFAULT_PUBLIC_URL,
  launcherScript: launcherCrlf.trimEnd(),
  launcherIconBase64: icoBuffer.toString("base64"),
  tweaks: tweaksCatalog,
  proTweaks: proTweaksCatalog,
  enthusiastTweaks: enthusiastTweaksCatalog,
  cleanerModules: cleanerModulesCatalog,
};

fs.writeFileSync(path.join(srcDataDir, "releaseCatalog.json"), JSON.stringify(releaseCatalog, null, 2));

// 7. Build clean GitHub-ready raw source archive (WinX-Utility-Source.zip)
const sourceZip = new JSZip();
const rootSourceFiles = [
  ".env.example",
  ".gitignore",
  "LICENSE",
  "README.md",
  "index.html",
  "metadata.json",
  "package.json",
  "server.ts",
  "tsconfig.json",
  "vite.config.ts",
];
for (const rel of rootSourceFiles) {
  const full = path.join(repoRoot, rel);
  if (fs.existsSync(full)) {
    sourceZip.file(rel, fs.readFileSync(full));
  }
}

function addSourceTree(baseDirRel, excludeFn) {
  const startDir = path.join(repoRoot, baseDirRel);
  if (!fs.existsSync(startDir)) return;
  const stack = [startDir];
  while (stack.length > 0) {
    const cur = stack.pop();
    const entries = fs.readdirSync(cur, { withFileTypes: true }).sort((a, b) => a.name.localeCompare(b.name));
    for (const entry of entries) {
      const full = path.join(cur, entry.name);
      const relPosix = path.relative(repoRoot, full).split(path.sep).join("/");
      if (excludeFn && excludeFn(relPosix, entry.isDirectory())) continue;
      if (entry.isDirectory()) {
        stack.push(full);
      } else if (entry.isFile()) {
        sourceZip.file(relPosix, fs.readFileSync(full));
      }
    }
  }
}

addSourceTree(".github");
addSourceTree("scripts");
addSourceTree("src");
addSourceTree("workbench", (relPosix) => relPosix === "workbench/dist" || relPosix.startsWith("workbench/dist/"));
addSourceTree("public", (relPosix) =>
  relPosix === "public/downloads/WinX-Utility-Source.zip" ||
  relPosix === "public/downloads/source-info.json"
);

const sourceZipBuffer = await sourceZip.generateAsync({
  type: "nodebuffer",
  compression: "DEFLATE",
  compressionOptions: { level: 9 },
});
const sourceZipSha256 = sha256Hex(sourceZipBuffer);
fs.writeFileSync(path.join(publicDownloadsDir, "WinX-Utility-Source.zip"), sourceZipBuffer);
fs.writeFileSync(
  path.join(publicDownloadsDir, "source-info.json"),
  JSON.stringify(
    {
      filename: "WinX-Utility-Source.zip",
      url: "/downloads/WinX-Utility-Source.zip",
      version: VERSION,
      license: "MIT",
      bytes: sourceZipBuffer.length,
      sha256: sourceZipSha256,
    },
    null,
    2
  ) + "\n"
);

console.log(`Synced WinX Utility 5-in-1 Suite v${VERSION}:`);
console.log(` - Modules: ${tweaksCatalog.length} Tweaks + ${proTweaksCatalog.length} ProTweaks + ${enthusiastTweaksCatalog.length} Enthusiast + ${cleanerModulesCatalog.length} Cleaner + Restore Hub = ${releaseCatalog.totalModuleCount}`);
for (const art of releaseCatalog.artifacts) {
  console.log(` - ${art.filename}: ${art.bytes} bytes (${art.sha256.slice(0, 12)}...)`);
}
console.log(` - WinX-Utility-Source.zip: ${sourceZipBuffer.length} bytes (${sourceZipSha256.slice(0, 12)}...)`);
