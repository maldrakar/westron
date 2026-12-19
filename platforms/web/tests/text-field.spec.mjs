// TextField on the web: every field of every catalog page held to its bindings in the four themes, a framed field's
// capsule or rounded rectangle, an inline one's context, the glyphs at the field's padding and the gap from the text,
// beside the first line and mirrored right to left; typing, a press on a glyph, the keyboard and disabled; printed,
// and drawn in the system's colors under forced colors (spec/components/text-field/text-field.spec.yaml,
// platforms.web).
import { test, expect } from "@playwright/test";
import { pages, themedSections } from "./support.mjs";

const fieldPages = pages.filter((page) => page.component === "text-field");

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

/**
 * Runs in the page: each drawn cell's fields in each section, held to the bindings (`cell.tokens`), a null text font
 * and color to the context's, and to what the description says the bindings cannot: the element by lines, the
 * capsule's height by its line, the glyphs' place and size, the high-contrast outline and the ring's offset. Returns
 * the differences, one line each.
 */
function measureFields({ cells, sections, supplement, firefox }) {
  const problems = [];
  const known = new Set([
    "container.height", "container.shape", "container.radius", "container.paddingHorizontal",
    "container.paddingVertical", "container.background", "container.opacity", "text.font", "text.color",
    "placeholder.color", "container.gap", "leadingIcon.font", "leadingIcon.color", "trailingIcon.font",
    "trailingIcon.color", "focusRing.color", "focusRing.width",
  ]);
  for (const name of new Set(cells.flatMap((cell) => Object.keys(cell.tokens)))) {
    if (!known.has(name)) problems.push(`the binding ${name} is not held by measureFields`);
  }
  const v = (path, part) => `var(--westron-${path.replaceAll(".", "-")}${part ? `-${part}` : ""})`;
  const near = (a, b, tolerance = 0.05) => Math.abs(a - b) <= tolerance;
  const count = { "glyphs-long-text": 1, "glyphs-right-to-left": 1, "search-prompt": 1 }[supplement] ?? 2;
  const glyphs = {
    "glyph-leading": ["magnifier", null], "glyph-trailing": [null, "hash"], "glyphs-both": ["magnifier", "hash"],
    "glyphs-long-text": ["magnifier", "hash"], "glyphs-right-to-left": ["magnifier", "hash"],
    "search-prompt": ["magnifier", null],
  }[supplement] ?? [null, null];
  for (const { selector, theme } of sections) {
    const section = document.querySelector(selector);
    const probe = (styles, read, parent = section) => {
      const element = document.createElement("div");
      for (const [name, value] of Object.entries(styles)) element.style.setProperty(name, value);
      parent.append(element);
      const result = getComputedStyle(element).getPropertyValue(read);
      element.remove();
      return result;
    };
    const px = (value) => parseFloat(probe({ "inline-size": value }, "inline-size"));
    const color = (path) => probe({ color: v(path) }, "color");
    const highContrast = theme.endsWith("-hc");
    for (const cell of cells) {
      if (cell.excluded !== null) continue;
      const where = `${theme} ${cell.column}/${cell.row}`;
      const td = section.querySelector(`td[data-column="${cell.column}"][data-row="${cell.row}"]`);
      const fields = [...td.querySelectorAll(".westron-text-field")];
      if (fields.length !== count) problems.push(`${where}: ${fields.length} fields, expected ${count}`);
      fields.forEach((field, index) => {
        const at = `${where} #${index}`;
        const check = (what, actual, expected) => {
          if (actual !== expected) problems.push(`${at}: ${what} is ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)}`);
        };
        const tokens = cell.tokens;
        const framed = cell.options.variant === "framed";
        const style = getComputedStyle(field);
        const wrapped = field.localName === "label";
        const control = wrapped ? field.querySelector(":scope > .westron-text-field__input") : field;
        const controlStyle = getComputedStyle(control);

        // The element: several lines a <textarea>, one line an <input> (the card's title is one line on any sheet).
        const multiple = control.localName === "textarea";
        const title = supplement === "card-notes" && index === 0;
        check("the element", control.localName, cell.options.lines === "multiple" && !title ? "textarea" : "input");
        check("the variant", field.dataset.variant, cell.options.variant);
        check("the size", field.dataset.size ?? "m", cell.options.size);
        check("data-leading-icon", field.dataset.leadingIcon ?? null, glyphs[0]);
        check("data-trailing-icon", field.dataset.trailingIcon ?? null, glyphs[1]);
        check("disabled", control.disabled, cell.state === "disabled");

        // container: shape, padding, fill, the high-contrast outline, opacity.
        const radius = framed ? (multiple ? probe({ "border-top-left-radius": v(tokens["container.radius"]) }, "border-top-left-radius") : "9999px") : "0px";
        if (framed && !title) check("container.shape", tokens[multiple ? "container.radius" : "container.shape"] !== null, true);
        check("container.shape and container.radius", style.borderTopLeftRadius, radius);
        const padding = tokens["container.paddingHorizontal"];
        const inline = padding === null ? "0px" : probe({ "padding-inline-start": v(padding) }, "padding-inline-start");
        check("container.paddingHorizontal", style.paddingInlineStart, inline);
        check("container.paddingHorizontal at the end", style.paddingInlineEnd, inline);
        const vertical = tokens["container.paddingVertical"];
        check(
          "container.paddingVertical",
          style.paddingTop,
          framed && multiple ? probe({ "padding-top": v(vertical) }, "padding-top") : "0px",
        );
        const fill = tokens["container.background"];
        check("container.background", style.backgroundColor, fill === null ? "rgba(0, 0, 0, 0)" : probe({ "background-color": v(fill) }, "background-color"));
        check(
          "the high-contrast outline",
          style.boxShadow,
          framed
            ? probe({ "box-shadow": `inset 0 0 0 ${highContrast ? v("stroke.thin") : "0px"} ${v("color.border.strong")}` }, "box-shadow")
            : "none",
        );
        const opacity = tokens["container.opacity"];
        check("container.opacity", style.opacity, opacity === null ? "1" : probe({ opacity: v(opacity) }, "opacity"));
        if (wrapped) check("the input's own fill", controlStyle.backgroundColor, "rgba(0, 0, 0, 0)");

        // text.font and text.color: the token's, or, null on an inline field, the context's.
        const font = tokens["text.font"];
        const context = getComputedStyle(field.parentElement);
        for (const property of ["font-size", "font-weight", "line-height", "letter-spacing", "font-family"]) {
          const actual = controlStyle.getPropertyValue(property);
          const expected =
            font === null ? context.getPropertyValue(property) : probe({ "font-size": v(font, "font-size"), [property]: v(font, property) }, property);
          // Firefox never sets a one-line <input> tighter than its font's normal line: Onest's heading.small, 1.294,
          // comes out a pixel taller there. The rest is exact, and every other engine exact.
          const floored =
            firefox && property === "line-height" && control.localName === "input" && parseFloat(actual) > parseFloat(expected) && parseFloat(actual) - parseFloat(expected) <= 1.5;
          if (!floored) check(`text.font's ${property}`, actual, expected);
        }
        const words = tokens["text.color"];
        check("text.color", controlStyle.color, words === null ? context.color : color(words));
        const placeholder = getComputedStyle(control, "::placeholder").color;
        if (placeholder) check("placeholder.color", placeholder, color(tokens["placeholder.color"]));

        // container.height: a framed field at least its height; one line, the capsule is the larger of it and a line.
        const box = field.getBoundingClientRect();
        const lineHeight = parseFloat(controlStyle.lineHeight);
        if (framed) {
          const height = px(v(tokens["container.height"]));
          if (box.height < height - 0.05) problems.push(`${at}: container.height is ${box.height}, under ${height}`);
          if (!multiple && !near(box.height, Math.max(height, lineHeight), 0.5)) problems.push(`${at}: one line is ${box.height} high, expected ${Math.max(height, lineHeight)}`);
        } else {
          check("an inline field's height", tokens["container.height"], null);
        }

        // The glyphs: the text's size in a line's box beside the first line, in their color, the input between them at
        // the gap; the start mirrored right to left.
        if (wrapped) {
          check("container.gap", style.columnGap, probe({ "column-gap": v(tokens["container.gap"]) }, "column-gap"));
          const size = parseFloat(style.fontSize);
          const rightToLeft = style.direction === "rtl";
          const gap = parseFloat(style.columnGap);
          const start = rightToLeft ? box.right - control.getBoundingClientRect().right : control.getBoundingClientRect().left - box.left;
          const end = rightToLeft ? control.getBoundingClientRect().left - box.left : box.right - control.getBoundingClientRect().right;
          const pad = parseFloat(style.paddingInlineStart);
          // A glyph is a line of the field's text, the line-height the field (the label) resolves, text.font's or the
          // context's: not the one-line <input>'s, which Firefox never sets tighter than its font's normal line (above).
          // In Playwright's Linux image system-ui's normal line at body.regular's 17 px is 23 px, a pixel more than
          // body.regular's 22, so there the <input>'s line is 23 and the glyph's, rightly, 22.
          const line = parseFloat(style.lineHeight);
          // The label's line is text.font's (the context's for null), the line the probe above reads: so the glyph's is.
          check(
            "the label's line-height",
            style.lineHeight,
            font === null ? context.lineHeight : probe({ "font-size": v(font, "font-size"), "line-height": v(font, "line-height") }, "line-height"),
          );
          if (!near(start, pad + (glyphs[0] ? size + gap : 0), 0.5)) problems.push(`${at}: the text starts ${start} in, expected ${pad + (glyphs[0] ? size + gap : 0)}`);
          if (!near(end, pad + (glyphs[1] ? size + gap : 0), 0.5)) problems.push(`${at}: the text ends ${end} in, expected ${pad + (glyphs[1] ? size + gap : 0)}`);
          for (const [pseudo, name, part] of [["::before", glyphs[0], "leadingIcon"], ["::after", glyphs[1], "trailingIcon"]]) {
            const glyph = getComputedStyle(field, pseudo);
            if (name === null) {
              check(`no ${part}`, glyph.content, "none");
              continue;
            }
            const glyphFont = tokens[`${part}.font`];
            check(`${part}.font`, glyph.fontSize, glyphFont === null ? context.fontSize : probe({ "font-size": v(glyphFont, "font-size") }, "font-size"));
            if (!near(parseFloat(glyph.width), size)) problems.push(`${at}: ${part} is ${glyph.width} wide, expected ${size}px`);
            if (!near(parseFloat(glyph.height), line, 0.5)) problems.push(`${at}: ${part} is ${glyph.height} high, expected a line, ${line}px`);
            check(`${part}.color`, glyph.backgroundColor, probe({ "background-color": v(tokens[`${part}.color`]) }, "background-color"));
            check(`${part}'s glyph`, glyph.maskImage, probe({ "mask-image": v(`glyph.${name}`) }, "mask-image"));
          }
          check("the glyphs' row", style.alignItems, multiple ? "start" : "center");
        }

        // focusRing: an outline, touching a framed field and space.50 off an inline one.
        if (cell.state === "focus") {
          check("focusRing.color", style.outlineColor, color(tokens["focusRing.color"]));
          check("focusRing.width", style.outlineWidth, probe({ "border-top-width": v(tokens["focusRing.width"]), "border-top-style": "solid" }, "border-top-width"));
          check("the ring's style", style.outlineStyle, "solid");
          check("the ring's offset", style.outlineOffset, framed ? "0px" : probe({ "outline-offset": v("space.50") }, "outline-offset"));
        } else {
          check("focusRing", tokens["focusRing.color"], null);
          check("the ring's style", style.outlineStyle, "none");
        }
        if (wrapped) check("the input's own ring", controlStyle.outlineStyle, "none");
      });
    }
  }
  return problems;
}

test("the catalog draws each size and lines in its states, and the glyphs, grounds and contexts on their sheets", () => {
  const sheets = fieldPages.map((page) => page.sheet);
  for (const size of ["s", "m", "l"]) {
    for (const lines of ["single", "multiple"]) {
      expect(sheets).toContain(`size-${size}_lines-${lines}`);
      for (const glyphs of ["glyph-leading", "glyph-trailing", "glyphs-both"]) expect(sheets).toContain(`${glyphs}_size-${size}_lines-${lines}`);
    }
  }
  for (const sheet of [
    "glyphs-long-text_size-m_lines-single", "glyphs-long-text_size-m_lines-multiple", "glyphs-right-to-left_size-m_lines-single",
    "glyphs-right-to-left_size-m_lines-multiple", "search-prompt_size-m_lines-single", "card-notes_size-m_lines-multiple",
    "secure-field_size-m_lines-single", "on-surface_size-m_lines-single", "on-sunken_size-m_lines-single",
  ]) {
    expect(sheets).toContain(sheet);
  }
  expect(sheets).toHaveLength(33);
  expect(fieldPages[0].cells.map((cell) => `${cell.column}/${cell.row}`)).toEqual([
    "framed/rest", "framed/focus", "framed/disabled", "inline/rest", "inline/focus", "inline/disabled",
  ]);
});

test.describe("computed styles by data-theme", () => {
  for (const sheet of fieldPages) {
    test(sheet.sheet, async ({ page, browserName }) => {
      await open(page, sheet.path);
      const problems = await page.evaluate(measureFields, {
        cells: sheet.cells,
        sections: themedSections,
        supplement: sheet.supplement,
        firefox: browserName === "firefox",
      });
      expect(problems).toEqual([]);
    });
  }
});

async function mount(page, html) {
  await open(page, "catalog/index.html");
  await page.evaluate((html) => (document.body.innerHTML = html), html);
}

const computed = (page, selector, property, pseudo) =>
  page.locator(selector).evaluate((element, [property, pseudo]) => getComputedStyle(element, pseudo).getPropertyValue(property), [property, pseudo ?? null]);

const behaviour = (page) =>
  mount(
    page,
    `<main class="westron-text" data-role="body.regular" style="display: grid; gap: 16px; padding: 20px; inline-size: 20em">
       <input id="name" class="westron-text-field" data-variant="framed" aria-label="List name" placeholder="Untitled">
       <label id="search" class="westron-text-field" data-variant="framed" data-leading-icon="magnifier" data-trailing-icon="hash"><input id="search-input" type="search" class="westron-text-field__input" aria-label="Search" placeholder="Search"></label>
       <textarea id="notes" class="westron-text-field" data-variant="inline" aria-label="Notes" placeholder="Add a note" rows="1"></textarea>
       <input id="off" class="westron-text-field" data-variant="framed" aria-label="Title" disabled>
       <input id="last" aria-label="After">
     </main>`,
  );

test("the keyboard reaches each field and types in it, with westron's ring; disabled is skipped", async ({ page }) => {
  await behaviour(page);
  await page.locator("#name").focus();
  expect(await computed(page, "#name", "outline-style")).toBe("solid");
  expect(await computed(page, "#name", "outline-width")).toBe("2px");
  await page.keyboard.type("Groceries");
  await expect(page.locator("#name")).toHaveValue("Groceries");
  await page.keyboard.press("Tab");
  await expect(page.locator("#search-input")).toBeFocused();
  expect(await computed(page, "#search", "outline-style")).toBe("solid");
  expect(await computed(page, "#search-input", "outline-style")).toBe("none");
  await page.keyboard.press("Tab");
  await expect(page.locator("#notes")).toBeFocused();
  expect(await computed(page, "#notes", "outline-offset")).toBe("4px");
  await page.keyboard.press("Tab");
  await expect(page.locator("#last")).toBeFocused();
  await expect(page.locator("main")).toMatchAriaSnapshot(`
    - textbox "List name": Groceries
    - searchbox "Search"
    - textbox "Notes"
    - textbox "Title" [disabled]
    - textbox "After"`);
});

test("a press on a glyph or the padding focuses the field; the glyphs take no press of their own", async ({ page }) => {
  await behaviour(page);
  const field = await page.locator("#search").boundingBox();
  const padding = parseFloat(await computed(page, "#search", "padding-inline-start"));
  await page.mouse.click(field.x + padding + 4, field.y + field.height / 2);
  await expect(page.locator("#search-input")).toBeFocused();
  expect(await computed(page, "#search", "outline-style")).toBe("solid");
  await page.locator("#last").focus();
  await page.mouse.click(field.x + field.width - 4, field.y + field.height / 2);
  await expect(page.locator("#search-input")).toBeFocused();
  await page.keyboard.type("milk");
  await expect(page.locator("#search-input")).toHaveValue("milk");
});

test("disabled takes no focus and dims the whole field, its glyphs included", async ({ page }) => {
  await mount(
    page,
    `<label id="off" class="westron-text-field" data-variant="framed" data-leading-icon="magnifier"><input id="off-input" class="westron-text-field__input" aria-label="Search" disabled></label>`,
  );
  await page.locator("#off").click({ force: true });
  await expect(page.locator("#off-input")).not.toBeFocused();
  expect(await computed(page, "#off", "opacity")).toBe("0.4");
  expect(await computed(page, "#off-input", "opacity")).toBe("1");
});

test("several lines grow with their text where the engine sizes a field by its content, and are not resized by hand", async ({ page }) => {
  await behaviour(page);
  expect(await computed(page, "#notes", "resize")).toBe("none");
  const before = (await page.locator("#notes").boundingBox()).height;
  await page.locator("#notes").fill("Milk\nApples\nBread");
  const after = (await page.locator("#notes").boundingBox()).height;
  const line = parseFloat(await computed(page, "#notes", "line-height"));
  expect(after - before).toBeCloseTo(2 * line, 0);
});

/** Runs in the page: each field's height, its control's line, whether the control scrolls, and container.height at m. */
const heights = (page, ids) =>
  page.evaluate((ids) => {
    const probe = document.createElement("div");
    probe.style.blockSize = "var(--westron-size-control-m)";
    document.body.append(probe);
    const target = probe.getBoundingClientRect().height;
    probe.remove();
    return Object.fromEntries(
      ids.map((id) => {
        const field = document.getElementById(id);
        const control = field.localName === "label" ? field.querySelector("textarea, input") : field;
        const height = field.getBoundingClientRect().height;
        return [id, { height, target, line: parseFloat(getComputedStyle(control).lineHeight), scrolls: control.scrollHeight > control.clientHeight + 1 }];
      }),
    );
  }, ids);

const groceries = "Milk\nBread\nApples\nEggs\nButter\nCheese\nTea\nRice";

test("a product's max-block-size limits several lines, which scroll past it", async ({ page }) => {
  await mount(
    page,
    `<div style="inline-size: 20em">
       <textarea id="bare" class="westron-text-field" data-variant="framed" aria-label="Notes" style="max-block-size: 6em">${groceries}</textarea>
       <label id="wrapped" class="westron-text-field" data-variant="framed" data-leading-icon="magnifier"><textarea id="wrapped-input" class="westron-text-field__input" aria-label="Notes" style="max-block-size: 6em">${groceries}</textarea></label>
       <textarea id="inline" class="westron-text-field" data-variant="inline" aria-label="Notes" style="max-block-size: 6em">${groceries}</textarea>
     </div>`,
  );
  const sizes = await heights(page, ["bare", "wrapped-input", "inline"]);
  for (const id of ["bare", "wrapped-input", "inline"]) {
    const limit = 6 * parseFloat(await computed(page, `#${id}`, "font-size"));
    expect(sizes[id].height, `${id}'s height`).toBeCloseTo(limit, 0);
    expect(sizes[id].scrolls, `${id} scrolls`).toBe(true);
  }
});

test("a layout that offers less height squeezes several lines to container.height, and they scroll; one line keeps it", async ({ page }) => {
  await mount(
    page,
    `<div style="display: flex; flex-direction: column; block-size: 60px; inline-size: 20em">
       <textarea id="bare" class="westron-text-field" data-variant="framed" aria-label="Notes">${groceries}</textarea>
     </div>
     <div style="display: flex; flex-direction: column; block-size: 60px; inline-size: 20em">
       <label id="wrapped" class="westron-text-field" data-variant="framed" data-leading-icon="magnifier"><textarea class="westron-text-field__input" aria-label="Notes">${groceries}</textarea></label>
     </div>
     <div style="display: flex; flex-direction: column; block-size: 10px; inline-size: 20em">
       <textarea id="bare-10" class="westron-text-field" data-variant="framed" aria-label="Notes">${groceries}</textarea>
       <label id="wrapped-10" class="westron-text-field" data-variant="framed" data-leading-icon="magnifier"><textarea class="westron-text-field__input" aria-label="Notes">${groceries}</textarea></label>
     </div>
     <div style="display: flex; flex-direction: column; block-size: 10px; inline-size: 20em">
       <input id="one" class="westron-text-field" data-variant="framed" aria-label="Title">
       <label id="one-wrapped" class="westron-text-field" data-variant="framed" data-leading-icon="magnifier"><input class="westron-text-field__input" aria-label="Search"></label>
     </div>`,
  );
  const sizes = await heights(page, ["bare", "wrapped", "bare-10", "wrapped-10", "one", "one-wrapped"]);
  for (const id of ["bare", "wrapped"]) {
    expect(sizes[id].height, `${id}'s height`).toBeCloseTo(60, 1);
    expect(sizes[id].scrolls, `${id} scrolls`).toBe(true);
  }
  for (const id of ["bare-10", "wrapped-10"]) {
    expect(sizes[id].height, `${id}'s height`).toBeCloseTo(sizes[id].target, 1);
    expect(sizes[id].scrolls, `${id} scrolls`).toBe(true);
  }
  for (const id of ["one", "one-wrapped"]) expect(sizes[id].height, `${id}'s height`).toBeGreaterThanOrEqual(sizes[id].target - 0.05);
});

test("several lines fill the width they are given and keep it while the person types", async ({ page }) => {
  await mount(
    page,
    `<div id="column" style="display: flex; flex-direction: column; align-items: start; inline-size: 20em">
       <textarea id="bare" class="westron-text-field" data-variant="framed" aria-label="Notes" rows="1"></textarea>
       <label id="wrapped" class="westron-text-field" data-variant="framed" data-leading-icon="magnifier"><textarea id="wrapped-input" class="westron-text-field__input" aria-label="Notes" rows="1"></textarea></label>
       <textarea id="inline" class="westron-text-field" data-variant="inline" aria-label="Notes" rows="1"></textarea>
       <textarea id="own" class="westron-text-field" data-variant="framed" aria-label="Notes" rows="1" style="inline-size: 8em"></textarea>
     </div>`,
  );
  const width = (id) => page.locator(`#${id}`).evaluate((element) => element.getBoundingClientRect().width);
  const column = await width("column");
  for (const id of ["bare", "wrapped", "inline"]) expect(await width(id), id).toBeCloseTo(column, 1);
  expect(await width("own")).toBeLessThan(column / 2);
  await page.locator("#bare").fill("Milk");
  await page.locator("#wrapped-input").fill("Milk");
  await page.locator("#inline").fill("Milk, bread, apples, eggs, butter and a great deal of cheese for the week");
  for (const id of ["bare", "wrapped", "inline"]) expect(await width(id), `${id} while typing`).toBeCloseTo(column, 1);
  const line = parseFloat(await computed(page, "#inline", "line-height"));
  expect((await page.locator("#inline").boundingBox()).height).toBeGreaterThan(1.5 * line);
});

test("the glyphs follow the text and the root font size", async ({ page }) => {
  await mount(
    page,
    `<label id="search" class="westron-text-field" data-variant="framed" data-leading-icon="magnifier"><input class="westron-text-field__input" aria-label="Search"></label>`,
  );
  const size = () => computed(page, "#search", "width", "::before").then(parseFloat);
  const before = await size();
  await page.evaluate(() => (document.documentElement.style.fontSize = "32px"));
  expect(await size()).toBeCloseTo(2 * before, 0);
});

test("the glyphs print", async ({ page }) => {
  await mount(
    page,
    `<label id="search" class="westron-text-field" data-variant="framed" data-leading-icon="magnifier" data-trailing-icon="hash"><input class="westron-text-field__input" aria-label="Search"></label>`,
  );
  await page.emulateMedia({ media: "print" });
  expect(await computed(page, "#search", "print-color-adjust", "::before")).toBe("exact");
  expect(await computed(page, "#search", "print-color-adjust", "::after")).toBe("exact");
});

test("forced colors keep a framed field's edge in the same box, the glyphs in the field's text color, the ring", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  await mount(
    page,
    `<label id="search" class="westron-text-field" data-variant="framed" data-leading-icon="magnifier" data-westron-state="focus"><input class="westron-text-field__input" aria-label="Search"></label>
     <label id="off" class="westron-text-field" data-variant="inline" data-trailing-icon="hash"><input class="westron-text-field__input" aria-label="Tag" disabled></label>
     <span id="system" style="forced-color-adjust: none"></span>`,
  );
  const before = await page.locator("#search").boundingBox();
  await page.emulateMedia({ forcedColors: "active" });
  const system = (color) =>
    page.evaluate((color) => {
      const probe = document.getElementById("system");
      probe.style.color = color;
      return getComputedStyle(probe).color;
    }, color);
  const after = await page.locator("#search").boundingBox();
  expect(after.width).toBeCloseTo(before.width, 1);
  expect(after.height).toBeCloseTo(before.height, 1);
  expect(await computed(page, "#search", "border-top-style")).toBe("solid");
  expect(await computed(page, "#search", "background-color", "::before")).toBe(await system("FieldText"));
  expect(await computed(page, "#off", "background-color", "::after")).toBe(await system("GrayText"));
  expect(await computed(page, "#search", "outline-style")).toBe("solid");
});

test("a field with no data-variant draws only westron.base's reset", async ({ page }) => {
  await mount(page, `<input id="plain" class="westron-text-field" aria-label="Plain">`);
  expect(await computed(page, "#plain", "appearance")).toBe("none");
  expect(await computed(page, "#plain", "background-color")).toBe("rgba(0, 0, 0, 0)");
  expect(await computed(page, "#plain", "border-top-left-radius")).toBe("0px");
});

test("data-text-field-animates-from-row animates single-line framed fields and respects leadingIcon, false override, and reduced motion", async ({ page }) => {
  await mount(
    page,
    `<div data-text-field-animates-from-row>
       <input id="framed" class="westron-text-field" data-variant="framed" aria-label="Name" value="Groceries">
       <label id="with-leading" class="westron-text-field" data-variant="framed" data-leading-icon="magnifier"><input class="westron-text-field__input" aria-label="Search"></label>
       <textarea id="multi" class="westron-text-field" data-variant="framed" aria-label="Notes">Milk</textarea>
       <input id="inline" class="westron-text-field" data-variant="inline" aria-label="Title">
       <input id="off" class="westron-text-field" data-variant="framed" data-text-field-animates-from-row="false" aria-label="Off">
     </div>
     <input id="resting" class="westron-text-field" data-variant="framed" aria-label="Resting">`,
  );
  expect(await computed(page, "#framed", "animation-name")).toBe(
    "westron-text-field-from-row-surface, westron-text-field-from-row-padding",
  );
  expect(await computed(page, "#with-leading", "animation-name")).toBe("westron-text-field-from-row-surface");
  expect(await computed(page, "#multi", "animation-name")).toBe("none");
  expect(await computed(page, "#inline", "animation-name")).toBe("none");
  expect(await computed(page, "#off", "animation-name")).toBe("none");
  expect(await computed(page, "#resting", "animation-name")).toBe("none");

  await page.emulateMedia({ reducedMotion: "reduce" });
  expect(await computed(page, "#framed", "animation-name")).toBe("westron-text-field-from-row-surface");
  expect(await computed(page, "#with-leading", "animation-name")).toBe("westron-text-field-from-row-surface");
});
