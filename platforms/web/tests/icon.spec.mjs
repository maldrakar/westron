// Icon on the web: every glyph of every catalog page at its scale of the text around it, centered on the text's
// capitals, in its context's color; a labeled icon announced as an image, a decorative one hidden; forced colors
// (spec/components/icon/icon.spec.yaml, platforms.web). That every name resolves to its mask is icons.spec.mjs's.
import { test, expect } from "@playwright/test";
import { pages, themedSections } from "./support.mjs";

const iconPages = pages.filter((page) => page.component === "icon");
/** The scales against the text's size: SF Symbols' image scales, as the contract's platforms.web gives them. */
const scales = { small: 0.8, medium: 1, large: 1.29 };

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

/**
 * Runs in the page: each icon of each drawn cell in each section, its box the scale of its text's size, its middle on
 * the middle of the text's capitals (a probe 0.5cap tall on the same baseline), its glyph in its context's color.
 * Returns the differences, one line each.
 */
function measureIcons({ cells, sections, scales }) {
  const problems = [];
  for (const { selector, theme } of sections) {
    const section = document.querySelector(selector);
    for (const cell of cells) {
      if (cell.excluded !== null) continue;
      const where = `${theme} ${cell.column}/${cell.row}`;
      const td = section.querySelector(`td[data-column="${cell.column}"][data-row="${cell.row}"]`);
      const icons = td.querySelectorAll(".westron-icon");
      if (icons.length === 0) problems.push(`${where}: no icon`);
      for (const icon of icons) {
        if (icon.dataset.glyph !== cell.options.glyph) problems.push(`${where}: the glyph ${icon.dataset.glyph}`);
        const text = parseFloat(getComputedStyle(icon.parentElement).fontSize);
        const expected = scales[cell.options.scale] * text;
        const box = icon.getBoundingClientRect();
        if (Math.abs(box.width - expected) > 0.5 || Math.abs(box.height - expected) > 0.5) {
          problems.push(`${where}: ${box.width}×${box.height}px, not ${cell.options.scale} of ${text}px, ${expected}px`);
        }
        const style = getComputedStyle(icon);
        if (style.backgroundColor !== style.color) {
          problems.push(`${where}: the glyph is ${style.backgroundColor}, its context's color ${style.color}`);
        }
        if (getComputedStyle(icon.parentElement).display.includes("flex")) continue;
        const probe = document.createElement("span");
        probe.style.cssText = "display: inline-block; inline-size: 0; block-size: 0.5cap; vertical-align: baseline";
        icon.after(probe);
        const capitals = probe.getBoundingClientRect().top;
        probe.remove();
        const middle = box.top + box.height / 2;
        if (Math.abs(middle - capitals) > 0.75) {
          problems.push(`${where}: the box's middle is ${(capitals - middle).toFixed(2)}px off the capitals' middle`);
        }
      }
    }
  }
  return problems;
}

test("the catalog draws every glyph at every scale, and the supplements", () => {
  const sheets = iconPages.filter((page) => page.supplement === null);
  const drawn = new Set(sheets.flatMap((page) => page.cells.map((cell) => `${cell.options.glyph} ${cell.options.scale}`)));
  const glyphs = new Set(sheets.flatMap((page) => page.cells.map((cell) => cell.options.glyph)));
  expect(glyphs.size).toBeGreaterThan(30);
  expect(drawn.size).toBe(glyphs.size * 3);
  expect(iconPages.filter((page) => page.supplement !== null).map((page) => page.sheet)).toEqual([
    "beside-text_all",
    "color-roles_all",
  ]);
});

test.describe("computed styles by data-theme", () => {
  for (const sheet of iconPages) {
    test(sheet.sheet, async ({ page }) => {
      await open(page, sheet.path);
      expect(await page.evaluate(measureIcons, { cells: sheet.cells, sections: themedSections, scales })).toEqual([]);
    });
  }
});

async function mount(page, html) {
  await open(page, "catalog/index.html");
  await page.evaluate((html) => (document.body.innerHTML = html), html);
}

test("a labeled icon is an image with its label; a decorative one is not in the tree", async ({ page }) => {
  await mount(
    page,
    `<main>
       <p>Due <span class="westron-icon" data-glyph="sun" role="img" aria-label="Today"></span></p>
       <p><span class="westron-icon" data-glyph="tray" aria-hidden="true"></span> Inbox</p>
     </main>`,
  );
  await expect(page.locator("main")).toMatchAriaSnapshot(`
    - main:
      - paragraph:
        - text: Due
        - img "Today"
      - paragraph: Inbox`);
});

test("the glyph's box sits on the text's capitals in every role, also inside Text, and a flex item is its container's", async ({ page }) => {
  // Each text in a cell of its own, as the catalog's, for the measure.
  const samples = [
    ["body.regular", "medium", "p"],
    ["heading.large", "large", "h2"],
    ["code.regular", "small", "p"],
    ["footnote.strong", "medium", "span"],
  ];
  const cell = ([role, scale, element]) =>
    `<td data-column="${role}" data-row="rest"><${element} class="westron-text" data-role="${role}">`
    + `<span class="westron-icon" data-glyph="check" data-scale="${scale}" aria-hidden="true"></span>Aa</${element}></td>`;
  await mount(
    page,
    `<section class="probe"><table><tr>${samples.map(cell).join("")}</tr></table></section>
     <p id="flex" style="display: flex; align-items: flex-end; block-size: 100px"><span class="westron-icon" data-glyph="check" aria-hidden="true"></span>Aa</p>`,
  );
  const cells = samples.map(([role, scale]) => ({ column: role, row: "rest", excluded: null, options: { glyph: "check", scale } }));
  const sections = [{ selector: "section.probe", theme: "probe" }];
  expect(await page.evaluate(measureIcons, { cells, sections, scales })).toEqual([]);
  // A flex item ignores vertical-align: its container places it, at the end here.
  const flex = await page.locator("#flex").evaluate((p) => {
    const icon = p.querySelector(".westron-icon").getBoundingClientRect();
    return Math.round(p.getBoundingClientRect().bottom - icon.bottom);
  });
  expect(flex).toBe(0);
});

test("a printed page keeps its glyphs: the mask's background is printed exactly", async ({ page }) => {
  await mount(page, `<p>Due <span id="glyph" class="westron-icon" data-glyph="sun" aria-hidden="true"></span></p>`);
  await page.emulateMedia({ media: "print" });
  const adjust = await page.locator("#glyph").evaluate((element) => getComputedStyle(element).printColorAdjust);
  expect(adjust).toBe("exact");
});

test("forced colors draw the glyph in CanvasText, whatever its context's color", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  await mount(
    page,
    `<p style="color: var(--westron-color-status-success-icon)"><span id="glyph" class="westron-icon" data-glyph="flag" aria-hidden="true"></span></p>
     <span id="canvastext" style="forced-color-adjust: none; color: CanvasText"></span>`,
  );
  await page.emulateMedia({ forcedColors: "active" });
  const paint = (selector, property) =>
    page.locator(selector).evaluate((element, property) => getComputedStyle(element).getPropertyValue(property), property);
  expect(await paint("#glyph", "background-color")).toBe(await paint("#canvastext", "color"));
});
