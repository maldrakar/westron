// IconTile on the web: every tile of every catalog page held to its bindings in the four themes, its side 1.5 line
// heights of its context at its scale, its corner a quarter of the side, its glyph fitted into 0.6 of it; the list's
// color from data-category, the closest winning; centred on its title's first line; hidden or an image with a label;
// printed, and drawn in CanvasText under forced colors (spec/components/icon-tile/icon-tile.spec.yaml, platforms.web).
import { test, expect } from "@playwright/test";
import { pages, themedSections } from "./support.mjs";

const tilePages = pages.filter((page) => page.component === "icon-tile");
const categories = ["blue", "sky", "teal", "emerald", "green", "olive", "amber", "orange", "red", "pink", "violet", "indigo"];

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

/**
 * Runs in the page: each drawn cell's tiles in each section. A tile's colors are its bindings (`cell.tokens`) when no
 * data-category reaches it, else the list color's fill and on-fill; its side is 1.5 times its context's line height
 * times the scale's factor, its corner a quarter of the side, its glyph 0.6 of it; beside a title (`beside-title`) its
 * centre sits on the middle of the title's first line. Returns the differences, one line each.
 */
function measureTiles({ cells, sections, supplement, categories }) {
  const problems = [];
  const known = new Set(["tile.background", "glyph.color"]);
  for (const name of new Set(cells.flatMap((cell) => Object.keys(cell.tokens)))) {
    if (!known.has(name)) problems.push(`the binding ${name} is not held by measureTiles`);
  }
  const factors = { small: 0.8, medium: 1, large: 1.29 };
  const v = (path) => `var(--westron-${path.replaceAll(".", "-")})`;
  const near = (a, b, tolerance = 0.05) => Math.abs(a - b) <= tolerance;
  for (const { selector, theme } of sections) {
    const section = document.querySelector(selector);
    const probe = (styles, read) => {
      const element = document.createElement("div");
      for (const [name, value] of Object.entries(styles)) element.style.setProperty(name, value);
      section.append(element);
      const result = getComputedStyle(element).getPropertyValue(read);
      element.remove();
      return result;
    };
    for (const cell of cells) {
      if (cell.excluded !== null) continue;
      const where = `${theme} ${cell.column}/${cell.row}`;
      const td = section.querySelector(`td[data-column="${cell.column}"][data-row="${cell.row}"]`);
      const tiles = [...td.querySelectorAll(".westron-icon-tile")];
      const count = { "list-colors": 13, "beside-title": 4 }[supplement] ?? 1;
      if (tiles.length !== count) problems.push(`${where}: ${tiles.length} tiles, expected ${count}`);
      tiles.forEach((tile, index) => {
        const at = `${where} #${index}`;
        const check = (what, actual, expected) => {
          if (actual !== expected) problems.push(`${at}: ${what} is ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)}`);
        };
        const style = getComputedStyle(tile);
        const glyph = getComputedStyle(tile, "::before");
        const category = tile.closest("[data-category]")?.dataset.category;
        const known = categories.includes(category);
        const fill = known ? v(`color.category.${category}.fill`) : v(cell.tokens["tile.background"]);
        const onFill = known ? v(`color.category.${category}.on-fill`) : v(cell.tokens["glyph.color"]);
        if (supplement === "list-colors") check("the list's color", category ?? "none", index === 0 ? "none" : categories[index - 1]);
        check("tile.background", style.backgroundColor, probe({ "background-color": fill }, "background-color"));
        check("glyph.color", glyph.backgroundColor, probe({ "background-color": onFill }, "background-color"));
        // Its own glyph's, or the registry's default where the web has none (generated/icons.css).
        const kebab = cell.options.glyph.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`);
        const property = `--westron-glyph-${kebab}`;
        const mask = probe({ "mask-image": `var(${property}, var(--westron-glyph-bullets))` }, "mask-image");
        check("the glyph's mask", glyph.maskImage, mask);
        if (!glyph.maskImage.startsWith("url(")) problems.push(`${at}: the glyph's mask is ${glyph.maskImage}`);
        const side = 1.5 * parseFloat(style.lineHeight) * factors[cell.options.scale ?? "medium"];
        const box = tile.getBoundingClientRect();
        if (!near(box.width, side) || !near(box.height, side)) problems.push(`${at}: the side is ${box.width} × ${box.height}, expected ${side}`);
        if (!near(parseFloat(style.borderTopLeftRadius), side / 4)) problems.push(`${at}: the corner is ${style.borderTopLeftRadius}, expected ${side / 4}px`);
        if (!near(parseFloat(glyph.width), side * 0.6) || !near(parseFloat(glyph.height), side * 0.6)) {
          problems.push(`${at}: the glyph is ${glyph.width} × ${glyph.height}, expected ${side * 0.6}px`);
        }
        if (supplement === "beside-title") {
          // The title is a flex item of one line, so its box is the line's.
          const title = tile.nextElementSibling.getBoundingClientRect();
          const centre = box.top + box.height / 2;
          const middle = title.top + title.height / 2;
          if (!near(centre, middle, 0.75)) problems.push(`${at}: the centre is at ${centre}, the title line's middle at ${middle}`);
        }
      });
    }
  }
  return problems;
}

test("the catalog draws every glyph at every scale, the list colors and the tile beside a title", () => {
  const drawn = tilePages.filter((page) => page.supplement === null).flatMap((page) => page.cells);
  expect(new Set(drawn.map((cell) => cell.options.scale)).size).toBe(3);
  expect(tilePages.filter((page) => page.supplement !== null).map((page) => page.sheet).sort()).toEqual([
    "beside-title_all",
    "list-colors_all",
  ]);
});

test.describe("computed styles by data-theme", () => {
  for (const sheet of tilePages) {
    test(sheet.sheet, async ({ page }) => {
      await open(page, sheet.path);
      const problems = await page.evaluate(measureTiles, {
        cells: sheet.cells,
        sections: themedSections,
        supplement: sheet.supplement,
        categories,
      });
      expect(problems).toEqual([]);
    });
  }
});

async function mount(page, html) {
  await open(page, "catalog/index.html");
  await page.evaluate((html) => (document.body.innerHTML = html), html);
}

test("the closest data-category wins, an unknown one is neutral, and a label makes the tile an image", async ({ page }) => {
  await mount(
    page,
    `<main data-category="teal">
       <span id="teal" class="westron-icon-tile" data-glyph="folder" aria-hidden="true"></span>
       <div data-category="red"><span id="red" class="westron-icon-tile" data-glyph="folder" aria-hidden="true"></span></div>
       <div data-category="mauve"><span id="unknown" class="westron-icon-tile" data-glyph="folder" aria-hidden="true"></span></div>
       <span id="own" class="westron-icon-tile" data-category="amber" data-glyph="sun" role="img" aria-label="Today"></span>
       <span id="probe"></span>
     </main>`,
  );
  const seen = await page.evaluate(() => {
    const probe = document.getElementById("probe");
    const read = (value) => {
      probe.style.backgroundColor = value;
      return getComputedStyle(probe).backgroundColor;
    };
    const fill = (id) => getComputedStyle(document.getElementById(id)).backgroundColor;
    return {
      teal: [fill("teal"), read("var(--westron-color-category-teal-fill)")],
      red: [fill("red"), read("var(--westron-color-category-red-fill)")],
      unknown: [fill("unknown"), read("var(--westron-color-background-muted)")],
      own: [fill("own"), read("var(--westron-color-category-amber-fill)")],
    };
  });
  for (const [name, [actual, expected]] of Object.entries(seen)) expect(actual, name).toBe(expected);
  await expect(page.locator("main")).toMatchAriaSnapshot(`
    - main:
      - img "Today"`);
});

test("the side follows the text around it and the root font size", async ({ page }) => {
  await mount(
    page,
    `<p class="westron-text" data-role="body.regular"><span id="body" class="westron-icon-tile" data-glyph="tray"></span></p>
     <p class="westron-text" data-role="heading.large"><span id="heading" class="westron-icon-tile" data-glyph="tray"></span></p>`,
  );
  const sides = () =>
    page.evaluate(() =>
      ["body", "heading"].map((id) => {
        const tile = document.getElementById(id);
        return [tile.getBoundingClientRect().height, 1.5 * parseFloat(getComputedStyle(tile.parentElement).lineHeight)];
      }),
    );
  for (const [side, expected] of await sides()) expect(side).toBeCloseTo(expected, 1);
  const [before] = await sides();
  await page.evaluate(() => (document.documentElement.style.fontSize = "32px"));
  const [after] = await sides();
  expect(after[0]).toBeGreaterThan(before[0] * 1.5);
  for (const [side, expected] of await sides()) expect(side).toBeCloseTo(expected, 1);
});

test("the tile and its glyph print", async ({ page }) => {
  await mount(page, `<span id="tile" class="westron-icon-tile" data-category="teal" data-glyph="tray"></span>`);
  await page.emulateMedia({ media: "print" });
  const adjust = await page.evaluate(() => {
    const tile = document.getElementById("tile");
    return [getComputedStyle(tile).printColorAdjust, getComputedStyle(tile, "::before").printColorAdjust];
  });
  expect(adjust).toEqual(["exact", "exact"]);
});

test("forced colors draw the glyph in CanvasText", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  await mount(
    page,
    `<span id="tile" class="westron-icon-tile" data-category="teal" data-glyph="tray" aria-hidden="true"></span>
     <span id="canvastext" style="forced-color-adjust: none; color: CanvasText"></span>`,
  );
  await page.emulateMedia({ forcedColors: "active" });
  const seen = await page.evaluate(() => [
    getComputedStyle(document.getElementById("tile"), "::before").backgroundColor,
    getComputedStyle(document.getElementById("canvastext")).color,
  ]);
  expect(seen[0]).toBe(seen[1]);
});

test("a glyph name this version does not know draws the registry's default", async ({ page }) => {
  await mount(
    page,
    `<span id="unknown" class="westron-icon-tile" data-glyph="unicorn" aria-hidden="true"></span>
     <span id="default" class="westron-icon-tile" data-glyph="bullets" aria-hidden="true"></span>
     <span id="folder" class="westron-icon-tile" data-glyph="folder" aria-hidden="true"></span>`,
  );
  const masks = await page.evaluate(() =>
    ["unknown", "default", "folder"].map((id) => getComputedStyle(document.getElementById(id), "::before").maskImage),
  );
  expect(masks[0]).toBe(masks[1]);
  expect(masks[0].startsWith("url(")).toBe(true);
  expect(masks[2]).not.toBe(masks[1]);
});

test("a tile inline in a line of text is centred on the line", async ({ page }) => {
  // The words are an inline-block, so their box is one line of the text, 1lh tall, on the same baseline.
  const words = (id, text) => `<span id="${id}" style="display: inline-block">${text}</span>`;
  await mount(
    page,
    `<p class="westron-text" data-role="body.regular" style="inline-size: 30em">${words("before", "Before")}
       <span id="tile" class="westron-icon-tile" data-glyph="tray" aria-hidden="true"></span> after</p>
     <p class="westron-text" data-role="heading.large" style="inline-size: 30em">${words("large", "Lists")}
       <span id="large-tile" class="westron-icon-tile" data-glyph="tray" aria-hidden="true"></span></p>`,
  );
  const centres = await page.evaluate(() =>
    [["before", "tile"], ["large", "large-tile"]].map(([words, tile]) => {
      const centre = (id) => {
        const box = document.getElementById(id).getBoundingClientRect();
        return box.top + box.height / 2;
      };
      return [centre(tile), centre(words)];
    }),
  );
  for (const [tile, words] of centres) expect(Math.abs(tile - words)).toBeLessThan(0.75);
});
