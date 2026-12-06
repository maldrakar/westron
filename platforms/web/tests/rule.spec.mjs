// Rule on the web: every rule of every catalog page held to its bindings in the four themes, across its column or
// as tall as its row; a labelled rule's label in heading.overline, truncated with an ellipsis but read whole, the line
// after it; hidden from assistive technology without a label, the product's heading with one; forced colors draw the
// line in CanvasText (spec/components/rule/rule.spec.yaml, platforms.web).
import { test, expect } from "@playwright/test";
import { pages, themedSections } from "./support.mjs";

const rulePages = pages.filter((page) => page.component === "rule");
const longName = "Household errands, repairs and everything for the garden".toUpperCase();

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

/**
 * Runs in the page: each drawn cell's rules in each section, held to the tokens of their bindings (`cell.tokens`),
 * read from a probe in the same section. An unlabelled rule is its line: its thickness across, the length of its
 * column (horizontal) or of its row (vertical) along, its color, square ends or a capsule's; no margin, border or
 * padding. A labelled rule (`labelled`) is a row: the label in label.font and label.color, container.gap, and the line
 * on its ::after. Returns the differences, one line each.
 */
function measureRules({ cells, sections, labelled }) {
  const problems = [];
  const known = new Set(["line.color", "line.thickness", "line.shape", "container.gap", "label.font", "label.color"]);
  for (const name of new Set(cells.flatMap((cell) => Object.keys(cell.tokens)))) {
    if (!known.has(name)) problems.push(`the binding ${name} is not held by measureRules`);
  }
  const v = (path, part) => `var(--westron-${path.replaceAll(".", "-")}${part ? `-${part}` : ""})`;
  const near = (a, b) => Math.abs(a - b) < 0.02;
  for (const { selector, theme } of sections) {
    const section = document.querySelector(selector);
    const probe = (styles, read) => {
      const element = document.createElement("div");
      for (const [name, value] of Object.entries(styles)) element.style.setProperty(name, value);
      section.append(element);
      const style = getComputedStyle(element);
      const result = Array.isArray(read) ? read.map((name) => style.getPropertyValue(name)) : style.getPropertyValue(read);
      element.remove();
      return result;
    };
    for (const cell of cells) {
      if (cell.excluded !== null) continue;
      const where = `${theme} ${cell.column}/${cell.row}`;
      const check = (what, actual, expected) => {
        if (actual !== expected) problems.push(`${where}: ${what} is ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)}`);
      };
      const tokens = cell.tokens;
      const td = section.querySelector(`td[data-column="${cell.column}"][data-row="${cell.row}"]`);
      const thickness = parseFloat(probe({ width: v(tokens["line.thickness"]) }, "width"));
      const color = probe({ "background-color": v(tokens["line.color"]) }, "background-color");
      const vertical = cell.options.axis === "vertical";
      const lines = [...td.querySelectorAll("hr.westron-rule")];
      if (lines.length !== (labelled && vertical ? 0 : 1)) problems.push(`${where}: ${lines.length} unlabelled rules`);
      for (const line of lines) {
        const style = getComputedStyle(line);
        const box = line.getBoundingClientRect();
        const along = line.parentElement.getBoundingClientRect();
        const across = vertical ? box.width : box.height;
        if (!near(across, thickness)) problems.push(`${where}: line.thickness is ${across}px, expected ${thickness}px`);
        const length = vertical ? box.height : box.width;
        const room = vertical ? along.height : along.width;
        if (!near(length, room)) problems.push(`${where}: the line is ${length}px long, its ${vertical ? "row" : "column"} ${room}px`);
        check("line.color", style.backgroundColor, color);
        const shape = tokens["line.shape"];
        const radius = parseFloat(style.borderTopLeftRadius);
        if (shape === "capsule" ? !(radius >= thickness / 2) : radius !== 0) {
          problems.push(`${where}: line.shape: a radius of ${style.borderTopLeftRadius}, expected ${shape ?? "none"}`);
        }
        for (const side of ["Top", "Right", "Bottom", "Left"]) {
          check(`margin${side}`, style[`margin${side}`], "0px");
          check(`border${side}Width`, style[`border${side}Width`], "0px");
        }
      }
      if (!labelled || vertical) continue;
      const headings = [...td.querySelectorAll("h3.westron-rule")];
      if (headings.length !== 2) problems.push(`${where}: ${headings.length} labelled rules`);
      const font = ["font-family", "font-size", "font-weight", "line-height", "letter-spacing"];
      const expectedFont = probe(Object.fromEntries(font.map((part) => [part, v(tokens["label.font"], part)])), font);
      const labelColor = probe({ color: v(tokens["label.color"]) }, "color");
      const gap = probe({ "column-gap": v(tokens["container.gap"]) }, "column-gap");
      for (const heading of headings) {
        const label = heading.querySelector(":scope > .westron-rule__label");
        const style = getComputedStyle(heading);
        const after = getComputedStyle(heading, "::after");
        const labelStyle = getComputedStyle(label);
        check("container.gap", style.columnGap, gap);
        check("the heading's margin", style.margin, "0px");
        check("label.color", labelStyle.color, labelColor);
        font.forEach((part, index) => check(`label.font ${part}`, labelStyle.getPropertyValue(part), expectedFont[index]));
        check("the line's color", after.backgroundColor, color);
        check("the line's thickness", parseFloat(after.blockSize).toFixed(2), thickness.toFixed(2));
        check("the line's grow", after.flexGrow, "1");
        check("the label's overflow", labelStyle.textOverflow, "ellipsis");
        const room = heading.getBoundingClientRect().width;
        const width = label.getBoundingClientRect().width;
        const long = label.textContent === "Household errands, repairs and everything for the garden".toUpperCase();
        if (long) {
          if (!(label.scrollWidth > label.clientWidth)) problems.push(`${where}: the long label is not truncated`);
          if (!(width <= room - parseFloat(gap) + 0.5)) problems.push(`${where}: the long label leaves no gap: ${width} of ${room}`);
        } else if (!(width < room / 2) || label.scrollWidth > label.clientWidth) {
          problems.push(`${where}: the short label is ${width}px of ${room}px, or truncated`);
        }
      }
    }
  }
  return problems;
}

test("the catalog draws both axes of both purposes, and labels", () => {
  const drawn = new Set(rulePages.flatMap((page) => page.cells.map((cell) => `${cell.options.axis} ${cell.options.purpose}`)));
  expect(drawn.size).toBe(4);
  expect(rulePages.filter((page) => page.supplement !== null).map((page) => page.sheet)).toEqual(["labelled_purpose-separator"]);
});

test.describe("computed styles by data-theme", () => {
  for (const sheet of rulePages) {
    test(sheet.sheet, async ({ page }) => {
      await open(page, sheet.path);
      const labelled = sheet.supplement === "labelled";
      expect(await page.evaluate(measureRules, { cells: sheet.cells, sections: themedSections, labelled })).toEqual([]);
    });
  }
});

async function mount(page, html) {
  await open(page, "catalog/index.html");
  await page.evaluate((html) => (document.body.innerHTML = html), html);
}

test("an unlabelled rule is hidden; a labelled one is the product's heading, its label read whole", async ({ page }) => {
  await page.setViewportSize({ width: 320, height: 400 });
  await mount(
    page,
    `<main style="inline-size: 160px">
       <h2 class="westron-rule"><span class="westron-rule__label">${longName}</span></h2>
       <p>Reports</p>
       <hr class="westron-rule" aria-hidden="true">
       <p>Garden</p>
     </main>`,
  );
  await expect(page.locator("main")).toMatchAriaSnapshot(`
    - main:
      - heading "${longName}" [level=2]
      - paragraph: Reports
      - paragraph: Garden`);
  const label = page.locator(".westron-rule__label");
  expect(await label.evaluate((element) => element.scrollWidth > element.clientWidth)).toBe(true);
});

test("a vertical rule stands as tall as the row of a flex container, across a block's width without one", async ({ page }) => {
  await mount(
    page,
    `<div id="row" style="display: flex; gap: 8px; align-items: center"><span style="font-size: 40px">Tall</span>
       <hr id="vertical" class="westron-rule" data-axis="vertical" aria-hidden="true"><span>Short</span></div>
     <div style="inline-size: 200px"><hr id="horizontal" class="westron-rule" aria-hidden="true"></div>`,
  );
  const sizes = await page.evaluate(() => ({
    row: document.getElementById("row").getBoundingClientRect().height,
    vertical: document.getElementById("vertical").getBoundingClientRect().height,
    horizontal: document.getElementById("horizontal").getBoundingClientRect().width,
  }));
  expect(sizes.vertical).toBeCloseTo(sizes.row, 1);
  expect(sizes.horizontal).toBeCloseTo(200, 1);
});

test("forced colors draw the line in CanvasText, labelled or not", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  await mount(
    page,
    `<hr id="line" class="westron-rule" data-purpose="insertion" aria-hidden="true">
     <h2 id="labelled" class="westron-rule"><span class="westron-rule__label">Work</span></h2>
     <span id="canvastext" style="forced-color-adjust: none; color: CanvasText"></span>`,
  );
  await page.emulateMedia({ forcedColors: "active" });
  const seen = await page.evaluate(() => ({
    line: getComputedStyle(document.getElementById("line")).backgroundColor,
    labelled: getComputedStyle(document.getElementById("labelled"), "::after").backgroundColor,
    canvasText: getComputedStyle(document.getElementById("canvastext")).color,
  }));
  expect(seen.line).toBe(seen.canvasText);
  expect(seen.labelled).toBe(seen.canvasText);
});

test("a rule spans a centred flex column and a centred grid; along a flex row it takes flex: 1", async ({ page }) => {
  const rules = `<hr class="westron-rule" aria-hidden="true">
     <h3 class="westron-rule"><span class="westron-rule__label">Work</span></h3>`;
  await mount(
    page,
    `<div id="column" style="display: flex; flex-direction: column; align-items: center; inline-size: 300px">
       <span>Above</span>${rules}<span>Below</span></div>
     <div id="grid" style="display: grid; justify-items: center; align-items: center; inline-size: 300px">
       <span>Above</span>${rules}<span>Below</span></div>
     <div id="row" style="display: flex; align-items: center; inline-size: 300px">
       <hr id="bare" class="westron-rule" aria-hidden="true"><hr id="grown" class="westron-rule" style="flex: 1"
         aria-hidden="true"></div>
     <div id="vertical-grid" style="display: grid; grid-template-columns: auto auto auto; place-items: center">
       <span style="font-size: 40px">Tall</span><hr class="westron-rule" data-axis="vertical" aria-hidden="true">
       <span>Short</span></div>`,
  );
  const seen = await page.evaluate(() => {
    const width = (element) => element.getBoundingClientRect().width;
    const height = (element) => element.getBoundingClientRect().height;
    const inside = (id) => [...document.getElementById(id).querySelectorAll(".westron-rule")].map(width);
    const grid = document.getElementById("vertical-grid");
    return {
      column: inside("column"),
      grid: inside("grid"),
      bare: width(document.getElementById("bare")),
      grown: width(document.getElementById("grown")),
      verticalHeight: height(grid.querySelector(".westron-rule")),
      verticalWidth: width(grid.querySelector(".westron-rule")),
      row: height(grid),
    };
  });
  for (const value of [...seen.column, ...seen.grid]) expect(value).toBeCloseTo(300, 1);
  expect(seen.bare).toBe(0);
  expect(seen.grown).toBeCloseTo(300, 1);
  expect(seen.verticalHeight).toBeCloseTo(seen.row, 1);
  expect(seen.verticalWidth).toBeGreaterThan(0);
});

test("a labelled rule draws the horizontal separator whatever its data attributes say", async ({ page }) => {
  const label = `<span class="westron-rule__label">Work</span>`;
  await mount(
    page,
    `<h3 id="plain" class="westron-rule">${label}</h3>
     <h3 id="vertical" class="westron-rule" data-axis="vertical">${label}</h3>
     <h3 id="insertion" class="westron-rule" data-purpose="insertion">${label}</h3>`,
  );
  const lines = await page.evaluate(() =>
    ["plain", "vertical", "insertion"].map((id) => {
      const heading = document.getElementById(id);
      const after = getComputedStyle(heading, "::after");
      return [
        after.backgroundColor, after.blockSize, after.borderTopLeftRadius, heading.getBoundingClientRect().width,
      ];
    }),
  );
  expect(lines[1]).toEqual(lines[0]);
  expect(lines[2]).toEqual(lines[0]);
});

test("the line prints, labelled or not", async ({ page }) => {
  await mount(
    page,
    `<hr id="line" class="westron-rule" aria-hidden="true">
     <h2 id="labelled" class="westron-rule"><span class="westron-rule__label">Work</span></h2>`,
  );
  await page.emulateMedia({ media: "print" });
  const adjust = await page.evaluate(() => [
    getComputedStyle(document.getElementById("line")).printColorAdjust,
    getComputedStyle(document.getElementById("labelled"), "::after").printColorAdjust,
  ]);
  expect(adjust).toEqual(["exact", "exact"]);
});
