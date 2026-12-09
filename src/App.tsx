import { useEffect, useMemo, useRef, useState } from "react";
import { Check, Code2, Copy, Download, FileCode2, FolderArchive, Hammer, Moon, Scale, Search, Sun, Terminal, X } from "lucide-react";
import releaseCatalog from "./data/releaseCatalog.json";
import {
  buildReleaseBundleZip,
  decodeBase64Bytes,
  fetchVerifiedArtifactBytes,
  formatBytes,
  getMimeTypeForFilename,
  isValidDownloadPayload,
  sha256HexFromBytes,
  stampCompiledTemplate,
  triggerBlobDownload,
  validateBuildVersion,
} from "./utils/compiler";
import { buildQuickLaunchCommand, CANONICAL_LAUNCH_URL, type QuickLaunchMode } from "./utils/launcher";
import {
  buildFullProfileCliCommand,
  buildFullSuiteProfile,
  excludeSelectionItems,
  mergeSelectionItems,
  splitSelectedTweaksAndToggles,
  toggleSelectionItem,
  type Win32PriorityOption,
} from "./utils/profileBuilder";

interface Artifact {
  id: string;
  filename: string;
  url: string;
  kind: string;
  summary: string;
  bytes: number;
  sha256: string;
  primary: boolean;
}

interface TweakEntry {
  key: string;
  content: string;
  description: string;
  category: string;
  type: string;
  panel: string;
  presets: string[];
  hasRegistry: boolean;
  hasService: boolean;
  hasScript: boolean;
  link: string | null;
}

interface ProTweakEntry {
  id: string;
  category: string;
  title: string;
  target: string;
  restore: string;
  search: string;
}

interface EnthusiastTweakEntry {
  id: string;
  category: string;
  title: string;
  target: string;
  restore: string;
  search: string;
}

interface CleanerModuleEntry {
  id: string;
  index: number;
  category: string;
  studioCategory: string;
  title: string;
  safety: string;
  safetyLabel: string;
  presets: string[];
  estimated: string;
  targetPreview: string;
  requiresAdmin: boolean;
  defaultChecked: boolean;
}

interface CustomBuildStatus {
  filename: string;
  version: string;
  localCompile: boolean;
  bytes: number;
  sha256: string;
}

interface RestoreCapabilityEntry {
  id: string;
  area: string;
  title: string;
  behavior: string;
}

type ThemeMode = "dark" | "light";
type CatalogWorkspaceTab = "legacy" | "pro" | "enthusiast" | "cleaner" | "restore";
type LauncherTab = "cmd" | "oneliner";

const ARTIFACTS = releaseCatalog.artifacts as Artifact[];
const TWEAKS = releaseCatalog.tweaks as TweakEntry[];
const PRO_TWEAKS = releaseCatalog.proTweaks as ProTweakEntry[];
const ENTHUSIAST_TWEAKS = ((releaseCatalog as Record<string, unknown>).enthusiastTweaks ?? []) as EnthusiastTweakEntry[];
const CLEANER_MODULES = releaseCatalog.cleanerModules as CleanerModuleEntry[];
const RESTORE_CAPABILITIES = ((releaseCatalog as Record<string, unknown>).restoreCapabilities ?? []) as RestoreCapabilityEntry[];
const PRESET_COUNTS = releaseCatalog.presets as Record<string, number>;
const LAUNCHER_ICON_BASE64 =
  ((releaseCatalog as Record<string, unknown>).launcherIconBase64 as string | undefined) ?? "";

function WinXLogo() {
  return (
    <svg
      viewBox="0 0 36 28"
      fill="none"
      className="h-[19px] w-[24px] sm:h-[22px] sm:w-[28px] shrink-0"
      aria-hidden="true"
    >
      <defs>
        <linearGradient id="winx-f1" gradientUnits="userSpaceOnUse" x1="2" y1="3" x2="11" y2="25">
          <stop offset="0" stopColor="#3B82F6" />
          <stop offset="0.55" stopColor="#2563EB" />
          <stop offset="1" stopColor="#1D4ED8" />
        </linearGradient>
        <linearGradient id="winx-f2" gradientUnits="userSpaceOnUse" x1="4" y1="3" x2="13" y2="21">
          <stop offset="0" stopColor="#60A5FA" />
          <stop offset="1" stopColor="#2563EB" />
        </linearGradient>
        <linearGradient id="winx-f3" gradientUnits="userSpaceOnUse" x1="17" y1="3" x2="31" y2="25">
          <stop offset="0" stopColor="#38BDF8" />
          <stop offset="0.45" stopColor="#0EA5E9" />
          <stop offset="1" stopColor="#22D3EE" />
        </linearGradient>
        <linearGradient id="winx-f4" gradientUnits="userSpaceOnUse" x1="25" y1="15" x2="31.6" y2="25">
          <stop offset="0" stopColor="#06B6D4" />
          <stop offset="1" stopColor="#67E8F9" />
        </linearGradient>
        <linearGradient id="winx-f5" gradientUnits="userSpaceOnUse" x1="10" y1="21" x2="19" y2="3">
          <stop offset="0" stopColor="#0EA5E9" />
          <stop offset="1" stopColor="#38BDF8" />
        </linearGradient>
        <linearGradient id="winx-f6" gradientUnits="userSpaceOnUse" x1="11" y1="25" x2="21" y2="3">
          <stop offset="0" stopColor="#22D3EE" />
          <stop offset="1" stopColor="#38BDF8" />
        </linearGradient>
        <linearGradient id="winx-f7" gradientUnits="userSpaceOnUse" x1="19" y1="25" x2="32" y2="3">
          <stop offset="0" stopColor="#0EA5E9" />
          <stop offset="0.55" stopColor="#38BDF8" />
          <stop offset="1" stopColor="#2563EB" />
        </linearGradient>
        <linearGradient id="winx-f8" gradientUnits="userSpaceOnUse" x1="21" y1="24" x2="34" y2="3">
          <stop offset="0" stopColor="#22D3EE" />
          <stop offset="0.55" stopColor="#38BDF8" />
          <stop offset="1" stopColor="#60A5FA" />
        </linearGradient>
      </defs>
      <path d="M 1.5,3 L 4.0,3 L 11.2,21.2 L 11.2,25 Z" fill="url(#winx-f1)" />
      <path d="M 4.0,3 L 6.3,3 L 13.6,19.6 L 11.2,21.8 Z" fill="url(#winx-f2)" />
      <path d="M 16.4,3 L 20.8,3 L 31.6,25 L 26.8,25 Z" fill="url(#winx-f3)" />
      <path d="M 25.2,16.4 L 27.8,15.4 L 31.6,25 L 29.0,25 Z" fill="url(#winx-f4)" />
      <path d="M 8.6,19.6 L 11.2,25 L 11.8,23.9 L 9.4,18.9 Z" fill="#0F172A" fillOpacity="0.34" />
      <path d="M 9.2,19.8 L 16.4,3 L 18.7,3 L 11.2,21.6 Z" fill="url(#winx-f5)" />
      <path d="M 11.2,21.6 L 18.7,3 L 20.8,3 L 11.2,25 Z" fill="url(#winx-f6)" />
      <path d="M 22.0,17.2 L 26.5,8.2 L 27.4,10.1 L 23.2,18.4 Z" fill="#0F172A" fillOpacity="0.28" />
      <path d="M 19.2,25 L 29.2,3 L 31.8,3 L 22.0,22.4 Z" fill="url(#winx-f7)" />
      <path d="M 22.0,22.4 L 31.8,3 L 34.4,3 L 25.6,20.4 L 19.2,25 Z" fill="url(#winx-f8)" />
    </svg>
  );
}

export default function App() {
  const [theme, setTheme] = useState<ThemeMode>(() => {
    try {
      const saved = window.localStorage.getItem("winx-theme");
      return saved === "light" ? "light" : "dark";
    } catch {
      return "dark";
    }
  });

  const [customVersion, setCustomVersion] = useState(releaseCatalog.version);
  const [localCompile, setLocalCompile] = useState(false);
  const [compilingTarget, setCompilingTarget] = useState<"ps1" | "zip" | null>(null);
  const [compileError, setCompileError] = useState<string | null>(null);
  const [customBuildStatus, setCustomBuildStatus] = useState<CustomBuildStatus | null>(null);

  const [copiedId, setCopiedId] = useState<string | null>(null);
  const [copyError, setCopyError] = useState<string | null>(null);
  const [downloadingId, setDownloadingId] = useState<string | null>(null);
  const [downloadError, setDownloadError] = useState<string | null>(null);
  const [downloadNotice, setDownloadNotice] = useState<{
    filename: string;
    bytes: number;
    sha256: string;
    viaFallback: boolean;
  } | null>(null);
  const [launcherTab, setLauncherTab] = useState<LauncherTab>("cmd");
  const [quickLaunchMode, setQuickLaunchMode] = useState<QuickLaunchMode>("gui");
  const [catalogTab, setCatalogTab] = useState<CatalogWorkspaceTab>("legacy");
  const [searchQuery, setSearchQuery] = useState("");
  const [selectedPreset, setSelectedPreset] = useState<string>("All");
  const [selectedCategory, setSelectedCategory] = useState<string>("All");
  const [proCategory, setProCategory] = useState<string>("All");
  const [enthusiastCategory, setEnthusiastCategory] = useState<string>("All");
  const [cleanerCategory, setCleanerCategory] = useState<string>("all");
  const [selectedTweakKeys, setSelectedTweakKeys] = useState<string[]>([]);
  const [selectedProIds, setSelectedProIds] = useState<string[]>([]);
  const [profileWin32Priority, setProfileWin32Priority] = useState<Win32PriorityOption>("0x26");
  const [profileHagsDisabled, setProfileHagsDisabled] = useState<boolean>(false);
  const [selectedEnthusiastIds, setSelectedEnthusiastIds] = useState<string[]>([]);
  const [selectedCleanerIds, setSelectedCleanerIds] = useState<string[]>([]);
  const [profileExportStatus, setProfileExportStatus] = useState<{
    filename: string;
    bytes: number;
    summary: string;
  } | null>(null);
  const [sourceInfo, setSourceInfo] = useState<{
    filename: string;
    url: string;
    bytes: number;
    sha256: string;
  } | null>(null);

  const copyTimerRef = useRef<number | null>(null);

  const quickLaunchCommand = useMemo(
    () => buildQuickLaunchCommand(quickLaunchMode, CANONICAL_LAUNCH_URL),
    [quickLaunchMode]
  );

  useEffect(() => {
    document.documentElement.setAttribute("data-theme", theme);
    try {
      window.localStorage.setItem("winx-theme", theme);
    } catch {
      // Ignore storage access errors in private browsing
    }
  }, [theme]);

  useEffect(() => {
    let cancelled = false;
    fetch("/downloads/source-info.json", { credentials: "same-origin", cache: "no-store" })
      .then((res) => (res.ok ? res.json() : null))
      .then((data) => {
        if (!cancelled && data && typeof data.bytes === "number" && typeof data.sha256 === "string") {
          setSourceInfo({
            filename: String(data.filename || "WinX-Utility-Source.zip"),
            url: String(data.url || "/downloads/WinX-Utility-Source.zip"),
            bytes: data.bytes,
            sha256: data.sha256,
          });
        }
      })
      .catch(() => {
        // Optional metadata fetch
      });
    return () => {
      cancelled = true;
      if (copyTimerRef.current !== null) {
        window.clearTimeout(copyTimerRef.current);
      }
    };
  }, []);

  const categories = useMemo(() => {
    const unique = Array.from(new Set(TWEAKS.map((t) => t.category)));
    return unique.sort((a, b) => {
      if (a === "Custom Powerplan") return 1;
      if (b === "Custom Powerplan") return -1;
      return a.localeCompare(b);
    });
  }, []);

  const filteredTweaks = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return TWEAKS.filter((item) => {
      if (selectedPreset !== "All" && !item.presets.includes(selectedPreset)) {
        return false;
      }
      if (selectedCategory !== "All" && item.category !== selectedCategory) {
        return false;
      }
      if (!q) return true;
      return (
        item.content.toLowerCase().includes(q) ||
        item.description.toLowerCase().includes(q) ||
        item.key.toLowerCase().includes(q) ||
        item.category.toLowerCase().includes(q)
      );
    });
  }, [searchQuery, selectedPreset, selectedCategory]);

  const filteredProTweaks = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return PRO_TWEAKS.filter((item) => {
      if (proCategory !== "All" && item.category !== proCategory) {
        return false;
      }
      if (!q) return true;
      return (
        item.title.toLowerCase().includes(q) ||
        item.target.toLowerCase().includes(q) ||
        item.search.toLowerCase().includes(q) ||
        item.id.includes(q)
      );
    });
  }, [searchQuery, proCategory]);

  const filteredEnthusiastTweaks = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return ENTHUSIAST_TWEAKS.filter((item) => {
      if (enthusiastCategory !== "All" && item.category !== enthusiastCategory) {
        return false;
      }
      if (!q) return true;
      return (
        item.title.toLowerCase().includes(q) ||
        item.target.toLowerCase().includes(q) ||
        item.search.toLowerCase().includes(q) ||
        item.id.includes(q)
      );
    });
  }, [searchQuery, enthusiastCategory]);

  const filteredCleanerModules = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    return CLEANER_MODULES.filter((item) => {
      if (cleanerCategory !== "all" && item.studioCategory !== cleanerCategory) {
        return false;
      }
      if (!q) return true;
      return (
        item.title.toLowerCase().includes(q) ||
        item.targetPreview.toLowerCase().includes(q) ||
        item.category.toLowerCase().includes(q) ||
        item.id.toLowerCase().includes(q)
      );
    });
  }, [searchQuery, cleanerCategory]);

  const filteredRestoreCapabilities = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return RESTORE_CAPABILITIES;
    return RESTORE_CAPABILITIES.filter(
      (cap) =>
        cap.area.toLowerCase().includes(q) ||
        cap.title.toLowerCase().includes(q) ||
        cap.behavior.toLowerCase().includes(q)
    );
  }, [searchQuery]);

  const selectedTweaksBreakdown = useMemo(
    () => splitSelectedTweaksAndToggles(selectedTweakKeys, TWEAKS),
    [selectedTweakKeys]
  );

  const totalProfileModules =
    selectedTweaksBreakdown.selectedTweaks.length +
    selectedTweaksBreakdown.selectedToggles.length +
    selectedProIds.length +
    selectedEnthusiastIds.length +
    selectedCleanerIds.length;

  const fullProfileCliCommand = useMemo(
    () => buildFullProfileCliCommand("winx-full-profile.json"),
    []
  );

  function handleSelectVisibleWorkspace() {
    if (catalogTab === "legacy") {
      setSelectedTweakKeys((prev) => mergeSelectionItems(prev, filteredTweaks.map((item) => item.key)));
    } else if (catalogTab === "pro") {
      setSelectedProIds((prev) => mergeSelectionItems(prev, filteredProTweaks.map((item) => item.id)));
    } else if (catalogTab === "enthusiast") {
      setSelectedEnthusiastIds((prev) =>
        mergeSelectionItems(prev, filteredEnthusiastTweaks.map((item) => item.id))
      );
    } else if (catalogTab === "cleaner") {
      setSelectedCleanerIds((prev) =>
        mergeSelectionItems(prev, filteredCleanerModules.map((item) => item.id))
      );
    }
  }

  function handleClearActiveWorkspace() {
    if (catalogTab === "legacy") {
      setSelectedTweakKeys([]);
    } else if (catalogTab === "pro") {
      setSelectedProIds([]);
    } else if (catalogTab === "enthusiast") {
      setSelectedEnthusiastIds([]);
    } else if (catalogTab === "cleaner") {
      setSelectedCleanerIds([]);
    }
  }

  function handleClearAllProfileSelections() {
    setSelectedTweakKeys([]);
    setSelectedProIds([]);
    setProfileWin32Priority("0x26");
    setProfileHagsDisabled(false);
    setSelectedEnthusiastIds([]);
    setSelectedCleanerIds([]);
    setProfileExportStatus(null);
  }

  function handleDownloadFullProfile() {
    const payload = buildFullSuiteProfile(
      {
        tweakKeys: selectedTweakKeys,
        proIds: selectedProIds,
        win32Priority: profileWin32Priority,
        hagsDisabled: profileHagsDisabled,
        enthusiastIds: selectedEnthusiastIds,
        cleanerIds: selectedCleanerIds,
        theme: theme === "light" ? "Light" : "Dark",
        fontScale: 1.0,
      },
      TWEAKS,
      releaseCatalog.version
    );
    const jsonText = JSON.stringify(payload, null, 2);
    const bytes = new TextEncoder().encode(jsonText);
    const filename = "winx-full-profile.json";
    triggerBlobDownload(bytes, filename, "application/json;charset=utf-8");
    setProfileExportStatus({
      filename,
      bytes: bytes.byteLength,
      summary: `${payload.tweaks.selectedTweaks.length + payload.tweaks.selectedToggles.length} Tweaks · ${payload.proTweaks.selectedIds.length} ProTweaks · ${payload.enthusiast.selectedIds.length} Enthusiast · ${payload.cleaner.enabledModuleIds.length} Cleaner`,
    });
  }

  async function handleCopyText(id: string, text: string) {
    setCopyError(null);
    let copied = false;
    try {
      if (navigator.clipboard?.writeText) {
        await navigator.clipboard.writeText(text);
        copied = true;
      }
    } catch {
      copied = false;
    }

    if (!copied) {
      try {
        const textarea = document.createElement("textarea");
        textarea.value = text;
        textarea.setAttribute("readonly", "");
        textarea.style.position = "fixed";
        textarea.style.opacity = "0";
        textarea.style.pointerEvents = "none";
        document.body.appendChild(textarea);
        textarea.select();
        copied = document.execCommand("copy");
        textarea.remove();
      } catch {
        copied = false;
      }
    }

    if (copied) {
      if (copyTimerRef.current !== null) {
        window.clearTimeout(copyTimerRef.current);
      }
      setCopiedId(id);
      copyTimerRef.current = window.setTimeout(() => {
        setCopiedId((prev) => (prev === id ? null : prev));
        copyTimerRef.current = null;
      }, 1800);
    } else {
      setCopyError("Clipboard access was blocked by the browser. Select and copy the text manually.");
    }
  }

  async function resolveBasePs1Bytes(): Promise<Uint8Array> {
    try {
      return await fetchVerifiedArtifactBytes("/downloads/WinX-Utility.ps1", "WinX-Utility.ps1");
    } catch {
      const templateBytes = await fetchVerifiedArtifactBytes(
        "/downloads/WinX-Utility.template.ps1",
        "WinX-Utility.template.ps1"
      );
      const templateText = new TextDecoder("utf-8").decode(templateBytes);
      return stampCompiledTemplate(templateText, releaseCatalog.version, false, LAUNCHER_ICON_BASE64);
    }
  }

  async function handleVerifiedDownload(artifact: Artifact) {
    setDownloadingId(artifact.id);
    setDownloadError(null);

    try {
      let bytes: Uint8Array | null = null;
      let viaFallback = false;

      try {
        bytes = await fetchVerifiedArtifactBytes(artifact.url, artifact.filename);
      } catch (fetchErr) {
        if (artifact.id === "bundle") {
          const ps1Bytes = await resolveBasePs1Bytes();
          const iconBytes = LAUNCHER_ICON_BASE64 ? decodeBase64Bytes(LAUNCHER_ICON_BASE64) : undefined;
          let readmeText = `# WinX Utility v${releaseCatalog.version}\r\n\r\nExtract WinX-Launcher.cmd outside alongside WinXutility\\ (WinXengine\\WinX-Utility.ps1, WinXengine\\SaveUi\\, WinXicon\\WinX.ico, logs\\).\r\n`;
          let launcherText = releaseCatalog.launcherScript;
          let licenseText: string | undefined;
          try {
            const readmeBytes = await fetchVerifiedArtifactBytes("/downloads/README.md", "README.md");
            readmeText = new TextDecoder("utf-8").decode(readmeBytes);
          } catch {
            // Optional README fallback
          }
          try {
            const cmdBytes = await fetchVerifiedArtifactBytes("/downloads/WinX-Launcher.cmd", "WinX-Launcher.cmd");
            launcherText = new TextDecoder("utf-8").decode(cmdBytes);
          } catch {
            // Optional CMD fallback
          }
          try {
            const licenseBytes = await fetchVerifiedArtifactBytes("/downloads/LICENSE", "LICENSE");
            licenseText = new TextDecoder("utf-8").decode(licenseBytes);
          } catch {
            // Optional LICENSE fallback
          }
          bytes = await buildReleaseBundleZip(
            ps1Bytes,
            launcherText,
            readmeText,
            iconBytes,
            licenseText
          );
          viaFallback = true;
        } else if (artifact.id === "ico" && LAUNCHER_ICON_BASE64) {
          bytes = decodeBase64Bytes(LAUNCHER_ICON_BASE64);
          viaFallback = true;
        } else if (artifact.id === "cmd" && releaseCatalog.launcherScript) {
          bytes = new TextEncoder().encode(releaseCatalog.launcherScript.replace(/\r?\n/g, "\r\n"));
          viaFallback = true;
        } else if (artifact.id === "ps1") {
          bytes = await resolveBasePs1Bytes();
          viaFallback = true;
        } else {
          throw fetchErr;
        }
      }

      if (!bytes || !isValidDownloadPayload(bytes, artifact.filename)) {
        throw new Error(`Downloaded payload for ${artifact.filename} failed integrity verification.`);
      }

      const sha256 = await sha256HexFromBytes(bytes);
      triggerBlobDownload(bytes, artifact.filename, getMimeTypeForFilename(artifact.filename));
      setDownloadNotice({
        filename: artifact.filename,
        bytes: bytes.byteLength,
        sha256,
        viaFallback,
      });
    } catch (err) {
      setDownloadError(err instanceof Error ? err.message : `Failed to download ${artifact.filename}.`);
    } finally {
      setDownloadingId(null);
    }
  }

  async function handleCustomCompile(target: "ps1" | "zip") {
    const versionCheck = validateBuildVersion(customVersion);
    if (!versionCheck.valid) {
      setCompileError(versionCheck.error ?? "Invalid build version.");
      return;
    }

    setCompilingTarget(target);
    setCompileError(null);
    try {
      const templateBytes = await fetchVerifiedArtifactBytes(
        "/downloads/WinX-Utility.template.ps1",
        "WinX-Utility.template.ps1"
      );
      const templateText = new TextDecoder("utf-8").decode(templateBytes);
      const safeVer = versionCheck.value;
      const ps1Bytes = stampCompiledTemplate(templateText, safeVer, localCompile, LAUNCHER_ICON_BASE64);

      if (target === "ps1") {
        const hash = await sha256HexFromBytes(ps1Bytes);
        const filename = `WinX-Utility-v${safeVer}.ps1`;
        triggerBlobDownload(ps1Bytes, filename, "text/plain;charset=utf-8");
        setCustomBuildStatus({
          filename,
          version: safeVer,
          localCompile,
          bytes: ps1Bytes.byteLength,
          sha256: hash,
        });
      } else {
        let iconBytes: Uint8Array | undefined = LAUNCHER_ICON_BASE64
          ? decodeBase64Bytes(LAUNCHER_ICON_BASE64)
          : undefined;
        let readmeText = `# WinX Utility v${safeVer}\r\n\r\n5-in-1 Windows 10 & 11 WPF Monochrome Studio (Tweaks + ProTweaks + Enthusiast + Cleaner + Restore Hub).\r\nRestore Points are created manually from the Restore tab.\r\n`;
        let launcherText = releaseCatalog.launcherScript;
        let licenseText: string | undefined;
        try {
          const [readmeRes, icoRes, cmdRes, licRes] = await Promise.all([
            fetch("/downloads/README.md", { credentials: "same-origin", cache: "no-store" }),
            fetch("/downloads/WinX.ico", { credentials: "same-origin", cache: "no-store" }),
            fetch("/downloads/WinX-Launcher.cmd", { credentials: "same-origin", cache: "no-store" }),
            fetch("/downloads/LICENSE", { credentials: "same-origin", cache: "no-store" }),
          ]);
          if (readmeRes.ok) {
            const rBytes = new Uint8Array(await readmeRes.arrayBuffer());
            if (isValidDownloadPayload(rBytes, "README.md")) {
              readmeText = new TextDecoder("utf-8").decode(rBytes);
            }
          }
          if (icoRes.ok) {
            const fetchedIco = new Uint8Array(await icoRes.arrayBuffer());
            if (isValidDownloadPayload(fetchedIco, "WinX.ico")) {
              iconBytes = fetchedIco;
            }
          }
          if (cmdRes.ok) {
            const fetchedCmd = new Uint8Array(await cmdRes.arrayBuffer());
            if (isValidDownloadPayload(fetchedCmd, "WinX-Launcher.cmd")) {
              launcherText = new TextDecoder("utf-8").decode(fetchedCmd);
            }
          }
          if (licRes.ok) {
            const fetchedLic = new Uint8Array(await licRes.arrayBuffer());
            if (isValidDownloadPayload(fetchedLic, "LICENSE")) {
              licenseText = new TextDecoder("utf-8").decode(fetchedLic);
            }
          }
        } catch {
          // Optional metadata fetch failure falls back cleanly to embedded catalog assets
        }
        const zipBytes = await buildReleaseBundleZip(
          ps1Bytes,
          launcherText,
          readmeText,
          iconBytes,
          licenseText
        );
        const hash = await sha256HexFromBytes(zipBytes);
        const filename = `WinX-Utility-v${safeVer}-Bundle.zip`;
        triggerBlobDownload(zipBytes, filename, "application/zip");
        setCustomBuildStatus({
          filename,
          version: safeVer,
          localCompile,
          bytes: zipBytes.byteLength,
          sha256: hash,
        });
      }
    } catch (err) {
      setCompileError(err instanceof Error ? err.message : "Compilation failed.");
    } finally {
      setCompilingTarget(null);
    }
  }

  const bundleArtifact = ARTIFACTS.find((a) => a.id === "bundle") ?? ARTIFACTS[0];
  const headerDownloadArtifact = bundleArtifact;
  const runArtifact = ARTIFACTS.find((a) => a.id === "run");
  const cmdArtifact = ARTIFACTS.find((a) => a.id === "cmd");
  const icoArtifact = ARTIFACTS.find((a) => a.id === "ico");
  const icoPreviewSrc = LAUNCHER_ICON_BASE64
    ? `data:image/x-icon;base64,${LAUNCHER_ICON_BASE64}`
    : (icoArtifact?.url ?? "/downloads/WinX.ico");

  const sourceArtifact: Artifact = {
    id: "source",
    filename: sourceInfo?.filename ?? "WinX-Utility-Source.zip",
    url: sourceInfo?.url ?? "/downloads/WinX-Utility-Source.zip",
    kind: "Full Raw Source Code (.zip)",
    summary: "Complete GitHub-ready repository source: src/, workbench/ (PowerShell + XAML + JSON), scripts/, .github/workflows/, README.md, and MIT LICENSE.",
    bytes: sourceInfo?.bytes ?? 0,
    sha256: sourceInfo?.sha256 ?? "",
    primary: false,
  };

  const licenseArtifact: Artifact = {
    id: "license",
    filename: "LICENSE",
    url: "/downloads/LICENSE",
    kind: "MIT License Text",
    summary: "MIT License for WinX Utility",
    bytes: 1068,
    sha256: "",
    primary: false,
  };

  return (
    <div className="min-h-screen overflow-x-clip bg-[var(--bg-page)] text-[var(--text-primary)]">
      {/* Top Bar */}
      <header className="sticky top-0 z-30 border-b border-[var(--border-subtle)] bg-[var(--bg-surface)]/95 backdrop-blur-sm">
        <div className="mx-auto flex max-w-[1200px] items-center justify-between gap-2 px-4 py-3.5 sm:gap-6 sm:px-6">
          <a
            href="#top"
            className="inline-flex items-center gap-2 sm:gap-2.5 whitespace-nowrap shrink-0 focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[var(--text-primary)]"
          >
            <WinXLogo />
            <span
              data-testid="brand-wordmark"
              className="text-[15px] sm:text-[18px] font-bold tracking-tight leading-none text-[var(--text-primary)]"
            >
              WinX Utility
            </span>
          </a>

          <nav className="hidden md:flex items-center gap-5 text-[13px] font-medium text-[var(--text-secondary)]">
            <a
              href="#downloads"
              className="whitespace-nowrap shrink-0 transition-colors hover:text-[var(--text-primary)] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[var(--text-primary)]"
            >
              Downloads
            </a>
            <a
              href="#launcher"
              className="whitespace-nowrap shrink-0 transition-colors hover:text-[var(--text-primary)] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[var(--text-primary)]"
            >
              PS1 &amp; CMD Launcher
            </a>
            <a
              href="#catalog"
              className="whitespace-nowrap shrink-0 transition-colors hover:text-[var(--text-primary)] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[var(--text-primary)]"
            >
              Module Catalog
            </a>
            <a
              href="#guide"
              className="whitespace-nowrap shrink-0 transition-colors hover:text-[var(--text-primary)] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[var(--text-primary)]"
            >
              Guide
            </a>
            <a
              href="#about"
              className="whitespace-nowrap shrink-0 transition-colors hover:text-[var(--text-primary)] focus-visible:outline-2 focus-visible:outline-offset-4 focus-visible:outline-[var(--text-primary)]"
            >
              About &amp; License
            </a>
          </nav>

          <div className="flex items-center gap-1.5 sm:gap-2 shrink-0">
            <div
              role="group"
              aria-label="Select appearance theme"
              className="inline-flex items-center rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] p-0.5"
            >
              <button
                type="button"
                data-testid="theme-dark"
                aria-pressed={theme === "dark"}
                onClick={() => setTheme("dark")}
                title="Dark Mode"
                className={`inline-flex items-center gap-1.5 rounded-md px-1.5 py-1 sm:px-2 sm:py-1.5 text-xs font-medium transition-colors cursor-pointer whitespace-nowrap ${
                  theme === "dark"
                    ? "bg-[var(--bg-surface)] text-[var(--text-primary)] border border-[var(--border-strong)]"
                    : "border border-transparent text-[var(--text-muted)] hover:text-[var(--text-primary)]"
                }`}
              >
                <Moon className="h-3.5 w-3.5" aria-hidden="true" />
                <span className="hidden sm:inline">Dark</span>
              </button>
              <button
                type="button"
                data-testid="theme-light"
                aria-pressed={theme === "light"}
                onClick={() => setTheme("light")}
                title="Light Mode"
                className={`inline-flex items-center gap-1.5 rounded-md px-1.5 py-1 sm:px-2 sm:py-1.5 text-xs font-medium transition-colors cursor-pointer whitespace-nowrap ${
                  theme === "light"
                    ? "bg-[var(--bg-surface)] text-[var(--text-primary)] border border-[var(--border-strong)]"
                    : "border border-transparent text-[var(--text-muted)] hover:text-[var(--text-primary)]"
                }`}
              >
                <Sun className="h-3.5 w-3.5" aria-hidden="true" />
                <span className="hidden sm:inline">Light</span>
              </button>
            </div>

            <button
              type="button"
              data-testid="header-download-zip"
              data-download-url={headerDownloadArtifact.url}
              data-download-filename={headerDownloadArtifact.filename}
              disabled={downloadingId !== null}
              onClick={() => handleVerifiedDownload(headerDownloadArtifact)}
              title={`${headerDownloadArtifact.filename} (${formatBytes(headerDownloadArtifact.bytes)})`}
              className="inline-flex items-center gap-1.5 rounded-lg bg-[var(--accent-fill)] px-2.5 py-1.5 sm:px-4 sm:py-2 text-xs sm:text-sm font-semibold text-[var(--accent-text)] transition-colors hover:bg-[var(--accent-hover)] disabled:opacity-60 whitespace-nowrap shrink-0 cursor-pointer focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--text-primary)]"
            >
              <Download className="h-3.5 w-3.5 sm:h-4 sm:w-4" aria-hidden="true" />
              <span className="sm:hidden">
                {downloadingId === headerDownloadArtifact.id ? "..." : "ZIP"}
              </span>
              <span className="hidden sm:inline">
                {downloadingId === headerDownloadArtifact.id
                  ? "Preparing..."
                  : "Download Bundle ZIP"}
              </span>
            </button>
          </div>
        </div>
      </header>

      <main id="top" className="mx-auto max-w-[1200px] px-4 sm:px-6 py-7 sm:py-9 space-y-11">
        {/* Hero & Summary Metrics */}
        <section className="space-y-6">
          <div className="max-w-3xl space-y-4">
            <p className="text-xs font-medium tracking-wide text-[var(--text-muted)] tabular-nums">
              Version {releaseCatalog.version}
              <span className="mx-2" aria-hidden="true">·</span>
              MIT License
              <span className="mx-2" aria-hidden="true">·</span>
              5 Workspaces in 1 WPF UI
              <span className="mx-2" aria-hidden="true">·</span>
              Portable Monochrome Studio
            </p>
            <h1 className="text-3xl sm:text-4xl font-bold tracking-tight text-[var(--text-primary)] text-balance leading-[1.15]">
              One Unified Utility: {releaseCatalog.totalModuleCount} Optimization, Cleaner &amp; Restore Modules
            </h1>
            <p className="text-[15px] sm:text-base leading-relaxed text-[var(--text-secondary)] max-w-2xl">
              <strong>Tweaks</strong> ({releaseCatalog.tweakCount}), <strong>ProTweaks</strong> ({releaseCatalog.proTweakCount}),{" "}
              <strong>Enthusiast</strong> ({ENTHUSIAST_TWEAKS.length}), <strong>Cleaner</strong> ({releaseCatalog.cleanerModuleCount}), and{" "}
              <strong>Restore Hub</strong> unified in one Monochrome Studio window with an async RunspacePool,{" "}
              <code className="font-mono text-xs text-[var(--text-primary)]">WinXutility/WinXengine/SaveUi/</code>, Full Suite Profiles, manual Windows Restore Point controls, and portable logs in{" "}
              <code className="font-mono text-xs text-[var(--text-primary)]">WinXutility/logs/WinX-Utility.log</code>.
            </p>
          </div>

          {/* 4-column quantitative proof strip */}
          <div className="grid grid-cols-2 lg:grid-cols-4 gap-px overflow-hidden border border-[var(--border-subtle)] rounded-xl bg-[var(--border-subtle)]">
            <div className="bg-[var(--bg-surface)] p-5">
              <div className="text-xs font-medium text-[var(--text-muted)]">Unified 5-in-1 Suite</div>
              <div className="mt-1.5 text-2xl font-bold tracking-tight text-[var(--text-primary)] tabular-nums">
                {releaseCatalog.totalModuleCount} modules
              </div>
              <div className="mt-1 text-xs text-[var(--text-secondary)]">
                {releaseCatalog.tweakCount} Tweaks · {releaseCatalog.proTweakCount} Pro · {ENTHUSIAST_TWEAKS.length} Enthusiast · {releaseCatalog.cleanerModuleCount} Cleaner
              </div>
            </div>
            <div className="bg-[var(--bg-surface)] p-5">
              <div className="text-xs font-medium text-[var(--text-muted)]">Engine &amp; Presets</div>
              <div className="mt-1.5 text-2xl font-bold tracking-tight text-[var(--text-primary)] tabular-nums">
                {releaseCatalog.functionCount} scripts
              </div>
              <div className="mt-1 text-xs text-[var(--text-secondary)]">
                UI-safe RunspacePool · {Object.keys(PRESET_COUNTS).length} Tweaks presets · 5 Pro · 6 Enthusiast
              </div>
            </div>
            <div className="bg-[var(--bg-surface)] p-5">
              <div className="text-xs font-medium text-[var(--text-muted)]">Restore &amp; Snapshots</div>
              <div className="mt-1.5 text-2xl font-bold tracking-tight text-[var(--text-primary)] tabular-nums">
                100% Manual
              </div>
              <div className="mt-1 text-xs text-[var(--text-secondary)]">
                Change scanner · Selective undo · .reg &amp; Restore Point
              </div>
            </div>
            <div className="bg-[var(--bg-surface)] p-5">
              <div className="text-xs font-medium text-[var(--text-muted)]">ZIP Bundle Size</div>
              <div className="mt-1.5 text-2xl font-bold tracking-tight text-[var(--text-primary)] tabular-nums">
                {formatBytes(bundleArtifact.bytes)}
              </div>
              <div className="mt-1 text-xs text-[var(--text-secondary)]">CMD + WinXutility/ (Engine · SaveUi · Icon · Logs)</div>
            </div>
          </div>
        </section>

        {/* Artifact Downloads + Browser Recompile */}
        <section id="downloads" className="space-y-6 scroll-mt-24">
          <div className="flex flex-col sm:flex-row sm:items-end sm:justify-between gap-4">
            <div>
              <h2 className="text-xl font-bold tracking-tight text-[var(--text-primary)]">
                01. Compiled Build Files &amp; Release Bundle
              </h2>
              <p className="mt-1 text-sm text-[var(--text-secondary)]">
                Download the complete ZIP bundle for immediate launch, or grab individual release artifacts below.
              </p>
            </div>
            <p className="text-xs text-[var(--text-muted)] font-mono tabular-nums">
              Target: dist/WinX-Utility.ps1
            </p>
          </div>

          {/* Mobile Stacked Cards (zero clipping / no horizontal table scroll) */}
          <div className="md:hidden divide-y divide-[var(--border-subtle)] rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
            {ARTIFACTS.map((art) => (
              <div key={`mob-${art.id}`} className="p-4 space-y-3">
                <div className="flex items-start justify-between gap-3">
                  <div className="min-w-0">
                    <div className="flex items-center gap-2 font-semibold text-[var(--text-primary)]">
                      {art.id === "bundle" ? (
                        <FolderArchive className="h-4 w-4 text-[var(--text-primary)] shrink-0" aria-hidden="true" />
                      ) : (
                        <FileCode2 className="h-4 w-4 text-[var(--text-muted)] shrink-0" aria-hidden="true" />
                      )}
                      <span className="font-mono text-[13px] truncate">{art.filename}</span>
                    </div>
                    <div className="mt-0.5 text-xs text-[var(--text-muted)]">
                      {art.kind} · <span className="font-mono tabular-nums">{formatBytes(art.bytes)}</span>
                    </div>
                  </div>
                  <button
                    type="button"
                    disabled={downloadingId !== null}
                    onClick={() => handleVerifiedDownload(art)}
                    className={`inline-flex items-center gap-1.5 rounded-lg px-3 py-1.5 text-xs font-semibold transition-colors disabled:opacity-60 whitespace-nowrap shrink-0 cursor-pointer focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--text-primary)] ${
                      art.primary
                        ? "bg-[var(--accent-fill)] text-[var(--accent-text)] hover:bg-[var(--accent-hover)]"
                        : "border border-[var(--border-subtle)] bg-[var(--bg-well)] text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)]"
                    }`}
                  >
                    <Download className="h-3.5 w-3.5" aria-hidden="true" />
                    <span>{downloadingId === art.id ? "Preparing..." : "Download"}</span>
                  </button>
                </div>
                <p className="text-xs leading-relaxed text-[var(--text-secondary)]">{art.summary}</p>
                <div className="flex items-center gap-2 text-xs text-[var(--text-muted)]">
                  <span>SHA-256:</span>
                  <code className="font-mono text-[var(--text-secondary)] tabular-nums">
                    {art.sha256.slice(0, 14)}...
                  </code>
                  <button
                    type="button"
                    aria-label={`Copy SHA-256 checksum for ${art.filename} on mobile`}
                    onClick={() => handleCopyText(`sha-mob-${art.id}`, art.sha256)}
                    title="Copy full SHA-256 checksum"
                    className="inline-flex h-6 w-6 items-center justify-center rounded-md border border-[var(--border-subtle)] bg-[var(--bg-well)] text-[var(--text-secondary)] hover:border-[var(--border-strong)] hover:text-[var(--text-primary)] transition-colors cursor-pointer"
                  >
                    {copiedId === `sha-mob-${art.id}` ? (
                      <Check className="h-3 w-3 text-[var(--text-primary)]" aria-hidden="true" />
                    ) : (
                      <Copy className="h-3 w-3" aria-hidden="true" />
                    )}
                  </button>
                </div>
              </div>
            ))}
          </div>

          <div className="hidden md:block overflow-x-auto rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
            <table className="w-full text-left border-collapse">
              <thead>
                <tr className="border-b border-[var(--border-subtle)] bg-[var(--bg-well)] text-xs font-semibold text-[var(--text-secondary)]">
                  <th className="py-3.5 px-5">File</th>
                  <th className="py-3.5 px-5">Description</th>
                  <th className="py-3.5 px-5 text-right">Size</th>
                  <th className="py-3.5 px-5">SHA-256</th>
                  <th className="py-3.5 px-5 text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[var(--border-subtle)] text-sm">
                {ARTIFACTS.map((art) => (
                  <tr key={art.id} className="hover:bg-[var(--bg-elevated)] transition-colors">
                    <td className="py-4 px-5 align-top">
                      <div className="flex items-center gap-2.5 font-semibold text-[var(--text-primary)] whitespace-nowrap">
                        {art.id === "bundle" ? (
                          <FolderArchive className="h-4 w-4 text-[var(--text-primary)] shrink-0" aria-hidden="true" />
                        ) : (
                          <FileCode2 className="h-4 w-4 text-[var(--text-muted)] shrink-0" aria-hidden="true" />
                        )}
                        <span className="font-mono text-[13px]">{art.filename}</span>
                      </div>
                      <div className="mt-1 text-xs text-[var(--text-muted)]">{art.kind}</div>
                    </td>
                    <td className="py-4 px-5 align-top text-[var(--text-secondary)] min-w-[240px] max-w-md">{art.summary}</td>
                    <td className="py-4 px-5 align-top text-right font-mono text-xs text-[var(--text-secondary)] tabular-nums whitespace-nowrap">
                      {formatBytes(art.bytes)}
                    </td>
                    <td className="py-4 px-5 align-top">
                      <div className="flex items-center gap-2">
                        <code className="font-mono text-xs text-[var(--text-secondary)] tabular-nums">
                          {art.sha256.slice(0, 14)}...
                        </code>
                        <button
                          type="button"
                          aria-label={`Copy SHA-256 checksum for ${art.filename}`}
                          onClick={() => handleCopyText(`sha-${art.id}`, art.sha256)}
                          title="Copy full SHA-256 checksum"
                          className="inline-flex h-7 w-7 items-center justify-center rounded-md border border-[var(--border-subtle)] bg-[var(--bg-well)] text-[var(--text-secondary)] hover:border-[var(--border-strong)] hover:text-[var(--text-primary)] transition-colors cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--text-primary)]"
                        >
                          {copiedId === `sha-${art.id}` ? (
                            <Check className="h-3.5 w-3.5 text-[var(--text-primary)]" aria-hidden="true" />
                          ) : (
                            <Copy className="h-3.5 w-3.5" aria-hidden="true" />
                          )}
                        </button>
                      </div>
                    </td>
                    <td className="py-4 px-5 align-top text-right">
                      <button
                        type="button"
                        disabled={downloadingId !== null}
                        onClick={() => handleVerifiedDownload(art)}
                        className={`inline-flex items-center gap-2 rounded-lg px-4 py-2 text-xs font-semibold transition-colors disabled:opacity-60 whitespace-nowrap shrink-0 cursor-pointer focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[var(--text-primary)] ${
                          art.primary
                            ? "bg-[var(--accent-fill)] text-[var(--accent-text)] hover:bg-[var(--accent-hover)]"
                            : "border border-[var(--border-subtle)] bg-[var(--bg-well)] text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)]"
                        }`}
                      >
                        <Download className="h-3.5 w-3.5" aria-hidden="true" />
                        <span>{downloadingId === art.id ? "Preparing..." : "Download"}</span>
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          {downloadError && (
            <div
              role="alert"
              className="rounded-lg border border-[var(--border-strong)] bg-[var(--bg-elevated)] px-4 py-3 text-sm text-[var(--text-primary)]"
            >
              {downloadError}
            </div>
          )}

          {copyError && (
            <div
              role="alert"
              className="rounded-lg border border-[var(--border-strong)] bg-[var(--bg-elevated)] px-4 py-3 text-sm text-[var(--text-primary)] flex items-center justify-between gap-3"
            >
              <span>{copyError}</span>
              <button
                type="button"
                aria-label="Dismiss clipboard error"
                onClick={() => setCopyError(null)}
                className="inline-flex h-6 w-6 items-center justify-center rounded text-[var(--text-muted)] hover:text-[var(--text-primary)] cursor-pointer"
              >
                <X className="h-3.5 w-3.5" aria-hidden="true" />
              </button>
            </div>
          )}

          {downloadNotice && (
            <div
              data-testid="download-verified-banner"
              aria-live="polite"
              className="rounded-lg border border-[var(--border-strong)] bg-[var(--bg-elevated)] px-4 py-3 text-sm text-[var(--text-primary)] flex flex-wrap items-center justify-between gap-3"
            >
              <div>
                <span className="font-semibold">Verified download ready:</span>{" "}
                <span className="font-mono text-xs">{downloadNotice.filename}</span>{" "}
                <span className="text-[var(--text-secondary)]">
                  ({formatBytes(downloadNotice.bytes)}
                  {downloadNotice.viaFallback ? " · Packaged via Browser Blob" : " · Verified Binary Fetch"})
                </span>
              </div>
              <div className="flex items-center gap-2">
                <code className="font-mono text-xs text-[var(--text-secondary)] tabular-nums break-all">
                  SHA-256: {downloadNotice.sha256}
                </code>
                <button
                  type="button"
                  aria-label="Dismiss download notice"
                  onClick={() => setDownloadNotice(null)}
                  className="inline-flex h-6 w-6 items-center justify-center rounded text-[var(--text-muted)] hover:text-[var(--text-primary)] cursor-pointer"
                >
                  <X className="h-3.5 w-3.5" aria-hidden="true" />
                </button>
              </div>
            </div>
          )}

          {/* Custom Version Compiler */}
          <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-6 space-y-4">
            <div className="flex flex-col lg:flex-row lg:items-center lg:justify-between gap-5">
              <div className="space-y-1">
                <h3 className="text-base font-semibold text-[var(--text-primary)]">
                  Recompile with Custom Version Stamp
                </h3>
                <p className="text-sm text-[var(--text-secondary)]">
                  Embed a custom version string or enable{" "}
                  <code className="font-mono text-xs text-[var(--text-primary)]">DEBUG</code> diagnostics, then download a fresh build.
                </p>
              </div>

              <div className="flex flex-wrap items-center gap-3">
                <label className="flex items-center gap-2 text-sm text-[var(--text-secondary)]">
                  <span className="font-medium whitespace-nowrap">Version</span>
                  <input
                    type="text"
                    value={customVersion}
                    aria-invalid={Boolean(compileError)}
                    onChange={(e) => {
                      setCustomVersion(e.target.value);
                      if (compileError) setCompileError(null);
                    }}
                    placeholder="3.2"
                    className="w-40 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-3 py-2 font-mono text-sm text-[var(--text-primary)] focus:border-[var(--border-strong)] focus:outline-none"
                  />
                </label>

                <label className="inline-flex items-center gap-2 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-3 py-2 text-sm text-[var(--text-secondary)] cursor-pointer select-none">
                  <input
                    type="checkbox"
                    checked={localCompile}
                    onChange={(e) => setLocalCompile(e.target.checked)}
                    className="h-4 w-4 rounded border-[var(--border-strong)] accent-[var(--accent-fill)]"
                  />
                  <span className="whitespace-nowrap">Debug Mode</span>
                </label>

                <button
                  type="button"
                  disabled={compilingTarget !== null}
                  onClick={() => handleCustomCompile("ps1")}
                  className="inline-flex items-center gap-2 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-4 py-2 text-sm font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] disabled:opacity-60 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
                >
                  <Hammer className="h-4 w-4" aria-hidden="true" />
                  <span>{compilingTarget === "ps1" ? "Compiling..." : "Compile & Download .ps1"}</span>
                </button>

                <button
                  type="button"
                  disabled={compilingTarget !== null}
                  onClick={() => handleCustomCompile("zip")}
                  className="inline-flex items-center gap-2 rounded-lg bg-[var(--accent-fill)] px-4 py-2 text-sm font-semibold text-[var(--accent-text)] hover:bg-[var(--accent-hover)] disabled:opacity-60 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
                >
                  <FolderArchive className="h-4 w-4" aria-hidden="true" />
                  <span>{compilingTarget === "zip" ? "Packaging..." : "Compile & Download .zip"}</span>
                </button>
              </div>
            </div>

            {compileError && (
              <div
                role="alert"
                className="rounded-lg border border-[var(--border-strong)] bg-[var(--bg-elevated)] px-4 py-3 text-sm text-[var(--text-primary)]"
              >
                {compileError}
              </div>
            )}

            {customBuildStatus && (
              <div
                data-testid="custom-build-banner"
                aria-live="polite"
                className="rounded-lg border border-[var(--border-strong)] bg-[var(--bg-elevated)] px-4 py-3 text-sm text-[var(--text-primary)] flex flex-wrap items-center justify-between gap-3"
              >
                <div>
                  <span className="font-semibold">Compiled successfully:</span>{" "}
                  <span className="font-mono text-xs">{customBuildStatus.filename}</span>{" "}
                  <span className="text-[var(--text-secondary)]">
                    ({formatBytes(customBuildStatus.bytes)} · Debug Mode: {customBuildStatus.localCompile ? "Enabled" : "Disabled"})
                  </span>
                </div>
                <div className="flex items-center gap-2">
                  <code className="font-mono text-xs text-[var(--text-secondary)] tabular-nums break-all">
                    SHA-256: {customBuildStatus.sha256}
                  </code>
                  <button
                    type="button"
                    aria-label="Dismiss compile notice"
                    onClick={() => setCustomBuildStatus(null)}
                    className="inline-flex h-6 w-6 items-center justify-center rounded text-[var(--text-muted)] hover:text-[var(--text-primary)] cursor-pointer"
                  >
                    <X className="h-3.5 w-3.5" aria-hidden="true" />
                  </button>
                </div>
              </div>
            )}
          </div>

          {/* Raw Source Code Archive (GitHub-Ready) */}
          <div
            data-testid="source-download-card"
            className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-6 flex flex-col lg:flex-row lg:items-center lg:justify-between gap-5"
          >
            <div className="space-y-1.5 min-w-0">
              <div className="flex flex-wrap items-center gap-2">
                <Code2 className="h-4 w-4 text-[var(--text-primary)] shrink-0" aria-hidden="true" />
                <h3 className="text-base font-semibold text-[var(--text-primary)]">
                  Download Raw Source Code (GitHub-Ready)
                </h3>
                <span className="font-mono text-xs text-[var(--text-muted)] tabular-nums">
                  {sourceArtifact.filename}
                  {sourceInfo ? ` · ${formatBytes(sourceInfo.bytes)}` : ""}
                </span>
              </div>
              <p className="text-sm text-[var(--text-secondary)] max-w-2xl">
                Full unbundled repository source (<code className="font-mono text-xs text-[var(--text-primary)]">src/</code>,{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">workbench/</code>,{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">scripts/</code>,{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">.github/</code>,{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">README.md</code>, and{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">LICENSE</code>) ready to extract and upload directly to GitHub.
              </p>
              {sourceInfo && (
                <div className="flex items-center gap-2 text-xs text-[var(--text-muted)]">
                  <span>SHA-256:</span>
                  <code className="font-mono text-[var(--text-secondary)] tabular-nums">
                    {sourceInfo.sha256.slice(0, 14)}...
                  </code>
                  <button
                    type="button"
                    aria-label="Copy SHA-256 checksum for WinX-Utility-Source.zip"
                    onClick={() => handleCopyText("sha-source", sourceInfo.sha256)}
                    title="Copy full SHA-256 checksum"
                    className="inline-flex h-6 w-6 items-center justify-center rounded-md border border-[var(--border-subtle)] bg-[var(--bg-well)] text-[var(--text-secondary)] hover:border-[var(--border-strong)] hover:text-[var(--text-primary)] transition-colors cursor-pointer"
                  >
                    {copiedId === "sha-source" ? (
                      <Check className="h-3 w-3 text-[var(--text-primary)]" aria-hidden="true" />
                    ) : (
                      <Copy className="h-3 w-3" aria-hidden="true" />
                    )}
                  </button>
                </div>
              )}
            </div>

            <div className="flex flex-wrap items-center gap-3 shrink-0">
              <button
                type="button"
                data-testid="download-source-zip"
                disabled={downloadingId !== null}
                onClick={() => handleVerifiedDownload(sourceArtifact)}
                className="inline-flex items-center gap-2 rounded-lg bg-[var(--accent-fill)] px-4 py-2 text-sm font-semibold text-[var(--accent-text)] hover:bg-[var(--accent-hover)] disabled:opacity-60 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
              >
                <Download className="h-4 w-4" aria-hidden="true" />
                <span>
                  {downloadingId === "source" ? "Preparing Source..." : "Download Source Code (.zip)"}
                </span>
              </button>
            </div>
          </div>
        </section>

        {/* Quick Launch, Offline CMD & Native .exe Launcher Section */}
        <section id="launcher" className="space-y-6 scroll-mt-24">
          <div className="flex flex-col lg:flex-row lg:items-end lg:justify-between gap-4">
            <div>
              <h2 className="text-xl font-bold tracking-tight text-[var(--text-primary)]">
                02. Quick Launch &amp; Portable CMD Launcher
              </h2>
              <p className="mt-1 text-sm text-[var(--text-secondary)]">
                Use the offline <code className="font-mono text-xs text-[var(--text-primary)]">WinX-Launcher.cmd</code> alongside{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">WinXutility/</code>, or run directly via{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">run.ps1</code> (PS 5.1 / PS 7 handoff &amp; UAC).
              </p>
            </div>

            <div
              role="tablist"
              aria-label="Select launcher method"
              className="inline-flex flex-wrap items-center gap-1 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-well)] p-1 shrink-0"
            >
              {[
                { id: "cmd" as const, label: "CMD Portable Launcher" },
                { id: "oneliner" as const, label: "PowerShell One-Liner" },
              ].map((tab) => (
                <button
                  key={tab.id}
                  type="button"
                  role="tab"
                  data-testid={`launcher-tab-${tab.id}`}
                  aria-selected={launcherTab === tab.id}
                  onClick={() => setLauncherTab(tab.id)}
                  className={`rounded-lg px-3 py-1.5 text-xs font-semibold transition-colors whitespace-nowrap cursor-pointer ${
                    launcherTab === tab.id
                      ? "bg-[var(--accent-fill)] text-[var(--accent-text)]"
                      : "text-[var(--text-secondary)] hover:text-[var(--text-primary)] hover:bg-[var(--bg-surface)]"
                  }`}
                >
                  {tab.label}
                </button>
              ))}
            </div>
          </div>

          {launcherTab === "oneliner" && (
            <div className="space-y-4">
              <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
                <div className="flex flex-wrap items-center gap-1.5" role="group" aria-label="Select launch mode">
                  {(
                    [
                      { id: "gui", label: "GUI (Default)" },
                      { id: "standard", label: "Preset: Standard" },
                      { id: "minimal", label: "Preset: Minimal" },
                      { id: "advanced", label: "Preset: Advanced" },
                      { id: "offline", label: "Offline Mode" },
                      { id: "dryrun", label: "Dry-Run Simulation" },
                    ] as const
                  ).map((mode) => (
                    <button
                      key={mode.id}
                      type="button"
                      data-testid={`launch-mode-${mode.id}`}
                      aria-pressed={quickLaunchMode === mode.id}
                      onClick={() => setQuickLaunchMode(mode.id)}
                      className={`rounded-md px-3 py-1.5 text-xs font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                        quickLaunchMode === mode.id
                          ? "bg-[var(--bg-well)] text-[var(--text-primary)] border border-[var(--border-strong)]"
                          : "border border-transparent text-[var(--text-muted)] hover:text-[var(--text-primary)]"
                      }`}
                    >
                      {mode.label}
                    </button>
                  ))}
                </div>

                <div className="flex flex-wrap items-center gap-2 shrink-0">
                  <button
                    type="button"
                    data-testid="copy-quick-launch"
                    onClick={() => handleCopyText("quick-launch", quickLaunchCommand)}
                    className="inline-flex items-center gap-2 rounded-lg bg-[var(--accent-fill)] px-4 py-2 text-xs font-semibold text-[var(--accent-text)] hover:bg-[var(--accent-hover)] transition-colors whitespace-nowrap shrink-0 cursor-pointer"
                  >
                    {copiedId === "quick-launch" ? (
                      <>
                        <Check className="h-3.5 w-3.5" aria-hidden="true" />
                        <span>Copied</span>
                      </>
                    ) : (
                      <>
                        <Terminal className="h-3.5 w-3.5" aria-hidden="true" />
                        <span>Copy Command</span>
                      </>
                    )}
                  </button>
                  {runArtifact && (
                    <button
                      type="button"
                      disabled={downloadingId !== null}
                      onClick={() => handleVerifiedDownload(runArtifact)}
                      className="inline-flex items-center gap-2 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-4 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] disabled:opacity-60 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
                    >
                      <Download className="h-3.5 w-3.5" aria-hidden="true" />
                      <span>{downloadingId === runArtifact.id ? "Preparing..." : "Download run.ps1"}</span>
                    </button>
                  )}
                </div>
              </div>

              <div className="overflow-hidden rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-code)] text-[#f4f4f5]">
                <div className="flex items-center justify-between border-b border-[#27272a] px-5 py-3 text-xs text-[#a1a1aa]">
                  <span className="font-mono">Windows Terminal / PowerShell (Admin or Non-Admin)</span>
                  <span className="tabular-nums">PS 5.1 &amp; PS 7 Ready · Auto-UAC</span>
                </div>
                <pre className="overflow-x-auto p-5 text-[13px] leading-relaxed font-mono text-[#fafafa]">
                  <code data-testid="quick-launch-command">{quickLaunchCommand}</code>
                </pre>
              </div>
            </div>
          )}

          {launcherTab === "cmd" && (
            <div className="space-y-4">
              <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-3 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
                <div className="flex items-start gap-3 min-w-0 flex-1">
                  <img
                    src={icoPreviewSrc}
                    alt="WinX Launcher Shortcut Icon"
                    width={40}
                    height={40}
                    className="h-10 w-10 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] object-contain shrink-0"
                  />
                  <p className="text-xs text-[var(--text-secondary)] leading-relaxed">
                    Keeps <code className="font-mono text-[var(--text-primary)]">WinX-Launcher.cmd</code> outside alongside{" "}
                    <code className="font-mono text-[var(--text-primary)]">WinXutility/</code> (
                    <code className="font-mono text-[var(--text-primary)]">WinXengine/WinX-Utility.ps1</code> +{" "}
                    <code className="font-mono text-[var(--text-primary)]">SaveUi/</code>,{" "}
                    <code className="font-mono text-[var(--text-primary)]">WinXicon/WinX.ico</code>,{" "}
                    <code className="font-mono text-[var(--text-primary)]">logs/</code>), hands off setup to hidden <code className="font-mono text-[var(--text-primary)]">wscript.exe</code>, locally compiles <code className="font-mono text-[var(--text-primary)]">WinX Launcher.exe</code> via Windows built-in <code className="font-mono text-[var(--text-primary)]">.NET csc.exe</code> (zero Python, zero prebuilt EXE in ZIP) with black-background <code className="font-mono text-[var(--text-primary)]">WinX.ico</code> embedded inside, and opens classic PowerShell (<code className="font-mono text-[var(--text-primary)]">conhost.exe</code>) while keeping its icon &amp; relative path even when renamed, moved, or re-zipped.
                  </p>
                </div>
                <div className="flex flex-wrap items-center gap-2 w-full lg:w-auto lg:shrink-0">
                  <button
                    type="button"
                    onClick={() => handleCopyText("cmd-code", releaseCatalog.launcherScript)}
                    className="inline-flex items-center gap-2 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-4 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] transition-colors whitespace-nowrap shrink-0 cursor-pointer"
                  >
                    {copiedId === "cmd-code" ? (
                      <>
                        <Check className="h-3.5 w-3.5 text-[var(--text-primary)]" aria-hidden="true" />
                        <span>Copied</span>
                      </>
                    ) : (
                      <>
                        <Copy className="h-3.5 w-3.5" aria-hidden="true" />
                        <span>Copy CMD Script</span>
                      </>
                    )}
                  </button>
                  {icoArtifact && (
                    <button
                      type="button"
                      data-testid="download-launcher-ico"
                      disabled={downloadingId !== null}
                      onClick={() => handleVerifiedDownload(icoArtifact)}
                      className="inline-flex items-center gap-2 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-4 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] disabled:opacity-60 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
                    >
                      <Download className="h-3.5 w-3.5" aria-hidden="true" />
                      <span>{downloadingId === icoArtifact.id ? "Preparing..." : "Download WinX.ico"}</span>
                    </button>
                  )}
                  {cmdArtifact && (
                    <button
                      type="button"
                      disabled={downloadingId !== null}
                      onClick={() => handleVerifiedDownload(cmdArtifact)}
                      className="inline-flex items-center gap-2 rounded-lg bg-[var(--accent-fill)] px-4 py-2 text-xs font-semibold text-[var(--accent-text)] hover:bg-[var(--accent-hover)] disabled:opacity-60 transition-colors whitespace-nowrap shrink-0 cursor-pointer"
                    >
                      <Download className="h-3.5 w-3.5" aria-hidden="true" />
                      <span>{downloadingId === cmdArtifact.id ? "Preparing..." : "Download WinX-Launcher.cmd"}</span>
                    </button>
                  )}
                </div>
              </div>

              <div className="overflow-hidden rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-code)] text-[#f4f4f5]">
                <div className="flex items-center justify-between border-b border-[#27272a] px-5 py-3 text-xs text-[#a1a1aa]">
                  <span className="font-mono">WinX-Launcher.cmd</span>
                  <span className="tabular-nums">Target: WinXutility\WinXengine\WinX-Utility.ps1 · WinX Launcher.exe (embedded WinX.ico)</span>
                </div>
                <pre className="overflow-x-auto p-5 text-[13px] leading-relaxed font-mono text-[#fafafa]">
                  <code>{releaseCatalog.launcherScript}</code>
                </pre>
              </div>
            </div>
          )}
        </section>

        {/* Unified 5-in-1 Catalog Browser */}
        <section id="catalog" className="space-y-6 scroll-mt-24">
          <div className="flex flex-col lg:flex-row lg:items-end lg:justify-between gap-4">
            <div>
              <h2 className="text-xl font-bold tracking-tight text-[var(--text-primary)]">
                03. Unified Catalog ({releaseCatalog.totalModuleCount} Modules + Restore Hub)
              </h2>
              <p className="mt-1 text-sm text-[var(--text-secondary)]">
                Browse every module across all 5 integrated workspaces inside Monochrome Studio.
              </p>
            </div>
            <div className="text-xs font-medium text-[var(--text-muted)] tabular-nums">
              {catalogTab === "legacy" && `Showing ${filteredTweaks.length} of ${TWEAKS.length} Tweaks`}
              {catalogTab === "pro" && `Showing ${filteredProTweaks.length} of ${PRO_TWEAKS.length} ProTweaks`}
              {catalogTab === "enthusiast" && `Showing ${filteredEnthusiastTweaks.length} of ${ENTHUSIAST_TWEAKS.length} Enthusiast tweaks`}
              {catalogTab === "cleaner" && `Showing ${filteredCleanerModules.length} of ${CLEANER_MODULES.length} Cleaner modules`}
              {catalogTab === "restore" && `Showing ${filteredRestoreCapabilities.length} of ${RESTORE_CAPABILITIES.length} Restore Hub capabilities`}
            </div>
          </div>

          {/* Unified Workspace Tab Switcher */}
          <div
            role="tablist"
            aria-label="Select utility workspace"
            className="inline-flex flex-wrap items-center gap-1 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-well)] p-1"
          >
            {[
              { id: "legacy" as const, label: `Tweaks (${TWEAKS.length})` },
              { id: "pro" as const, label: `ProTweaks (${PRO_TWEAKS.length})` },
              { id: "enthusiast" as const, label: `Enthusiast (${ENTHUSIAST_TWEAKS.length})` },
              { id: "cleaner" as const, label: `Cleaner (${CLEANER_MODULES.length})` },
              { id: "restore" as const, label: `Restore (${RESTORE_CAPABILITIES.length})` },
            ].map((tab) => (
              <button
                key={tab.id}
                type="button"
                role="tab"
                data-testid={`catalog-tab-${tab.id}`}
                aria-selected={catalogTab === tab.id}
                onClick={() => {
                  setCatalogTab(tab.id);
                  setSearchQuery("");
                }}
                className={`rounded-lg px-3.5 py-2 text-xs sm:text-sm font-semibold transition-colors whitespace-nowrap cursor-pointer ${
                  catalogTab === tab.id
                    ? "bg-[var(--accent-fill)] text-[var(--accent-text)]"
                    : "text-[var(--text-secondary)] hover:text-[var(--text-primary)] hover:bg-[var(--bg-surface)]"
                }`}
              >
                {tab.label}
              </button>
            ))}
          </div>

          {/* Search & Filter Toolbar */}
          <div className="flex flex-col md:flex-row md:items-center justify-between gap-3 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-4">
            <div className="relative flex-1 min-w-0">
              <Search
                className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[var(--text-muted)]"
                aria-hidden="true"
              />
              <input
                type="text"
                aria-label="Search catalog modules"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder={
                  catalogTab === "legacy"
                    ? "Search tweak name, description, or key..."
                    : catalogTab === "pro"
                    ? "Search ProTweaks name, registry key, or target..."
                    : catalogTab === "enthusiast"
                    ? "Search Enthusiast module, bcdedit/fsutil command, or registry path..."
                    : catalogTab === "cleaner"
                    ? "Search cleaner module or target path..."
                    : "Search Restore Hub capabilities or Windows Restore Point..."
                }
                className={`w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] pl-9 ${
                  searchQuery ? "pr-9" : "pr-3"
                } py-2 text-sm text-[var(--text-primary)] placeholder:text-[var(--text-muted)] focus:border-[var(--border-strong)] focus:outline-none`}
              />
              {searchQuery && (
                <button
                  type="button"
                  aria-label="Clear search"
                  onClick={() => setSearchQuery("")}
                  className="absolute right-2.5 top-1/2 -translate-y-1/2 inline-flex h-5 w-5 items-center justify-center rounded text-[var(--text-muted)] hover:text-[var(--text-primary)] cursor-pointer focus-visible:outline-2 focus-visible:outline-[var(--text-primary)]"
                >
                  <X className="h-3.5 w-3.5" aria-hidden="true" />
                </button>
              )}
            </div>

            {catalogTab === "legacy" && (
              <div className="flex flex-wrap items-center gap-2 min-w-0">
                <div className="flex flex-wrap sm:inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] p-1 max-w-full">
                  {["All", "Minimal", "Standard", "Advanced"].map((presetName) => (
                    <button
                      key={presetName}
                      type="button"
                      onClick={() => setSelectedPreset(presetName)}
                      className={`rounded-md px-2.5 sm:px-3 py-1.5 text-xs font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                        selectedPreset === presetName
                          ? "bg-[var(--bg-surface)] text-[var(--text-primary)] border border-[var(--border-strong)]"
                          : "border border-transparent text-[var(--text-muted)] hover:text-[var(--text-primary)]"
                      }`}
                    >
                      {presetName}
                    </button>
                  ))}
                </div>

                <select
                  aria-label="Filter tweak category"
                  value={selectedCategory}
                  onChange={(e) => setSelectedCategory(e.target.value)}
                  className="max-w-full rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-3 py-2 text-xs font-medium text-[var(--text-primary)] focus:border-[var(--border-strong)] focus:outline-none"
                >
                  <option value="All">All Categories</option>
                  {categories.map((cat) => (
                    <option key={cat} value={cat}>
                      {cat}
                    </option>
                  ))}
                </select>
              </div>
            )}

            {catalogTab === "pro" && (
              <div className="flex flex-wrap sm:inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] p-1 max-w-full">
                {["All", "CPU", "GPU", "PCI", "MEM", "NET", "IFEO"].map((cat) => (
                  <button
                    key={cat}
                    type="button"
                    onClick={() => setProCategory(cat)}
                    className={`rounded-md px-2.5 py-1.5 text-xs font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                      proCategory === cat
                        ? "bg-[var(--bg-surface)] text-[var(--text-primary)] border border-[var(--border-strong)]"
                        : "border border-transparent text-[var(--text-muted)] hover:text-[var(--text-primary)]"
                    }`}
                  >
                    {cat}
                  </button>
                ))}
              </div>
            )}

            {catalogTab === "enthusiast" && (
              <div className="flex flex-wrap sm:inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] p-1 max-w-full">
                {["All", "KERNEL", "NET", "STORAGE", "INPUT", "GPU"].map((cat) => (
                  <button
                    key={cat}
                    type="button"
                    data-testid={`enthusiast-cat-${cat.toLowerCase()}`}
                    onClick={() => setEnthusiastCategory(cat)}
                    className={`rounded-md px-2.5 py-1.5 text-xs font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                      enthusiastCategory === cat
                        ? "bg-[var(--bg-surface)] text-[var(--text-primary)] border border-[var(--border-strong)]"
                        : "border border-transparent text-[var(--text-muted)] hover:text-[var(--text-primary)]"
                    }`}
                  >
                    {cat}
                  </button>
                ))}
              </div>
            )}

            {catalogTab === "cleaner" && (
              <div className="flex flex-wrap items-center gap-2 min-w-0">
                <div className="flex flex-wrap sm:inline-flex items-center gap-1 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] p-1 max-w-full">
                  {[
                    { id: "all", label: "All" },
                    { id: "system", label: "System" },
                    { id: "browsers", label: "Browsers" },
                    { id: "privacy", label: "Privacy" },
                    { id: "maintenance", label: "SSD" },
                  ].map((cat) => (
                    <button
                      key={cat.id}
                      type="button"
                      onClick={() => setCleanerCategory(cat.id)}
                      className={`rounded-md px-2.5 py-1.5 text-xs font-medium transition-colors whitespace-nowrap shrink-0 cursor-pointer ${
                        cleanerCategory === cat.id
                          ? "bg-[var(--bg-surface)] text-[var(--text-primary)] border border-[var(--border-strong)]"
                          : "border border-transparent text-[var(--text-muted)] hover:text-[var(--text-primary)]"
                      }`}
                    >
                      {cat.label}
                    </button>
                  ))}
                </div>
              </div>
            )}
          </div>

          {/* Interactive Full Suite Profile Builder Bar */}
          <div
            data-testid="profile-builder-bar"
            className="flex flex-col lg:flex-row lg:items-center justify-between gap-3 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-4 py-3"
          >
            <div className="space-y-0.5 min-w-0">
              <div className="text-xs font-semibold text-[var(--text-primary)]">
                Full Suite Profile Builder{" "}
                <span className="font-mono text-[var(--text-muted)] tabular-nums">
                  ({totalProfileModules} selected)
                </span>
              </div>
              <div
                data-testid="profile-builder-counts"
                className="text-xs font-mono text-[var(--text-secondary)] tabular-nums break-words"
              >
                {selectedTweaksBreakdown.selectedTweaks.length + selectedTweaksBreakdown.selectedToggles.length} Tweaks ·{" "}
                {selectedProIds.length} ProTweaks · {selectedEnthusiastIds.length} Enthusiast ·{" "}
                {selectedCleanerIds.length} Cleaner
              </div>
            </div>

            <div className="flex flex-wrap items-center gap-2 w-full lg:w-auto lg:shrink-0">
              {catalogTab !== "restore" && (
                <>
                  <button
                    type="button"
                    data-testid="catalog-select-visible"
                    onClick={handleSelectVisibleWorkspace}
                    className="rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-3 py-1.5 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] transition-colors whitespace-nowrap cursor-pointer"
                  >
                    Select Visible
                  </button>
                  <button
                    type="button"
                    data-testid="catalog-clear-tab"
                    onClick={handleClearActiveWorkspace}
                    className="rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-3 py-1.5 text-xs font-medium text-[var(--text-secondary)] hover:border-[var(--border-strong)] hover:text-[var(--text-primary)] transition-colors whitespace-nowrap cursor-pointer"
                  >
                    Clear Tab
                  </button>
                </>
              )}
              {totalProfileModules > 0 && (
                <button
                  type="button"
                  data-testid="profile-clear-all"
                  onClick={handleClearAllProfileSelections}
                  className="rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-3 py-1.5 text-xs font-medium text-[var(--text-secondary)] hover:border-[var(--border-strong)] hover:text-[var(--text-primary)] transition-colors whitespace-nowrap cursor-pointer"
                >
                  Clear All
                </button>
              )}
              <button
                type="button"
                data-testid="copy-full-profile-cli"
                onClick={() => handleCopyText("full-profile-cli", fullProfileCliCommand)}
                className="inline-flex items-center gap-1.5 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-3 py-1.5 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] transition-colors whitespace-nowrap cursor-pointer"
              >
                {copiedId === "full-profile-cli" ? (
                  <>
                    <Check className="h-3.5 w-3.5" aria-hidden="true" />
                    <span>Copied CLI</span>
                  </>
                ) : (
                  <>
                    <Terminal className="h-3.5 w-3.5" aria-hidden="true" />
                    <span>Copy Headless CLI</span>
                  </>
                )}
              </button>
              <button
                type="button"
                data-testid="export-full-profile"
                onClick={handleDownloadFullProfile}
                className="inline-flex items-center gap-1.5 rounded-lg bg-[var(--accent-fill)] px-3.5 py-1.5 text-xs font-semibold text-[var(--accent-text)] hover:bg-[var(--accent-hover)] transition-colors whitespace-nowrap cursor-pointer"
              >
                <Download className="h-3.5 w-3.5" aria-hidden="true" />
                <span>Download Profile (.json)</span>
              </button>
            </div>
          </div>

          {profileExportStatus && (
            <div
              role="status"
              data-testid="profile-export-notice"
              aria-live="polite"
              className="rounded-lg border border-[var(--border-strong)] bg-[var(--bg-elevated)] px-4 py-2.5 text-xs text-[var(--text-primary)] flex flex-wrap items-center justify-between gap-3"
            >
              <div>
                <span className="font-semibold">Exported:</span>{" "}
                <span className="font-mono">{profileExportStatus.filename}</span>{" "}
                <span className="text-[var(--text-secondary)]">
                  ({formatBytes(profileExportStatus.bytes)} · {profileExportStatus.summary}) · Run with{" "}
                  <code className="font-mono text-[var(--text-primary)]">-FullProfile .\{profileExportStatus.filename}</code>
                </span>
              </div>
              <button
                type="button"
                aria-label="Dismiss profile export notice"
                onClick={() => setProfileExportStatus(null)}
                className="inline-flex h-5 w-5 items-center justify-center rounded text-[var(--text-muted)] hover:text-[var(--text-primary)] cursor-pointer"
              >
                <X className="h-3.5 w-3.5" aria-hidden="true" />
              </button>
            </div>
          )}

          {catalogTab === "legacy" && (
            <>
              {filteredTweaks.length === 0 ? (
                <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-10 text-center space-y-3">
                  <p className="text-sm font-medium text-[var(--text-primary)]">
                    No tweaks match the current filter.
                  </p>
                  <p className="text-xs text-[var(--text-muted)]">
                    Adjust your search query, preset, or category to view the full list again.
                  </p>
                  <button
                    type="button"
                    onClick={() => {
                      setSearchQuery("");
                      setSelectedPreset("All");
                      setSelectedCategory("All");
                    }}
                    className="inline-flex items-center rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-4 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] transition-colors cursor-pointer"
                  >
                    Reset Filters
                  </button>
                </div>
              ) : (
                <div className="overflow-x-auto rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
                  <table className="w-full text-left border-collapse">
                    <thead>
                      <tr className="border-b border-[var(--border-subtle)] bg-[var(--bg-well)] text-xs font-semibold text-[var(--text-secondary)]">
                        <th className="py-3 pl-4 pr-2 w-10">
                          <input
                            type="checkbox"
                            aria-label="Select all visible Tweaks"
                            checked={
                              filteredTweaks.length > 0 &&
                              filteredTweaks.every((item) => selectedTweakKeys.includes(item.key))
                            }
                            onChange={(e) => {
                              const visibleKeys = filteredTweaks.map((item) => item.key);
                              setSelectedTweakKeys((prev) =>
                                e.target.checked
                                  ? mergeSelectionItems(prev, visibleKeys)
                                  : excludeSelectionItems(prev, visibleKeys)
                              );
                            }}
                            className="h-4 w-4 rounded border border-[var(--border-subtle)] accent-[var(--accent-fill)] cursor-pointer"
                          />
                        </th>
                        <th className="py-3 px-4">Tweak Name</th>
                        <th className="py-3 px-4">Category &amp; Type</th>
                        <th className="py-3 px-4">Description</th>
                        <th className="py-3 px-4">Mechanism</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[var(--border-subtle)] text-sm">
                      {filteredTweaks.map((item) => {
                        const mechanisms = [
                          item.hasRegistry ? "Registry" : null,
                          item.hasService ? "Service" : null,
                          item.hasScript ? "Script" : null,
                        ].filter(Boolean);
                        const isChecked = selectedTweakKeys.includes(item.key);

                        return (
                          <tr
                            key={item.key}
                            className={`transition-colors ${
                              isChecked ? "bg-[var(--bg-elevated)]" : "hover:bg-[var(--bg-elevated)]"
                            }`}
                          >
                            <td className="py-3.5 pl-4 pr-2 align-top">
                              <input
                                type="checkbox"
                                aria-label={`Select tweak ${item.content}`}
                                checked={isChecked}
                                onChange={() =>
                                  setSelectedTweakKeys((prev) => toggleSelectionItem(prev, item.key))
                                }
                                className="mt-0.5 h-4 w-4 rounded border border-[var(--border-subtle)] accent-[var(--accent-fill)] cursor-pointer"
                              />
                            </td>
                            <td className="py-3.5 px-4 align-top">
                              <div className="font-semibold text-[var(--text-primary)]">{item.content}</div>
                              <div className="mt-0.5 font-mono text-xs text-[var(--text-muted)]">{item.key}</div>
                            </td>
                            <td className="py-3.5 px-4 align-top text-xs text-[var(--text-secondary)] whitespace-nowrap">
                              <div className="font-medium text-[var(--text-primary)]">{item.category}</div>
                              <div className="mt-0.5 text-[var(--text-muted)]">
                                {item.type}
                                {item.presets.length > 0 ? ` · ${item.presets.join(", ")}` : ""}
                              </div>
                            </td>
                            <td className="py-3.5 px-4 align-top text-[var(--text-secondary)] min-w-[240px]">
                              <div className="max-w-md break-words [overflow-wrap:anywhere]">
                                {item.description}
                              </div>
                            </td>
                            <td className="py-3.5 px-4 align-top text-xs font-mono text-[var(--text-secondary)] whitespace-nowrap">
                              {mechanisms.length > 0 ? mechanisms.join(" · ") : "UI Action"}
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              )}
            </>
          )}

          {catalogTab === "pro" && (
            <div className="space-y-4">
              <div
                data-testid="pro-specs-strip"
                className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-px overflow-hidden rounded-xl border border-[var(--border-subtle)] bg-[var(--border-subtle)]"
              >
                <div className="bg-[var(--bg-surface)] px-4 py-3">
                  <div className="text-[11px] font-medium text-[var(--text-muted)]">Target OS &amp; Chassis</div>
                  <div className="mt-0.5 text-xs font-semibold text-[var(--text-primary)]">
                    Win 10 &amp; 11 (24H2 / 26H2) · Desktop / Laptop
                  </div>
                </div>
                <div className="bg-[var(--bg-surface)] px-4 py-3">
                  <div className="text-[11px] font-medium text-[var(--text-muted)]">CPU &amp; Memory Matrix</div>
                  <div className="mt-0.5 text-xs font-semibold text-[var(--text-primary)]">
                    Hybrid P+E / Uniform · &le;16 GB vs &ge;24 GB RAM
                  </div>
                </div>
                <div className="bg-[var(--bg-surface)] px-4 py-3">
                  <div className="text-[11px] font-medium text-[var(--text-muted)]">GPU &amp; HAGS Spec</div>
                  <div className="mt-0.5 text-xs font-semibold text-[var(--text-primary)]">
                    MUX Direct / Optimus / iGPU · VRAM Threshold
                  </div>
                </div>
                <div className="bg-[var(--bg-surface)] px-4 py-3">
                  <div className="text-[11px] font-medium text-[var(--text-muted)]">Bus &amp; Device Audit</div>
                  <div className="mt-0.5 text-xs font-semibold text-[var(--text-primary)]">
                    PCIe MSI/IRQ Affinity · USB/HID · Active NICs
                  </div>
                </div>
              </div>

              <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] px-4 py-2.5 text-xs">
                <div className="flex flex-wrap items-center gap-3">
                  <label className="inline-flex items-center gap-2 font-medium text-[var(--text-secondary)]">
                    <span>Win32Priority:</span>
                    <select
                      aria-label="Profile Win32PrioritySeparation"
                      data-testid="pro-win32priority-select"
                      value={profileWin32Priority}
                      onChange={(e) => setProfileWin32Priority(e.target.value as Win32PriorityOption)}
                      className="rounded-md border border-[var(--border-subtle)] bg-[var(--bg-well)] px-2.5 py-1 font-mono text-xs text-[var(--text-primary)] focus:border-[var(--border-strong)] focus:outline-none"
                    >
                      <option value="0x26">0x26 (Balanced Gaming)</option>
                      <option value="0x2A">0x2A (Short Fixed Latency)</option>
                      <option value="0x28">0x28 (Max Short Variable)</option>
                      <option value="0x02">0x02 (Windows Default)</option>
                    </select>
                  </label>
                  <label className="inline-flex items-center gap-2 font-medium text-[var(--text-secondary)] cursor-pointer select-none">
                    <input
                      type="checkbox"
                      data-testid="pro-hags-disabled-toggle"
                      checked={profileHagsDisabled}
                      onChange={(e) => setProfileHagsDisabled(e.target.checked)}
                      className="h-4 w-4 rounded border border-[var(--border-subtle)] accent-[var(--accent-fill)] cursor-pointer"
                    />
                    <span>Disable HAGS in exported profile</span>
                  </label>
                </div>
                <span className="font-mono text-[var(--text-muted)]">
                  Applied via -FullProfile or -ProPreset auto/pc-max
                </span>
              </div>

              {filteredProTweaks.length === 0 ? (
                <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-10 text-center space-y-3">
                  <p className="text-sm font-medium text-[var(--text-primary)]">
                    No ProTweaks modules match the current filter.
                  </p>
                  <button
                    type="button"
                    onClick={() => {
                      setSearchQuery("");
                      setProCategory("All");
                    }}
                    className="inline-flex items-center rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-4 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] transition-colors cursor-pointer"
                  >
                    Reset Filters
                  </button>
                </div>
              ) : (
                <div className="overflow-x-auto rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
                  <table className="w-full text-left border-collapse">
                    <thead>
                      <tr className="border-b border-[var(--border-subtle)] bg-[var(--bg-well)] text-xs font-semibold text-[var(--text-secondary)]">
                        <th className="py-3 pl-4 pr-2 w-10">
                          <input
                            type="checkbox"
                            aria-label="Select all visible ProTweaks"
                            checked={
                              filteredProTweaks.length > 0 &&
                              filteredProTweaks.every((item) => selectedProIds.includes(item.id))
                            }
                            onChange={(e) => {
                              const visibleIds = filteredProTweaks.map((item) => item.id);
                              setSelectedProIds((prev) =>
                                e.target.checked
                                  ? mergeSelectionItems(prev, visibleIds)
                                  : excludeSelectionItems(prev, visibleIds)
                              );
                            }}
                            className="h-4 w-4 rounded border border-[var(--border-subtle)] accent-[var(--accent-fill)] cursor-pointer"
                          />
                        </th>
                        <th className="py-3 px-4">ID</th>
                        <th className="py-3 px-4">Low-Latency Optimization</th>
                        <th className="py-3 px-4">Domain</th>
                        <th className="py-3 px-4">Target &amp; Restore</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[var(--border-subtle)] text-sm">
                      {filteredProTweaks.map((item) => {
                        const isChecked = selectedProIds.includes(item.id);
                        return (
                          <tr
                            key={item.id}
                            className={`transition-colors ${
                              isChecked ? "bg-[var(--bg-elevated)]" : "hover:bg-[var(--bg-elevated)]"
                            }`}
                          >
                            <td className="py-3.5 pl-4 pr-2 align-top">
                              <input
                                type="checkbox"
                                aria-label={`Select ProTweak ${item.id} ${item.title}`}
                                checked={isChecked}
                                onChange={() =>
                                  setSelectedProIds((prev) => toggleSelectionItem(prev, item.id))
                                }
                                className="mt-0.5 h-4 w-4 rounded border border-[var(--border-subtle)] accent-[var(--accent-fill)] cursor-pointer"
                              />
                            </td>
                            <td className="py-3.5 px-4 align-top font-mono text-xs text-[var(--text-muted)] tabular-nums">
                              {item.id}
                            </td>
                            <td className="py-3.5 px-4 align-top font-semibold text-[var(--text-primary)]">
                              {item.title}
                            </td>
                            <td className="py-3.5 px-4 align-top font-mono text-xs text-[var(--text-secondary)] whitespace-nowrap">
                              {item.category}
                            </td>
                            <td className="py-3.5 px-4 align-top text-xs text-[var(--text-secondary)]">
                              <div className="max-w-lg break-words [overflow-wrap:anywhere]">
                                <div className="font-mono text-[var(--text-primary)]">{item.target}</div>
                                <div className="mt-1 text-[var(--text-muted)]">{item.restore}</div>
                              </div>
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          )}

          {catalogTab === "enthusiast" && (
            <div className="space-y-4">
              <div
                data-testid="enthusiast-specs-strip"
                className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-px overflow-hidden rounded-xl border border-[var(--border-subtle)] bg-[var(--border-subtle)]"
              >
                <div className="bg-[var(--bg-surface)] px-4 py-3">
                  <div className="text-[11px] font-medium text-[var(--text-muted)]">System &amp; Compute Spec</div>
                  <div className="mt-0.5 text-xs font-semibold text-[var(--text-primary)]">
                    Win Build · CPU Cores/Arch · RAM Spec
                  </div>
                </div>
                <div className="bg-[var(--bg-surface)] px-4 py-3">
                  <div className="text-[11px] font-medium text-[var(--text-muted)]">Kernel &amp; Timer Telemetry</div>
                  <div className="mt-0.5 text-xs font-semibold text-[var(--text-primary)]">
                    Dynamic Tick · TSC Sync · Active Power Plan
                  </div>
                </div>
                <div className="bg-[var(--bg-surface)] px-4 py-3">
                  <div className="text-[11px] font-medium text-[var(--text-muted)]">Network Adapter Scope</div>
                  <div className="mt-0.5 text-xs font-semibold text-[var(--text-primary)]">
                    Physical NICs · TCP Stack · RSC &amp; Interrupts
                  </div>
                </div>
                <div className="bg-[var(--bg-surface)] px-4 py-3">
                  <div className="text-[11px] font-medium text-[var(--text-muted)]">Storage &amp; Audio Spec</div>
                  <div className="mt-0.5 text-xs font-semibold text-[var(--text-primary)]">
                    NTFS TRIM Status · AHCI LPM · HD Audio Idle
                  </div>
                </div>
              </div>

              {filteredEnthusiastTweaks.length === 0 ? (
                <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-10 text-center space-y-3">
                  <p className="text-sm font-medium text-[var(--text-primary)]">
                    No Enthusiast modules match the current filter.
                  </p>
                  <button
                    type="button"
                    onClick={() => {
                      setSearchQuery("");
                      setEnthusiastCategory("All");
                    }}
                    className="inline-flex items-center rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-4 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] transition-colors cursor-pointer"
                  >
                    Reset Filters
                  </button>
                </div>
              ) : (
                <div className="overflow-x-auto rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
                  <table className="w-full text-left border-collapse">
                    <thead>
                      <tr className="border-b border-[var(--border-subtle)] bg-[var(--bg-well)] text-xs font-semibold text-[var(--text-secondary)]">
                        <th className="py-3 pl-4 pr-2 w-10">
                          <input
                            type="checkbox"
                            aria-label="Select all visible Enthusiast modules"
                            checked={
                              filteredEnthusiastTweaks.length > 0 &&
                              filteredEnthusiastTweaks.every((item) => selectedEnthusiastIds.includes(item.id))
                            }
                            onChange={(e) => {
                              const visibleIds = filteredEnthusiastTweaks.map((item) => item.id);
                              setSelectedEnthusiastIds((prev) =>
                                e.target.checked
                                  ? mergeSelectionItems(prev, visibleIds)
                                  : excludeSelectionItems(prev, visibleIds)
                              );
                            }}
                            className="h-4 w-4 rounded border border-[var(--border-subtle)] accent-[var(--accent-fill)] cursor-pointer"
                          />
                        </th>
                        <th className="py-3 px-4">ID</th>
                        <th className="py-3 px-4">Safe Enthusiast Optimization</th>
                        <th className="py-3 px-4">Domain</th>
                        <th className="py-3 px-4">Target &amp; Restore</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[var(--border-subtle)] text-sm">
                      {filteredEnthusiastTweaks.map((item) => {
                        const isChecked = selectedEnthusiastIds.includes(item.id);
                        return (
                          <tr
                            key={item.id}
                            className={`transition-colors ${
                              isChecked ? "bg-[var(--bg-elevated)]" : "hover:bg-[var(--bg-elevated)]"
                            }`}
                          >
                            <td className="py-3.5 pl-4 pr-2 align-top">
                              <input
                                type="checkbox"
                                aria-label={`Select Enthusiast ${item.id} ${item.title}`}
                                checked={isChecked}
                                onChange={() =>
                                  setSelectedEnthusiastIds((prev) => toggleSelectionItem(prev, item.id))
                                }
                                className="mt-0.5 h-4 w-4 rounded border border-[var(--border-subtle)] accent-[var(--accent-fill)] cursor-pointer"
                              />
                            </td>
                            <td className="py-3.5 px-4 align-top font-mono text-xs text-[var(--text-muted)] tabular-nums">
                              {item.id}
                            </td>
                            <td className="py-3.5 px-4 align-top font-semibold text-[var(--text-primary)]">
                              {item.title}
                            </td>
                            <td className="py-3.5 px-4 align-top font-mono text-xs text-[var(--text-secondary)] whitespace-nowrap">
                              {item.category}
                            </td>
                            <td className="py-3.5 px-4 align-top text-xs text-[var(--text-secondary)]">
                              <div className="max-w-lg break-words [overflow-wrap:anywhere]">
                                <div className="font-mono text-[var(--text-primary)]">{item.target}</div>
                                <div className="mt-1 text-[var(--text-muted)]">{item.restore}</div>
                              </div>
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          )}

          {catalogTab === "cleaner" && (
            <div className="space-y-4">
              {filteredCleanerModules.length === 0 ? (
                <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-10 text-center space-y-3">
                  <p className="text-sm font-medium text-[var(--text-primary)]">
                    No Cleaner modules match the current filter.
                  </p>
                  <button
                    type="button"
                    onClick={() => {
                      setSearchQuery("");
                      setCleanerCategory("all");
                    }}
                    className="inline-flex items-center rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-4 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] transition-colors cursor-pointer"
                  >
                    Reset Filters
                  </button>
                </div>
              ) : (
                <div className="overflow-x-auto rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
                  <table className="w-full text-left border-collapse">
                    <thead>
                      <tr className="border-b border-[var(--border-subtle)] bg-[var(--bg-well)] text-xs font-semibold text-[var(--text-secondary)]">
                        <th className="py-3 pl-4 pr-2 w-10">
                          <input
                            type="checkbox"
                            aria-label="Select all visible Cleaner modules"
                            checked={
                              filteredCleanerModules.length > 0 &&
                              filteredCleanerModules.every((item) => selectedCleanerIds.includes(item.id))
                            }
                            onChange={(e) => {
                              const visibleIds = filteredCleanerModules.map((item) => item.id);
                              setSelectedCleanerIds((prev) =>
                                e.target.checked
                                  ? mergeSelectionItems(prev, visibleIds)
                                  : excludeSelectionItems(prev, visibleIds)
                              );
                            }}
                            className="h-4 w-4 rounded border border-[var(--border-subtle)] accent-[var(--accent-fill)] cursor-pointer"
                          />
                        </th>
                        <th className="py-3 px-4">Cleaner Module</th>
                        <th className="py-3 px-4">Category</th>
                        <th className="py-3 px-4">Scan Target</th>
                        <th className="py-3 px-4 text-right">Estimate</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[var(--border-subtle)] text-sm">
                      {filteredCleanerModules.map((item) => {
                        const isChecked = selectedCleanerIds.includes(item.id);
                        return (
                          <tr
                            key={item.id}
                            className={`transition-colors ${
                              isChecked ? "bg-[var(--bg-elevated)]" : "hover:bg-[var(--bg-elevated)]"
                            }`}
                          >
                            <td className="py-3.5 pl-4 pr-2 align-top">
                              <input
                                type="checkbox"
                                aria-label={`Select Cleaner ${item.title}`}
                                checked={isChecked}
                                onChange={() =>
                                  setSelectedCleanerIds((prev) => toggleSelectionItem(prev, item.id))
                                }
                                className="mt-0.5 h-4 w-4 rounded border border-[var(--border-subtle)] accent-[var(--accent-fill)] cursor-pointer"
                              />
                            </td>
                            <td className="py-3.5 px-4 align-top">
                              <div className="font-semibold text-[var(--text-primary)]">{item.title}</div>
                              <div className="mt-0.5 font-mono text-xs text-[var(--text-muted)]">{item.id}</div>
                            </td>
                            <td className="py-3.5 px-4 align-top text-xs whitespace-nowrap">
                              <div className="font-medium text-[var(--text-primary)]">{item.category}</div>
                              {item.requiresAdmin && (
                                <div className="mt-0.5 font-medium text-[var(--text-muted)]">Admin Required</div>
                              )}
                            </td>
                            <td className="py-3.5 px-4 align-top font-mono text-xs text-[var(--text-secondary)]">
                              <div className="max-w-md break-words [overflow-wrap:anywhere]">
                                {item.targetPreview}
                              </div>
                            </td>
                            <td className="py-3.5 pl-6 pr-4 align-top text-right font-mono text-xs text-[var(--text-primary)] tabular-nums whitespace-nowrap">
                              {item.estimated}
                            </td>
                          </tr>
                        );
                      })}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          )}
          {catalogTab === "restore" && (
            <div className="space-y-4">
              {filteredRestoreCapabilities.length === 0 ? (
                <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-10 text-center space-y-3">
                  <p className="text-sm font-medium text-[var(--text-primary)]">
                    No Restore Hub capabilities match your search.
                  </p>
                  <button
                    type="button"
                    onClick={() => setSearchQuery("")}
                    className="inline-flex items-center rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-4 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] transition-colors cursor-pointer"
                  >
                    Reset Search
                  </button>
                </div>
              ) : (
                <div className="overflow-x-auto rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)]">
                  <table className="w-full text-left border-collapse">
                    <thead>
                      <tr className="border-b border-[var(--border-subtle)] bg-[var(--bg-well)] text-xs font-semibold text-[var(--text-secondary)]">
                        <th className="py-3 px-5">Restore Area</th>
                        <th className="py-3 px-5">Feature &amp; Detection</th>
                        <th className="py-3 px-5">Execution Behavior</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[var(--border-subtle)] text-sm">
                      {filteredRestoreCapabilities.map((cap) => (
                        <tr key={cap.id} className="hover:bg-[var(--bg-elevated)] transition-colors">
                          <td className="py-3.5 px-5 align-top font-mono text-xs font-semibold text-[var(--text-primary)] whitespace-nowrap">
                            {cap.area}
                          </td>
                          <td className="py-3.5 px-5 align-top font-semibold text-[var(--text-primary)]">
                            {cap.title}
                          </td>
                          <td className="py-3.5 px-5 align-top text-xs text-[var(--text-secondary)] leading-relaxed max-w-lg">
                            {cap.behavior}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              )}
            </div>
          )}
        </section>

        {/* Usage Guide */}
        <section id="guide" className="space-y-6 scroll-mt-24">
          <h2 className="text-xl font-bold tracking-tight text-[var(--text-primary)]">
            04. How to Run on Windows 10 &amp; 11
          </h2>

          <div className="grid grid-cols-1 md:grid-cols-3 gap-6">
            <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-6 space-y-2">
              <div className="text-xs font-semibold text-[var(--text-muted)] tabular-nums">Step 01</div>
              <h3 className="text-base font-semibold text-[var(--text-primary)]">Portable ZIP or One-Liner</h3>
              <p className="text-sm leading-relaxed text-[var(--text-secondary)]">
                Extract <code className="font-mono text-xs text-[var(--text-primary)]">WinX-Utility-Bundle.zip</code> and double-click{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">WinX-Launcher.cmd</code>, or run{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">irm https://WinX.com/win | iex</code>.
              </p>
            </div>

            <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-6 space-y-2">
              <div className="text-xs font-semibold text-[var(--text-muted)] tabular-nums">Step 02</div>
              <h3 className="text-base font-semibold text-[var(--text-primary)]">WinX Launcher.exe &amp; Auto-UAC</h3>
              <p className="text-sm leading-relaxed text-[var(--text-secondary)]">
                <code className="font-mono text-xs text-[var(--text-primary)]">WinX-Launcher.cmd</code> hands off setup to hidden <code className="font-mono text-xs text-[var(--text-primary)]">wscript.exe</code> after a brief first-run flash, locally compiles{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">WinX Launcher.exe</code> using built-in <code className="font-mono text-xs text-[var(--text-primary)]">.NET csc.exe</code> with{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">WinX.ico</code> embedded inside (zero flash &amp; keeps its icon across renames, folder moves, or re-zipping), and deletes <code className="font-mono text-xs text-[var(--text-primary)]">.cmd</code>.
              </p>
            </div>

            <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-6 space-y-2">
              <div className="text-xs font-semibold text-[var(--text-muted)] tabular-nums">Step 03</div>
              <h3 className="text-base font-semibold text-[var(--text-primary)]">SaveUi, Full Profiles &amp; Portable Logs</h3>
              <p className="text-sm leading-relaxed text-[var(--text-secondary)]">
                Theme &amp; font scaling persist inside <code className="font-mono text-xs text-[var(--text-primary)]">WinXengine/SaveUi/</code> alongside Full Suite Profiles and{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">WinXutility/logs/WinX-Utility.log</code> without writing to{" "}
                <code className="font-mono text-xs text-[var(--text-primary)]">%LocalAppData%</code>.
              </p>
            </div>
          </div>
        </section>
        {/* About & License */}
        <section id="about" data-testid="about-license-section" className="space-y-6 scroll-mt-24">
          <div className="flex flex-col sm:flex-row sm:items-end sm:justify-between gap-4">
            <div>
              <h2 className="text-xl font-bold tracking-tight text-[var(--text-primary)]">
                05. About WinX Utility &amp; License
              </h2>
              <p className="mt-1 text-sm text-[var(--text-secondary)]">
                Current release specification, portable storage architecture, and open-source licensing.
              </p>
            </div>
            <span className="font-mono text-xs text-[var(--text-muted)] tabular-nums">
              Version {releaseCatalog.version} · MIT License
            </span>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-6">
            <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-6 space-y-4">
              <div className="flex items-center justify-between gap-3">
                <h3 className="text-base font-semibold text-[var(--text-primary)]">
                  About WinX Utility v{releaseCatalog.version}
                </h3>
                <span className="font-mono text-xs text-[var(--text-muted)] tabular-nums">
                  {releaseCatalog.totalModuleCount} Modules + Restore Hub
                </span>
              </div>
              <p className="text-sm leading-relaxed text-[var(--text-secondary)]">
                WinX Utility is a standalone, unified 5-in-1 portable Windows 10 &amp; 11 optimization, cleaner, and restore suite built with PowerShell 5.1 and WPF Monochrome Studio. Every scan, registry change, service tweak, and cleanup runs asynchronously in a UI-safe RunspacePool with pre-apply transaction snapshots and selective undo.
              </p>
              <dl className="grid grid-cols-1 sm:grid-cols-2 gap-3 pt-1 text-xs">
                <div className="rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] p-3">
                  <dt className="text-[var(--text-muted)]">Portable SaveUi &amp; Profiles</dt>
                  <dd className="mt-1 font-mono text-[var(--text-primary)] break-all">WinXutility/WinXengine/SaveUi/</dd>
                </div>
                <div className="rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] p-3">
                  <dt className="text-[var(--text-muted)]">Rollback &amp; Runtime Logs</dt>
                  <dd className="mt-1 font-mono text-[var(--text-primary)] break-all">WinXutility/backups/ &amp; logs/</dd>
                </div>
              </dl>
            </div>

            <div className="rounded-xl border border-[var(--border-subtle)] bg-[var(--bg-surface)] p-6 space-y-4 flex flex-col justify-between">
              <div className="space-y-3">
                <div className="flex items-center gap-2">
                  <Scale className="h-4 w-4 text-[var(--text-primary)] shrink-0" aria-hidden="true" />
                  <h3 className="text-base font-semibold text-[var(--text-primary)]">
                    MIT License (Open Source)
                  </h3>
                </div>
                <p className="text-sm leading-relaxed text-[var(--text-secondary)]">
                  Copyright (c) 2026 WinX Utility. Permission is granted free of charge to use, copy, modify, merge, publish, and distribute this software and its source code, provided the copyright notice and permission notice remain included in all copies or substantial portions.
                </p>
                <p className="text-xs text-[var(--text-muted)]">
                  Provided &ldquo;as is&rdquo;, without warranty of any kind. Always verify changes and use the Restore Hub checkpoints before applying system-wide profiles.
                </p>
              </div>
              <div className="flex flex-wrap items-center gap-3 pt-2">
                <button
                  type="button"
                  data-testid="download-license-file"
                  disabled={downloadingId !== null}
                  onClick={() => handleVerifiedDownload(licenseArtifact)}
                  className="inline-flex items-center gap-2 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-3.5 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] disabled:opacity-60 transition-colors whitespace-nowrap cursor-pointer"
                >
                  <Download className="h-3.5 w-3.5" aria-hidden="true" />
                  <span>{downloadingId === "license" ? "Preparing..." : "Download LICENSE"}</span>
                </button>
                <button
                  type="button"
                  disabled={downloadingId !== null}
                  onClick={() => handleVerifiedDownload(sourceArtifact)}
                  className="inline-flex items-center gap-2 rounded-lg border border-[var(--border-subtle)] bg-[var(--bg-well)] px-3.5 py-2 text-xs font-semibold text-[var(--text-primary)] hover:border-[var(--border-strong)] hover:bg-[var(--bg-elevated)] disabled:opacity-60 transition-colors whitespace-nowrap cursor-pointer"
                >
                  <Code2 className="h-3.5 w-3.5" aria-hidden="true" />
                  <span>Download Source (.zip)</span>
                </button>
              </div>
            </div>
          </div>
        </section>
      </main>

      <footer className="border-t border-[var(--border-subtle)] bg-[var(--bg-surface)]">
        <div className="mx-auto flex max-w-[1200px] flex-col sm:flex-row items-start sm:items-center justify-between gap-4 px-4 sm:px-6 py-6 text-xs text-[var(--text-muted)]">
          <span>WinX Utility v{releaseCatalog.version} · MIT License · Unified 5-in-1 PowerShell 5.1 &amp; WPF Studio</span>
          <span className="font-mono tabular-nums">
            Portable runtime log: WinXutility/logs/WinX-Utility.log
          </span>
        </div>
      </footer>
    </div>
  );
}
