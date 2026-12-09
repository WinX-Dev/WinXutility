import JSZip from "jszip";

export function formatBytes(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes < 0) return "0 B";
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}

export const BUILD_VERSION_PATTERN = /^[A-Za-z0-9][A-Za-z0-9._-]{0,31}$/;

export interface BuildVersionValidation {
  valid: boolean;
  value: string;
  error?: string;
}

export function validateBuildVersion(input: string): BuildVersionValidation {
  const trimmed = input.trim();
  if (!trimmed) {
    return {
      valid: false,
      value: "",
      error: "Enter a version stamp before compiling (e.g. 3.2).",
    };
  }
  if (!BUILD_VERSION_PATTERN.test(trimmed)) {
    return {
      valid: false,
      value: trimmed,
      error:
        "Version must start with a letter or digit and only contain letters, numbers, dots, dashes, or underscores (max 32 characters).",
    };
  }
  return { valid: true, value: trimmed };
}

export function stampCompiledTemplate(
  templateText: string,
  version: string,
  isLocalCompile: boolean,
  iconBase64: string = ""
): Uint8Array {
  const safeVersion = version.trim() || "3.2";
  const stamped = templateText
    .replaceAll("#{replaceme}", safeVersion)
    .replaceAll("#{islocalcompile}", isLocalCompile ? "true" : "false")
    .replaceAll("#{iconbase64}", iconBase64.replace(/\s+/g, ""));

  const encoder = new TextEncoder();
  const bodyBytes = encoder.encode(stamped);
  const bom = new Uint8Array([0xef, 0xbb, 0xbf]);
  const output = new Uint8Array(bom.length + bodyBytes.length);
  output.set(bom, 0);
  output.set(bodyBytes, bom.length);
  return output;
}

export async function sha256HexFromBytes(bytes: Uint8Array): Promise<string> {
  const copy = new Uint8Array(bytes.byteLength);
  copy.set(bytes);
  const digest = await crypto.subtle.digest("SHA-256", copy);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

export function decodeBase64Bytes(base64: string): Uint8Array {
  const clean = base64.replace(/\s+/g, "");
  if (typeof globalThis.atob === "function") {
    const bin = globalThis.atob(clean);
    const out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) {
      out[i] = bin.charCodeAt(i);
    }
    return out;
  }
  return new Uint8Array(Buffer.from(clean, "base64"));
}

export function looksLikeHtmlPayload(bytes: Uint8Array): boolean {
  const sample = new TextDecoder("utf-8", { fatal: false })
    .decode(bytes.subarray(0, Math.min(bytes.byteLength, 512)))
    .trimStart()
    .toLowerCase();
  return (
    sample.startsWith("<!doctype html") ||
    sample.startsWith("<html") ||
    sample.startsWith("<head") ||
    sample.startsWith("<meta") ||
    sample.startsWith("<script")
  );
}

export function isValidDownloadPayload(bytes: Uint8Array, filename: string): boolean {
  if (!bytes || bytes.byteLength === 0) return false;
  const lower = filename.toLowerCase();
  if (lower.endsWith(".zip")) {
    return bytes.byteLength >= 22 && bytes[0] === 0x50 && bytes[1] === 0x4b && !looksLikeHtmlPayload(bytes);
  }
  if (lower.endsWith(".exe")) {
    return bytes.byteLength >= 64 && bytes[0] === 0x4d && bytes[1] === 0x5a && !looksLikeHtmlPayload(bytes);
  }
  if (lower.endsWith(".ico")) {
    return (
      bytes.byteLength >= 6 &&
      bytes[0] === 0x00 &&
      bytes[1] === 0x00 &&
      bytes[2] === 0x01 &&
      bytes[3] === 0x00 &&
      !looksLikeHtmlPayload(bytes)
    );
  }
  if (!lower.endsWith(".html") && !lower.endsWith(".htm") && looksLikeHtmlPayload(bytes)) {
    return false;
  }
  return true;
}

export function getMimeTypeForFilename(filename: string): string {
  const lower = filename.toLowerCase();
  if (lower.endsWith(".zip")) return "application/zip";
  if (lower.endsWith(".exe")) return "application/octet-stream";
  if (lower.endsWith(".ico")) return "image/x-icon";
  if (lower.endsWith(".json")) return "application/json;charset=utf-8";
  return "text/plain;charset=utf-8";
}

export async function fetchVerifiedArtifactBytes(url: string, filename: string): Promise<Uint8Array> {
  const res = await fetch(url, { credentials: "same-origin", cache: "no-store" });
  if (!res.ok) {
    throw new Error(`Download failed for ${filename} (${res.status}).`);
  }
  const bytes = new Uint8Array(await res.arrayBuffer());
  if (!isValidDownloadPayload(bytes, filename)) {
    throw new Error(`Invalid or HTML-intercepted response received for ${filename} (${bytes.byteLength} bytes).`);
  }
  return bytes;
}

export async function buildReleaseBundleZip(
  ps1Bytes: Uint8Array,
  launcherText: string,
  readmeText?: string,
  iconBytes?: Uint8Array,
  licenseText?: string
): Promise<Uint8Array> {
  const zip = new JSZip();
  const launcherCrlf = launcherText.replace(/\r?\n/g, "\r\n");
  zip.file("WinX-Launcher.cmd", launcherCrlf);
  if (readmeText) {
    zip.file("README.md", readmeText.replace(/\r?\n/g, "\r\n"));
  }
  if (licenseText) {
    zip.file("LICENSE", licenseText.replace(/\r?\n/g, "\r\n"));
  }

  zip.file("WinXutility/WinXengine/WinX-Utility.ps1", ps1Bytes);
  zip.folder("WinXutility/WinXengine/SaveUi");
  if (iconBytes) {
    zip.file("WinXutility/WinXicon/WinX.ico", iconBytes);
  } else {
    zip.folder("WinXutility/WinXicon");
  }
  zip.folder("WinXutility/logs");
  zip.folder("WinXutility/backups");

  return zip.generateAsync({
    type: "uint8array",
    compression: "DEFLATE",
    compressionOptions: { level: 9 },
  });
}

export function triggerBlobDownload(bytes: Uint8Array, filename: string, mimeType: string): void {
  const copy = new Uint8Array(bytes.byteLength);
  copy.set(bytes);
  const blob = new Blob([copy], { type: mimeType });
  const objectUrl = URL.createObjectURL(blob);
  const anchor = document.createElement("a");
  anchor.href = objectUrl;
  anchor.download = filename;
  document.body.appendChild(anchor);
  anchor.click();
  anchor.remove();
  setTimeout(() => URL.revokeObjectURL(objectUrl), 1000);
}
