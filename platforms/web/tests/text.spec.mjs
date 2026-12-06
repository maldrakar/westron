// Text on the web: every role of every catalog page held to its typography token's five parts in the four themes, the
// color left to the context, the margins reset; the element's own semantics kept; the sizes following the root font
// size (spec/components/text/text.spec.yaml, platforms.web).
import { test, expect } from "@playwright/test";
import { pages, themedSections } from "./support.mjs";

const textPages = pages.filter((page) => page.component === "text");

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

/**
 * Runs in the page: each drawn cell's text in each section, its five font parts against a probe that takes the role's
 * tokens, its color the section's text.primary, its margins 0. Returns the differences, one line each.
 */
function measureTexts({ cells, sections }) {
  const problems = [];
  const parts = ["font-family", "font-size", "font-weight", "line-height", "letter-spacing"];
  for (const { selector, theme } of sections) {
    const section = document.querySelector(selector);
    const probe = (styles, read) => {
      const element = document.createElement("div");
      for (const [name, value] of Object.entries(styles)) element.style.setProperty(name, value);
      section.append(element);
      const style = getComputedStyle(element);
      const values = read.map((name) => style.getPropertyValue(name));
      element.remove();
      return values;
    };
    for (const cell of cells) {
      if (cell.excluded !== null) continue;
      const where = `${theme} ${cell.column}/${cell.row}`;
      const text = section.querySelector(`td[data-column="${cell.column}"][data-row="${cell.row}"] .westron-text`);
      if (!text) {
        problems.push(`${where}: no text`);
        continue;
      }
      const role = cell.options.role;
      const style = getComputedStyle(text);
      const actual = parts.map((part) => style.getPropertyValue(part));
      const expected = probe(
        Object.fromEntries(parts.map((part) => [part, `var(--westron-typography-${role.replaceAll(".", "-")}-${part})`])),
        parts,
      );
      if (JSON.stringify(actual) !== JSON.stringify(expected)) {
        problems.push(`${where}: the font is ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)}`);
      }
      const tokens = getComputedStyle(section);
      for (const part of parts) {
        if (tokens.getPropertyValue(`--westron-typography-${role.replaceAll(".", "-")}-${part}`).trim() === "") {
          problems.push(`${where}: no token for the ${part} of ${role}`);
        }
      }
      const [color] = probe({ color: "var(--westron-color-text-primary)" }, ["color"]);
      if (style.color !== color) problems.push(`${where}: the color is ${style.color}, not the context's ${color}`);
      for (const side of ["top", "right", "bottom", "left"]) {
        if (style.getPropertyValue(`margin-${side}`) !== "0px") problems.push(`${where}: a ${side} margin`);
      }
    }
  }
  return problems;
}

test("the catalog draws all seventeen roles once", () => {
  const roles = textPages.flatMap((page) => page.cells.map((cell) => cell.options.role));
  expect(new Set(roles).size).toBe(17);
  expect(roles.length).toBe(17);
});

test.describe("computed styles by data-theme", () => {
  for (const sheet of textPages) {
    test(sheet.sheet, async ({ page }) => {
      await open(page, sheet.path);
      expect(await page.evaluate(measureTexts, { cells: sheet.cells, sections: themedSections })).toEqual([]);
    });
  }
});

/** westron's stylesheet alone: the catalog's own frame, which sets its headings' margins unlayered, is taken away. */
async function mount(page, html) {
  await open(page, "catalog/index.html");
  await page.evaluate((html) => {
    document.querySelector('link[href="catalog.css"]').remove();
    document.body.innerHTML = html;
  }, html);
}

const style = (page, selector, properties) =>
  page.locator(selector).evaluate(
    (element, properties) => properties.map((name) => getComputedStyle(element).getPropertyValue(name)),
    properties,
  );

test("the element keeps its own semantics and color; a role adds neither, and a paragraph with no role (a misuse) keeps the inherited font", async ({ page }) => {
  await mount(
    page,
    `<main style="color: var(--westron-color-text-secondary); font: 13px/2 serif">
       <h2 id="heading" class="westron-text" data-role="body.regular">Lists</h2>
       <span id="span" class="westron-text" data-role="heading.large">Inbox</span>
       <p id="none" class="westron-text">Plain</p>
       <span id="secondary" style="color: var(--westron-color-text-secondary)"></span>
     </main>`,
  );
  await expect(page.locator("main")).toMatchAriaSnapshot(`
    - heading "Lists" [level=2]
    - text: Inbox
    - paragraph: Plain`);
  const [secondary] = await style(page, "#secondary", ["color"]);
  for (const id of ["heading", "span", "none"]) {
    expect(await style(page, `#${id}`, ["color", "margin-top", "margin-bottom"]), id).toEqual([secondary, "0px", "0px"]);
  }
  // No role: the font it inherits, untouched.
  expect(await style(page, "#none", ["font-family", "font-size", "line-height"])).toEqual(["serif", "13px", "26px"]);
  // A heading element in a body role draws the body role, not the browser's heading.
  const [body] = await page.evaluate(() => {
    const probe = document.createElement("p");
    probe.style.fontSize = "var(--westron-typography-body-regular-font-size)";
    document.body.append(probe);
    const size = getComputedStyle(probe).fontSize;
    probe.remove();
    return [size];
  });
  expect((await style(page, "#heading", ["font-size", "font-weight"]))).toEqual([body, "400"]);
});

test("the sizes and the tracking follow the root font size", async ({ page }) => {
  await mount(page, `<p id="heading" class="westron-text" data-role="heading.large">Tasks</p>`);
  const read = () => style(page, "#heading", ["font-size", "letter-spacing"]).then((values) => values.map(parseFloat));
  const [size, tracking] = await read();
  await page.evaluate(() => (document.documentElement.style.fontSize = "32px"));
  const [larger, wider] = await read();
  expect(larger / size).toBeCloseTo(2, 5);
  // heading.large is tracked in by 1 % of its size (the contract's description), at every size.
  expect(tracking / size).toBeCloseTo(-0.01, 3);
  expect(wider / larger).toBeCloseTo(-0.01, 3);
});
