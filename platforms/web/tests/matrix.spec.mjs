// The snapshot matrix (decisions/0020, point 4.1): every sheet of every catalog page photographed in the four themes and,
// in light, at a small and a large root font size; in Chromium and WebKit (point 4.4). Run through ./check.sh:
//   render: into WESTRON_MATRIX_OUT/<browser>/<component>.<sheet>.<theme>[.<text size>].png, for compare;
//   check:  against Snapshots/<browser>/, on the CI runner only;
//   record: Snapshots/<browser>/ written again, on the CI runner only.
import { test, expect } from "@playwright/test";
import { matrix, pages } from "./support.mjs";

const mode = process.env.WESTRON_MATRIX_MODE;
const out = process.env.WESTRON_MATRIX_OUT;

test.skip(!mode, "the matrix runs through ./check.sh render, check or record");
test.skip(({ browserName }) => browserName === "firefox", "references in Chromium and WebKit only (decisions/0020)");

for (const sheet of pages) {
  test(`${sheet.component}.${sheet.sheet}`, async ({ page }, testInfo) => {
    await page.goto(sheet.path);
    await page.evaluate(() => document.fonts.ready);
    const pictures = matrix.themes.map((theme) => ({ name: `${sheet.component}.${sheet.sheet}.${theme}`, theme }));
    for (const size of matrix.textSizes) {
      pictures.push({ name: `${sheet.component}.${sheet.sheet}.light.${size.name}`, theme: "light", root: size.rootFontSize });
    }
    for (const picture of pictures) {
      await page.evaluate((root) => {
        document.documentElement.style.fontSize = root ?? "";
      }, picture.root);
      const section = page.locator(`section[data-theme="${picture.theme}"]`);
      if (mode === "render") {
        await section.screenshot({
          path: `${out}/${testInfo.project.name}/${picture.name}.png`,
          animations: "disabled",
          caret: "hide",
        });
      } else {
        await expect.soft(section).toHaveScreenshot(`${picture.name}.png`);
      }
    }
  });
}
