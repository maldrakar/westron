// Accessibility of every catalog page (decisions/0020, point 4.1): axe-core's automated rules over the four themes,
// and the contract's accessibility block: the role and the label as the accessible name, also icon-only; disabled
// in the ARIA snapshot; loading as aria-busy, which an ARIA snapshot does not record.
import { test, expect } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";
import { pages } from "./support.mjs";

const tags = ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"];

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

test("axe: the catalog's index", async ({ page }) => {
  await open(page, "catalog/index.html");
  const results = await new AxeBuilder({ page }).withTags(tags).analyze();
  expect(results.violations).toEqual([]);
});

for (const sheet of pages) {
  test(`axe and the accessibility block: ${sheet.sheet}`, async ({ page }) => {
    await open(page, sheet.path);
    const results = await new AxeBuilder({ page }).withTags(tags).analyze();
    expect(results.violations.map(({ id, help, nodes }) => ({ id, help, targets: nodes.map((node) => node.target) }))).toEqual([]);

    const section = page.locator('section[data-theme="light"]');
    for (const cell of sheet.cells) {
      if (cell.excluded !== null) continue;
      const button = section.locator(`td[data-column="${cell.column}"][data-row="${cell.row}"] .westron-button`);
      const label = cell.options.role === "destructive" ? "Delete" : "Save";
      // The label is the accessible name, also when iconOnly hides it; the icon beside it is hidden.
      await expect(button).toMatchAriaSnapshot(`- button "${label}"${cell.state === "disabled" ? " [disabled]" : ""}`);
      if (cell.state === "loading") {
        await expect(button).toHaveAttribute("aria-busy", "true");
      } else {
        await expect(button).not.toHaveAttribute("aria-busy");
      }
    }
  });
}
