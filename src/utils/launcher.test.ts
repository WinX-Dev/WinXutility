import { describe, it } from "node:test";
import assert from "node:assert/strict";
import { buildQuickLaunchCommand, CANONICAL_LAUNCH_URL, normalizeLaunchUrl } from "./launcher.ts";

describe("quick launch command builder", () => {
  it("normalizes trailing slashes and rejects non-http launch URLs", () => {
    assert.equal(normalizeLaunchUrl("https://WinX.com/win///"), "https://WinX.com/win");
    assert.equal(normalizeLaunchUrl(""), CANONICAL_LAUNCH_URL);
    assert.equal(normalizeLaunchUrl("file://local"), CANONICAL_LAUNCH_URL);
  });

  it("produces irm https://WinX.com/win | iex and preset variants", () => {
    assert.equal(buildQuickLaunchCommand("gui"), "irm https://WinX.com/win | iex");
    assert.equal(
      buildQuickLaunchCommand("standard"),
      "& ([scriptblock]::Create((irm https://WinX.com/win))) -Preset Standard"
    );
    assert.equal(
      buildQuickLaunchCommand("minimal"),
      "& ([scriptblock]::Create((irm https://WinX.com/win))) -Preset Minimal"
    );
    assert.equal(
      buildQuickLaunchCommand("advanced"),
      "& ([scriptblock]::Create((irm https://WinX.com/win))) -Preset Advanced"
    );
    assert.equal(
      buildQuickLaunchCommand("offline"),
      "& ([scriptblock]::Create((irm https://WinX.com/win))) -Offline"
    );
    assert.equal(
      buildQuickLaunchCommand("dryrun"),
      "& ([scriptblock]::Create((irm https://WinX.com/win))) -DryRun"
    );
  });
});
