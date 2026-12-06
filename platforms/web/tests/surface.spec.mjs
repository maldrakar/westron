// Surface on the web: every kind of every catalog page held to its bindings in the four themes, with the line the
// contract's description draws in high contrast, no padding and no role of its own; forced colors mark its edge
// (spec/components/surface/surface.spec.yaml, platforms.web).
import { test, expect } from "@playwright/test";
import { pages, themedSections } from "./support.mjs";

const surfacePages = pages.filter((page) => page.component === "surface");

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

/**
 * Runs in the page: each drawn cell's sample surface in each section, the one with the cell's variant and outlined,
 * held to the tokens of its bindings (`cell.tokens`), read from a probe in the same section, so that theme's. The line
 * is the first layer of box-shadow, inset: the hairline when outlined, stroke.thin on a raised or dragged surface in
 * the high-contrast themes, the larger of the two, in container.borderColor, or in the description's
 * color.border.default where the binding gives none (the high-contrast line of a surface that is not outlined); the
 * shadow is the layers after it. Returns the differences.
 */
function measureSurfaces({ cells, sections }) {
  const problems = [];
  const known = new Set([
    "container.background", "container.radius", "container.shadow", "container.borderColor", "container.borderWidth",
  ]);
  for (const name of new Set(cells.flatMap((cell) => Object.keys(cell.tokens)))) {
    if (!known.has(name)) problems.push(`the binding ${name} is not held by measureSurfaces`);
  }
  const v = (path) => `var(--westron-${path.replaceAll(".", "-")})`;
  const layers = (value) => value.split(/,(?![^()]*\))/).map((layer) => layer.trim());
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
    const highContrast = theme.endsWith("-hc");
    for (const cell of cells) {
      if (cell.excluded !== null) continue;
      const where = `${theme} ${cell.column}/${cell.row}`;
      const { variant, outlined } = cell.options;
      const td = section.querySelector(`td[data-column="${cell.column}"][data-row="${cell.row}"]`);
      const surface = td.querySelector(
        `.westron-surface[data-variant="${variant}"]${outlined === "true" ? "[data-outlined]" : ":not([data-outlined])"}`,
      );
      if (!surface) {
        problems.push(`${where}: no ${variant} surface`);
        continue;
      }
      const style = getComputedStyle(surface);
      const check = (what, actual, expected) => {
        if (actual !== expected) problems.push(`${where}: ${what} is ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)}`);
      };
      const tokens = cell.tokens;
      check("container.background", style.backgroundColor, probe({ "background-color": v(tokens["container.background"]) }, "background-color"));
      check("container.radius", style.borderTopLeftRadius, probe({ "border-top-left-radius": v(tokens["container.radius"]) }, "border-top-left-radius"));
      for (const corner of ["borderTopRightRadius", "borderBottomRightRadius", "borderBottomLeftRadius"]) {
        check(`the corner ${corner}`, style[corner], style.borderTopLeftRadius);
      }
      const shadow = layers(style.boxShadow);
      // The line: the binding's width, or the high-contrast line, whichever is wider; none is a zero spread.
      const widths = [];
      if (tokens["container.borderWidth"] !== null) widths.push(v(tokens["container.borderWidth"]));
      if (highContrast && variant !== "sunken") widths.push(v("stroke.thin"));
      const width = widths.length === 0 ? "0px" : `max(${widths.join(", ")})`;
      const lineColor = v(tokens["container.borderColor"] ?? "color.border.default");
      check(
        "the line (container.borderColor, container.borderWidth)",
        shadow[0],
        probe({ "box-shadow": `inset 0 0 0 ${width} ${lineColor}` }, "box-shadow"),
      );
      const cast = tokens["container.shadow"];
      check(
        "container.shadow",
        shadow.slice(1).join(", "),
        cast === null ? probe({ "box-shadow": "0 0 transparent" }, "box-shadow") : probe({ "box-shadow": v(cast) }, "box-shadow"),
      );
      for (const side of ["Top", "Right", "Bottom", "Left"]) {
        check(`padding${side}`, style[`padding${side}`], "0px");
        check(`border${side}Width`, style[`border${side}Width`], "0px");
      }
    }
  }
  return problems;
}

test("the catalog draws every kind, plain and outlined, and nested", () => {
  const sheets = surfacePages.filter((page) => page.supplement === null);
  const drawn = new Set(sheets.flatMap((page) => page.cells.map((cell) => `${cell.options.variant} ${cell.options.outlined}`)));
  expect(drawn.size).toBe(6);
  expect(surfacePages.filter((page) => page.supplement !== null).map((page) => page.sheet)).toEqual(["nesting_outlined-true"]);
});

test.describe("computed styles by data-theme", () => {
  for (const sheet of surfacePages.filter((page) => page.supplement === null)) {
    test(sheet.sheet, async ({ page }) => {
      await open(page, sheet.path);
      expect(await page.evaluate(measureSurfaces, { cells: sheet.cells, sections: themedSections })).toEqual([]);
    });
  }
});

async function mount(page, html) {
  await open(page, "catalog/index.html");
  await page.evaluate((html) => (document.body.innerHTML = html), html);
}

test("a surface keeps the element's own role and lays nothing out; without a variant it draws nothing", async ({ page }) => {
  await mount(
    page,
    `<main>
       <article id="card" class="westron-surface" data-variant="raised" aria-label="Task"><p>Buy milk</p></article>
       <div id="bare" class="westron-surface"><p>Plain</p></div>
     </main>`,
  );
  await expect(page.locator("main")).toMatchAriaSnapshot(`
    - main:
      - article "Task":
        - paragraph: Buy milk
      - paragraph: Plain`);
  const bare = await page.locator("#bare").evaluate((element) => {
    const style = getComputedStyle(element);
    return [style.backgroundColor, style.boxShadow, style.borderTopLeftRadius];
  });
  expect(bare).toEqual(["rgba(0, 0, 0, 0)", "none", "0px"]);
  const card = await page.locator("#card").evaluate((element) => getComputedStyle(element).display);
  expect(card).toBe("block");
});

for (const contrast of ["no-preference", "more"]) {
  test(`data-outlined="false" is no outline; prefers-contrast: ${contrast}`, async ({ page }) => {
    // Set before the page loads, as Button's preference tests do: Firefox keeps the flag a loaded page computed.
    await page.emulateMedia({ contrast });
    await mount(
      page,
      `<div id="plain" class="westron-surface" data-variant="raised" data-outlined="false">a</div>
       <div id="outlined" class="westron-surface" data-variant="raised" data-outlined>b</div>`,
    );
    const spread = (selector) =>
      page.locator(selector).evaluate((element) => /inset/.test(getComputedStyle(element).boxShadow)
        ? getComputedStyle(element).boxShadow.split(/,(?![^()]*\))/)[0].match(/(\S+px)/g).at(-1)
        : "no line");
    const more = contrast === "more";
    expect(await spread("#plain")).toBe(more ? "1px" : "0px");
    expect(await spread("#outlined")).toBe(more ? "1px" : "0.5px");
  });
}

test("every shadow token's value, the fallback's too, follows the line in one box-shadow", async ({ page }) => {
  // Where light-dark() is missing (Safari 17.0 to 17.4), tokens.css gives each theme's value in its fallback block:
  // a theme without a shadow must still be a valid layer after the line, or the whole box-shadow is dropped.
  await mount(page, `<div id="probe"></div>`);
  const invalid = await page.evaluate(() => {
    const values = [];
    const visit = (rules) => {
      for (const rule of rules) {
        if (rule.style) {
          for (const name of rule.style) {
            if (name.startsWith("--westron-shadow-")) values.push([name, rule.style.getPropertyValue(name).trim()]);
          }
        }
        if (rule.cssRules) visit(rule.cssRules);
      }
    };
    for (const sheet of document.styleSheets) visit(sheet.cssRules);
    const probe = document.getElementById("probe");
    return {
      count: values.length,
      invalid: values.filter(([, value]) => {
        probe.style.boxShadow = "";
        probe.style.boxShadow = `inset 0 0 0 1px red, ${value}`;
        return probe.style.boxShadow === "";
      }),
    };
  });
  expect(invalid.count).toBeGreaterThan(10);
  expect(invalid.invalid).toEqual([]);
});

test("forced colors draw the edge as an outline in CanvasText, the shadow gone", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  await mount(
    page,
    `<div id="surface" class="westron-surface" data-variant="dragged">Lifted</div>
     <span id="canvastext" style="forced-color-adjust: none; color: CanvasText"></span>`,
  );
  await page.emulateMedia({ forcedColors: "active" });
  const style = await page.locator("#surface").evaluate((element) => {
    const style = getComputedStyle(element);
    return { outline: style.outlineStyle, color: style.outlineColor, width: style.outlineWidth, shadow: style.boxShadow };
  });
  const canvasText = await page.locator("#canvastext").evaluate((element) => getComputedStyle(element).color);
  expect(style).toEqual({ outline: "solid", color: canvasText, width: "1px", shadow: "none" });
});

test("under forced colors a focused surface keeps the browser's focus ring", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  await mount(
    page,
    `<a id="card" class="westron-surface" data-variant="raised" href="#task">Buy milk</a>
     <div id="still" class="westron-surface" data-variant="raised">Plain</div>`,
  );
  await page.emulateMedia({ forcedColors: "active" });
  const outline = (selector) =>
    page.locator(selector).evaluate((element) => {
      const style = getComputedStyle(element);
      return { style: style.outlineStyle, offset: style.outlineOffset };
    });
  expect(await outline("#still")).toEqual({ style: "solid", offset: "-1px" });
  await page.keyboard.press("Tab");
  expect(await page.evaluate(() => document.activeElement.id)).toBe("card");
  // The browser's ring (auto), not the surface's edge, which a focused surface leaves out.
  expect((await outline("#card")).style).toBe("auto");
  expect(await outline("#still")).toEqual({ style: "solid", offset: "-1px" });
});
