import { describe, it } from "node:test";
import assert from "node:assert/strict";
import JSZip from "jszip";
import {
  buildReleaseBundleZip,
  decodeBase64Bytes,
  formatBytes,
  getMimeTypeForFilename,
  isValidDownloadPayload,
  looksLikeHtmlPayload,
  stampCompiledTemplate,
  validateBuildVersion,
} from "./compiler.ts";

describe("compiler utility", () => {
  it("formats bytes consistently", () => {
    assert.equal(formatBytes(512), "512 B");
    assert.equal(formatBytes(2048), "2.0 KB");
    assert.equal(formatBytes(1048576), "1.00 MB");
  });

  it("validates custom build version strings", () => {
    assert.deepEqual(validateBuildVersion(" 2.5.0-rc1 "), { valid: true, value: "2.5.0-rc1" });
    assert.deepEqual(validateBuildVersion("build_01"), { valid: true, value: "build_01" });

    assert.equal(validateBuildVersion("").valid, false);
    assert.equal(validateBuildVersion("   ").valid, false);
    assert.equal(validateBuildVersion("bad/ver*").valid, false);
    assert.equal(validateBuildVersion("-1.0.0").valid, false);
    assert.equal(validateBuildVersion("v".repeat(33)).valid, false);
  });

  it("stamps version, LocalCompile & iconbase64 tokens with UTF-8 BOM", () => {
    const template = "param()\n$v = '#{replaceme}'\n$d = '#{islocalcompile}'\n$i = '#{iconbase64}'";
    const bytes = stampCompiledTemplate(template, "2.5.0", true, "AAABAA==");
    assert.equal(bytes[0], 0xef);
    assert.equal(bytes[1], 0xbb);
    assert.equal(bytes[2], 0xbf);
    const decoded = new TextDecoder("utf-8").decode(bytes.subarray(3));
    assert.equal(decoded.includes("2.5.0"), true);
    assert.equal(decoded.includes("true"), true);
    assert.equal(decoded.includes("AAABAA=="), true);
    assert.equal(decoded.includes("#{replaceme}"), false);
    assert.equal(decoded.includes("#{iconbase64}"), false);

    const fallbackBytes = stampCompiledTemplate("$v = '#{replaceme}'", "   ", false);
    const fallbackDecoded = new TextDecoder("utf-8").decode(fallbackBytes.subarray(3));
    assert.equal(fallbackDecoded.includes("3.2"), true);
  });

  it("rejects proxy HTML pages disguised as .zip/.ico/.ps1 downloads and validates binary headers", () => {
    const htmlBytes = new TextEncoder().encode("<!doctype html><html><body>Sign in</body></html>");
    assert.equal(looksLikeHtmlPayload(htmlBytes), true);
    assert.equal(isValidDownloadPayload(htmlBytes, "WinX-Utility-Bundle.zip"), false);
    assert.equal(isValidDownloadPayload(htmlBytes, "WinX.ico"), false);
    assert.equal(isValidDownloadPayload(htmlBytes, "WinX-Utility.ps1"), false);

    const icoBytes = decodeBase64Bytes("AAABAAEAEBAQAAEABAAoAQAA");
    assert.equal(isValidDownloadPayload(icoBytes, "WinX.ico"), true);
    assert.equal(getMimeTypeForFilename("WinX-Utility-Bundle.zip"), "application/zip");
    assert.equal(getMimeTypeForFilename("WinX.ico"), "image/x-icon");
  });

  it("packages WinX-Launcher.cmd outside alongside WinXutility/ (WinXengine + SaveUi, WinXicon/WinX.ico, logs) without .exe resources", async () => {
    const ps1 = stampCompiledTemplate("$sync = @{}", "1.0.0", false);
    const ico = new Uint8Array([0, 0, 1, 0, 1, 0]);
    const zipBytes = await buildReleaseBundleZip(
      ps1,
      "@echo off\nexit /b 0",
      "# WinX",
      ico,
      "MIT License"
    );
    // PKZIP signature 0x50 0x4B 0x03 0x04
    assert.equal(zipBytes[0], 0x50);
    assert.equal(zipBytes[1], 0x4b);
    assert.equal(isValidDownloadPayload(zipBytes, "WinX-Utility-Bundle.zip"), true);
    assert.ok(zipBytes.byteLength > 80);

    const parsedZip = await JSZip.loadAsync(zipBytes);
    assert.ok(parsedZip.file("WinXutility/WinXengine/WinX-Utility.ps1"), "Missing WinXutility/WinXengine/WinX-Utility.ps1 in bundle");
    assert.ok(parsedZip.file("WinXutility/WinXicon/WinX.ico"), "Missing WinXutility/WinXicon/WinX.ico in bundle");
    assert.equal(parsedZip.file("WinX-Utility.ps1"), null, "Root WinX-Utility.ps1 must live inside WinXutility/WinXengine/");
    assert.equal(parsedZip.file("WinXutility/WinX-Utility.ps1"), null, "WinX-Utility.ps1 must live inside WinXutility/WinXengine/");
    assert.equal(parsedZip.file("WinXutility/WinX-Utility.ico"), null, "Old WinX-Utility.ico path must be removed");
    const cmdFile = parsedZip.file("WinX-Launcher.cmd");
    assert.ok(cmdFile, "Missing WinX-Launcher.cmd in bundle");
    const cmdText = await cmdFile.async("string");
    assert.equal(cmdText.includes("\r\n"), true);
    assert.equal(parsedZip.file("winx-cleaner-profile.json"), null);
    assert.equal(parsedZip.file("Build-PortableExe.ps1"), null);
    assert.equal(parsedZip.file("launcher/WinXLauncher.csproj"), null);
    assert.ok(parsedZip.file("README.md"), "Missing README.md in bundle");
    assert.ok(parsedZip.file("LICENSE"), "Missing LICENSE in bundle");
    assert.equal(parsedZip.file("WinX-Launcher.vbs"), null);
    assert.ok(parsedZip.folder(/^WinXutility\/WinXengine\/SaveUi\/$/).length > 0, "Missing WinXutility/WinXengine/SaveUi/ directory in bundle");
    assert.ok(parsedZip.folder(/^WinXutility\/logs\/$/).length > 0, "Missing WinXutility/logs/ directory in bundle");
    assert.ok(parsedZip.folder(/^WinXutility\/backups\/$/).length > 0, "Missing WinXutility/backups/ directory in bundle");
  });
});
