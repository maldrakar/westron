// The web library's tests (platforms/web/README.md, "Checks"). Run them through ./check.sh.
import { defineConfig, devices } from "@playwright/test";
import { createHash } from "node:crypto";
import { fileURLToPath } from "node:url";

const here = fileURLToPath(new URL(".", import.meta.url));
// One port per checkout, so that worktrees side by side do not meet; WESTRON_WEB_PORT overrides it.
const port = Number(
  process.env.WESTRON_WEB_PORT ?? 41000 + (createHash("sha256").update(here).digest().readUInt16BE(0) % 2000),
);
// compare: the references are another render, given by WESTRON_COMPARE_REFERENCE.
const reference = process.env.WESTRON_COMPARE_REFERENCE;

export default defineConfig({
  testDir: "tests",
  testMatch: "*.spec.mjs",
  outputDir: ".build/test-results",
  snapshotPathTemplate: reference ? `${reference}/{arg}{ext}` : "Snapshots/{projectName}/{arg}{ext}",
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: 0,
  reporter: process.env.CI ? [["list"], ["html", { open: "never", outputFolder: ".build/report" }]] : "list",
  timeout: 120_000,
  expect: {
    // The matrix is compared at one level of tolerance, as Apple's (tools/apple/snapshot-matrix.sh compare).
    toHaveScreenshot: { animations: "disabled", caret: "hide", scale: "device", threshold: 0.1, maxDiffPixels: 0 },
    toMatchSnapshot: { threshold: 0.1, maxDiffPixels: 0 },
  },
  use: {
    baseURL: `http://127.0.0.1:${port}/`,
    viewport: { width: 1000, height: 800 },
    deviceScaleFactor: 2,
    colorScheme: "light",
    reducedMotion: "no-preference",
    contrast: "no-preference",
  },
  webServer: {
    command: `node tests/serve.mjs ${port}`,
    url: `http://127.0.0.1:${port}/catalog/index.html`,
    reuseExistingServer: false,
    timeout: 30_000,
    cwd: here,
  },
  projects: [
    { name: "chromium", use: { ...devices["Desktop Chrome"], viewport: { width: 1000, height: 800 }, deviceScaleFactor: 2 } },
    { name: "webkit", use: { ...devices["Desktop Safari"], viewport: { width: 1000, height: 800 }, deviceScaleFactor: 2 } },
    { name: "firefox", use: { ...devices["Desktop Firefox"], viewport: { width: 1000, height: 800 }, deviceScaleFactor: 2 } },
  ],
});
