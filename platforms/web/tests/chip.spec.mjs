// Chip on the web: every chip of every catalog page held to its bindings in the four themes, its three forms each
// their native element, the hit area of the two that take presses, the check of a lit chip, the list's fill from
// data-category and a long label's ellipsis; the keyboard, the pointer, disabled and a finger; printed, and drawn in
// the system's colors under forced colors (spec/components/chip/chip.spec.yaml, platforms.web).
import { test, expect } from "@playwright/test";
import { pages, themedSections } from "./support.mjs";

const chipPages = pages.filter((page) => page.component === "chip");
const categories = ["blue", "sky", "teal", "emerald", "green", "olive", "amber", "orange", "red", "pink", "violet", "indigo"];

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

/**
 * Runs in the page: each drawn cell's chips in each section, held to the bindings (`cell.tokens`) or, lit in a
 * supplement, to the accent's steps or the list's fill and on-fill, and to what the description says the bindings
 * cannot: the element of each form, the hit area, the check in the icon's place or before the words, the
 * high-contrast outline and the ellipsis. Returns the differences, one line each.
 */
function measureChips({ cells, sections, supplement, categories }) {
  const problems = [];
  const known = new Set([
    "container.height", "container.shape", "container.paddingHorizontal", "container.gap", "container.background",
    "container.opacity", "container.pressMotion", "container.hoverMotion", "container.checkMotion", "label.font",
    "label.color", "icon.font", "icon.color", "focusRing.color", "focusRing.width",
  ]);
  for (const name of new Set(cells.flatMap((cell) => Object.keys(cell.tokens)))) {
    if (!known.has(name)) problems.push(`the binding ${name} is not held by measureChips`);
  }
  const v = (path, part) => `var(--westron-${path.replaceAll(".", "-")}${part ? `-${part}` : ""})`;
  const near = (a, b, tolerance = 0.05) => Math.abs(a - b) <= tolerance;
  // A chip drawn lit runs no motion: its check's fade is a transition, which only a change of state starts.
  for (const animation of document.getAnimations()) {
    problems.push(`a motion runs at load: ${animation.effect.pseudoElement ?? ""} ${animation.transitionProperty ?? animation.animationName}`);
  }
  const lit = supplement === "lit" || supplement?.startsWith("list-colors-");
  const count = supplement?.startsWith("list-colors-") ? 3 : supplement?.startsWith("text-only-") ? 2 : 1;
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
    const px = (value) => parseFloat(probe({ "inline-size": value }, "inline-size"));
    const color = (path) => probe({ color: v(path) }, "color");
    const highContrast = theme.endsWith("-hc");
    for (const cell of cells) {
      if (cell.excluded !== null) continue;
      const where = `${theme} ${cell.column}/${cell.row}`;
      const td = section.querySelector(`td[data-column="${cell.column}"][data-row="${cell.row}"]`);
      const chips = [...td.querySelectorAll(".westron-chip")];
      if (chips.length !== count) problems.push(`${where}: ${chips.length} chips, expected ${count}`);
      chips.forEach((chip, index) => {
        const at = `${where} #${index}`;
        const check = (what, actual, expected) => {
          if (actual !== expected) problems.push(`${at}: ${what} is ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)}`);
        };
        const tokens = cell.tokens;
        const form = cell.options.form;
        const style = getComputedStyle(chip);
        const input = chip.querySelector(":scope > .westron-chip__input");
        const icon = chip.querySelector(":scope > .westron-chip__icon");
        const label = chip.querySelector(":scope > .westron-chip__label");

        // The form's element.
        check("the element", chip.localName, { selectable: "label", pressable: "button", static: "span" }[form]);
        if (form === "selectable") check("the input", input?.type, "checkbox");
        else check("an input", input, null);
        const checked = input?.checked ?? false;
        check("checked", checked, lit || cell.state === "checked");
        check("disabled", (input ?? chip).disabled ?? false, cell.state === "disabled");
        const category = chip.closest("[data-category]")?.dataset.category;
        if (supplement?.startsWith("list-colors-")) {
          const start = (Number(supplement.slice("list-colors-".length)) - 1) * 3;
          check("the list's color", category, categories[start + index]);
        }
        const known = categories.includes(category);

        // container: height, shape, padding, gap, the high-contrast outline.
        const scale = cell.state === "pressed" && form !== "static" ? 0.98 : 1;
        const box = chip.getBoundingClientRect();
        const lineHeight = parseFloat(style.lineHeight);
        const height = Math.max(px(v(tokens["container.height"])), lineHeight);
        if (!near(box.height / scale, height)) problems.push(`${at}: container.height is ${box.height / scale}, expected ${height}`);
        check("container.shape", style.borderTopLeftRadius, "9999px");
        const padding = probe({ "padding-inline-start": v(tokens["container.paddingHorizontal"]) }, "padding-inline-start");
        check("container.paddingHorizontal", style.paddingInlineStart, padding);
        check("container.paddingHorizontal at the end", style.paddingInlineEnd, padding);
        check("container.gap", style.columnGap, probe({ "column-gap": v(tokens["container.gap"]) }, "column-gap"));
        check(
          "the high-contrast outline",
          style.boxShadow,
          highContrast
            ? probe({ "box-shadow": `inset 0 0 0 ${v("stroke.thin")} ${v("color.border.strong")}` }, "box-shadow")
            : probe({ "box-shadow": `inset 0 0 0 0px ${v("color.border.strong")}` }, "box-shadow"),
        );

        // container.background, label.color and icon.color: a lit chip in a supplement keeps the list's fill in every
        // state, or takes the accent's step for the row's state.
        let fill = tokens["container.background"];
        let words = tokens["label.color"];
        let glyph = tokens["icon.color"];
        if (lit) {
          const step = { hover: "-hover", pressed: "-pressed" }[cell.state] ?? "";
          fill = known ? `color.category.${category}.fill` : `color.background.accent${cell.state === "disabled" ? "" : step}`;
          words = glyph = known ? `color.category.${category}.on-fill` : "color.text.on-accent";
        } else if (checked && known) {
          fill = `color.category.${category}.fill`;
          words = glyph = `color.category.${category}.on-fill`;
        }
        check("container.background", style.backgroundColor, probe({ "background-color": v(fill) }, "background-color"));
        check("label.color", getComputedStyle(label).color, color(words));
        if (icon) check("icon.color", getComputedStyle(icon).color, color(glyph));

        // label.font, and icon.font: the icon at the label's text role, the symbol's small scale.
        const labelStyle = getComputedStyle(label);
        const font = tokens["label.font"];
        for (const [property, part] of [["font-size", "font-size"], ["font-weight", "font-weight"], ["line-height", "line-height"], ["letter-spacing", "letter-spacing"]]) {
          check(`label.font's ${property}`, labelStyle.getPropertyValue(property), probe({ "font-size": v(font, "font-size"), [property]: v(font, part) }, property));
        }
        check("label.font's family", labelStyle.fontFamily, probe({ "font-family": v(font, "font-family") }, "font-family"));
        check("label's ellipsis", labelStyle.textOverflow, "ellipsis");
        if (icon) {
          const glyphElement = icon.querySelector(".westron-icon");
          check("icon.font", getComputedStyle(glyphElement).fontSize, probe({ "font-size": v(tokens["icon.font"], "font-size") }, "font-size"));
          const size = 0.8 * parseFloat(getComputedStyle(glyphElement).fontSize);
          if (!near(parseFloat(getComputedStyle(glyphElement).width), size)) problems.push(`${at}: the icon is ${getComputedStyle(glyphElement).width}, expected ${size}px`);
          check("the icon's alignment", getComputedStyle(glyphElement).verticalAlign, "baseline");
        }

        // The check: in the icon's place, the icon faded out under it, or before a label of text alone, where unlit it
        // is out of the row and takes no room. Both fade with container.checkMotion.
        const mark = icon ? getComputedStyle(icon, "::after") : getComputedStyle(chip, "::before");
        if (form === "selectable") {
          check("the check", mark.content, '""');
          check("the check's glyph", mark.maskImage, probe({ "mask-image": v("glyph.check") }, "mask-image"));
          check("the check's opacity", mark.opacity, checked ? "1" : "0");
          if (icon) check("the icon under the check", getComputedStyle(icon.firstElementChild).opacity, checked ? "0" : "1");
          else check("the check's room", mark.position, checked ? "static" : "absolute");
          const fade = probe({ "transition-duration": v(tokens["container.checkMotion"], "duration") }, "transition-duration");
          if (checked || icon) check("container.checkMotion", mark.transitionDuration.split(", ")[0], fade);
          if (checked) check("the check's color", mark.backgroundColor, probe({ "background-color": v(glyph) }, "background-color"));
        } else {
          check("no check", mark.content, "none");
        }

        // Motion: the fill's hover and check fades, the press scale.
        const durations = style.transitionDuration.split(", ");
        const duration = (path) => probe({ "transition-duration": v(path, "duration") }, "transition-duration");
        const pressing = cell.state === "pressed" && form !== "static" ? "pressMotion" : "hoverMotion";
        check(`container.${pressing} on the fill`, durations[0], duration(tokens[`container.${pressing}`]));
        check("container.checkMotion on the words", durations[1], duration(tokens["container.checkMotion"]));
        check("container.pressMotion", durations[2], duration(tokens["container.pressMotion"]));
        check("the press scale", style.transform, scale === 1 ? "none" : "matrix(0.98, 0, 0, 0.98, 0, 0)");

        // container.opacity.
        const opacity = tokens["container.opacity"];
        check("container.opacity", style.opacity, opacity === null ? "1" : probe({ opacity: v(opacity) }, "opacity"));

        // focusRing: an outline around the capsule, space.25 off it.
        if (cell.state === "focus") {
          check("focusRing.color", style.outlineColor, color(tokens["focusRing.color"]));
          check("focusRing.width", style.outlineWidth, probe({ "border-top-width": v(tokens["focusRing.width"]), "border-top-style": "solid" }, "border-top-width"));
          check("the ring's style", style.outlineStyle, "solid");
          check("the ring's offset", style.outlineOffset, probe({ "outline-offset": v("space.25") }, "outline-offset"));
        } else {
          check("the ring's style", style.outlineStyle, "none");
        }

        // The hit area of the forms that take presses: size.target.minimum high and at least as wide.
        const target = px(v("size.target.minimum"));
        if (form !== "static") {
          const reach = parseFloat(style.marginTop);
          if (box.height / scale + 2 * reach < target - 0.05) problems.push(`${at}: the hit area is ${box.height / scale + 2 * reach} high`);
          if (box.width / scale < target - 0.05) problems.push(`${at}: the chip is ${box.width / scale} wide`);
          const area = input ? input.getBoundingClientRect() : null;
          if (area && !near(area.height / scale, box.height / scale + 2 * reach)) problems.push(`${at}: the input covers ${area.height / scale}`);
        } else {
          check("the static chip's margin", style.marginTop, "0px");
        }

        // A long label in a narrow place: one line, cut with an ellipsis.
        if (chip.parentElement.style.maxInlineSize) {
          if (label.scrollWidth <= label.clientWidth) problems.push(`${at}: the long label is not cut`);
          if (!near(box.height / scale, height)) problems.push(`${at}: the long label wraps`);
        }
      });
    }
  }
  return problems;
}

test("the catalog draws each form's states, lit chips, the list colors, text alone and a long label", () => {
  expect(chipPages.map((page) => page.sheet).sort()).toEqual([
    "form-pressable", "form-selectable", "form-static", "list-colors-1_form-selectable", "list-colors-2_form-selectable",
    "list-colors-3_form-selectable", "list-colors-4_form-selectable", "lit_form-selectable", "long-label_form-pressable",
    "long-label_form-selectable", "long-label_form-static", "text-only-pressable_form-pressable",
    "text-only-selectable_form-selectable",
  ]);
});

test.describe("computed styles by data-theme", () => {
  for (const sheet of chipPages) {
    test(sheet.sheet, async ({ page }) => {
      await open(page, sheet.path);
      const problems = await page.evaluate(measureChips, {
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

const computed = (page, selector, property, pseudo) =>
  page.locator(selector).evaluate((element, [property, pseudo]) => getComputedStyle(element, pseudo).getPropertyValue(property), [property, pseudo ?? null]);

const token = (page, path, property = "background-color") =>
  page.evaluate(
    ([path, property]) => {
      const probe = document.createElement("div");
      probe.style.setProperty(property, `var(--westron-${path.replaceAll(".", "-")})`);
      document.body.append(probe);
      const value = getComputedStyle(probe).getPropertyValue(property);
      probe.remove();
      return value;
    },
    [path, property],
  );

const slots = (glyph = "hash") =>
  `<span class="westron-chip__icon"><span class="westron-icon" data-glyph="${glyph}" aria-hidden="true"></span></span>`;

const behaviour = (page) =>
  mount(
    page,
    `<main style="display: flex; flex-wrap: wrap; gap: 8px; padding: 20px">
       <input id="field" aria-label="Before">
       <label id="work" class="westron-chip" data-variant="chip"><input id="work-input" type="checkbox" class="westron-chip__input">${slots()}<span class="westron-chip__label">Work</span></label>
       <button id="add" type="button" class="westron-chip" data-variant="chip">${slots("plus")}<span class="westron-chip__label">Add a tag</span></button>
       <span id="tag" class="westron-chip" data-variant="chip">${slots()}<span class="westron-chip__label">Home</span></span>
       <label id="off" class="westron-chip" data-variant="chip"><input id="off-input" type="checkbox" class="westron-chip__input" disabled><span class="westron-chip__label">Archive</span></label>
       <button id="dim" type="button" class="westron-chip" data-variant="chip" disabled><span class="westron-chip__label">Later</span></button>
       <input id="last" aria-label="After">
     </main>`,
  ).then(() =>
    page.evaluate(() => {
      window.clicks = 0;
      document.getElementById("add").addEventListener("click", () => window.clicks++);
      document.getElementById("dim").addEventListener("click", () => window.clicks++);
    }),
  );

test("the keyboard reaches the selectable and pressable chips, with the ring around the capsule; static and disabled are skipped", async ({ page, browserName }) => {
  await behaviour(page);
  await page.locator("#field").focus();
  const tab = browserName === "webkit" ? "Alt+Tab" : "Tab";
  await page.keyboard.press(tab);
  await expect(page.locator("#work-input")).toBeFocused();
  expect(await computed(page, "#work", "outline-style")).toBe("solid");
  expect(await computed(page, "#work", "outline-color")).toBe(await token(page, "color.border.focus", "color"));
  await page.keyboard.press("Space");
  await expect(page.locator("#work-input")).toBeChecked();
  await expect.poll(() => computed(page, "#work", "background-color")).toBe(await token(page, "color.background.accent"));
  await page.keyboard.press(tab);
  await expect(page.locator("#add")).toBeFocused();
  expect(await computed(page, "#add", "outline-style")).toBe("solid");
  await page.keyboard.press("Enter");
  await page.keyboard.press("Space");
  expect(await page.evaluate(() => window.clicks)).toBe(2);
  await page.keyboard.press(tab);
  await expect(page.locator("#last")).toBeFocused();
  await expect(page.locator("main")).toMatchAriaSnapshot(`
    - textbox "Before"
    - checkbox "Work" [checked]
    - button "Add a tag"
    - text: Home
    - checkbox "Archive" [disabled]
    - button "Later" [disabled]
    - textbox "After"`);
});

test("a click toggles a selectable chip with no ring, and hover and press tint the fill and scale it", async ({ page }) => {
  await behaviour(page);
  // The input over the chip takes the pointer: move to the words, which a locator's hover would refuse as covered.
  const words = await page.locator("#work .westron-chip__label").boundingBox();
  await page.mouse.move(words.x + words.width / 2, words.y + words.height / 2);
  await expect.poll(() => computed(page, "#work", "background-color")).toBe(await token(page, "color.background.muted-hover"));
  await page.mouse.down();
  await expect.poll(() => computed(page, "#work", "background-color")).toBe(await token(page, "color.background.muted-pressed"));
  await expect.poll(() => computed(page, "#work", "transform")).toBe("matrix(0.98, 0, 0, 0.98, 0, 0)");
  await page.mouse.up();
  await expect(page.locator("#work-input")).toBeChecked();
  expect(await computed(page, "#work", "outline-style")).toBe("none");
  await expect.poll(() => computed(page, "#work", "background-color")).toBe(await token(page, "color.background.accent-hover"));
  await page.locator("#add").click();
  expect(await page.evaluate(() => window.clicks)).toBe(1);
  await page.locator("#tag").hover();
  await page.waitForTimeout(300);
  expect(await computed(page, "#tag", "background-color")).toBe(await token(page, "color.background.muted"));
});

test("disabled takes no press and no hover tint, and dims", async ({ page }) => {
  await behaviour(page);
  await page.locator("#off").click({ force: true });
  await expect(page.locator("#off-input")).not.toBeChecked();
  await page.locator("#dim").click({ force: true });
  expect(await page.evaluate(() => window.clicks)).toBe(0);
  await page.locator("#off").hover({ force: true });
  await page.waitForTimeout(300);
  for (const id of ["#off", "#dim"]) {
    expect(await computed(page, id, "background-color")).toBe(await token(page, "color.background.muted"));
    expect(await computed(page, id, "opacity")).toBe("0.4");
  }
});

test("the closest data-category fills a lit chip, an unknown one is the accent; an unlit chip stays muted", async ({ page }) => {
  await mount(
    page,
    `<main data-category="violet">
       <label id="violet" class="westron-chip" data-variant="chip"><input type="checkbox" class="westron-chip__input" checked>${slots()}<span class="westron-chip__label">Violet</span></label>
       <label id="unlit" class="westron-chip" data-variant="chip"><input type="checkbox" class="westron-chip__input">${slots()}<span class="westron-chip__label">Unlit</span></label>
       <label id="unknown" class="westron-chip" data-variant="chip" data-category="mauve"><input type="checkbox" class="westron-chip__input" checked><span class="westron-chip__label">Mauve</span></label>
     </main>`,
  );
  expect(await computed(page, "#violet", "background-color")).toBe(await token(page, "color.category.violet.fill"));
  expect(await computed(page, "#violet", "color")).toBe(await token(page, "color.category.violet.on-fill", "color"));
  expect(await computed(page, "#violet .westron-chip__icon", "background-color", "::after")).toBe(
    await token(page, "color.category.violet.on-fill"),
  );
  expect(await computed(page, "#unlit", "background-color")).toBe(await token(page, "color.background.muted"));
  expect(await computed(page, "#unknown", "background-color")).toBe(await token(page, "color.background.accent"));
  expect(await computed(page, "#unknown", "content", "::before")).toBe('""');
});

/** Runs in the page: the motions running now, each its element's id, its pseudo-element and what it moves. */
const running = (page) =>
  page.evaluate(() =>
    document
      .getAnimations()
      .map((animation) => {
        const target = animation.effect.target;
        const name = target.id || `${target.closest("[id]").id} ${target.className}`;
        return `${name}${animation.effect.pseudoElement ?? ""} ${animation.transitionProperty ?? animation.animationName}`;
      })
      .filter((motion) => !/ (background-color|color|transform)$/.test(motion))
      .sort(),
  );

const settle = (page) => page.evaluate(() => document.getAnimations().forEach((animation) => animation.finish()));

test("a chip drawn lit, or put into the page again, runs no motion; its check fades in and out, its room at once", async ({ page }) => {
  await mount(
    page,
    `<main style="display: flex; gap: 8px; padding: 20px">
       <label id="work" class="westron-chip" data-variant="chip"><input id="work-input" type="checkbox" class="westron-chip__input" checked>${slots()}<span class="westron-chip__label">Work</span></label>
       <label id="home" class="westron-chip" data-variant="chip"><input id="home-input" type="checkbox" class="westron-chip__input" checked><span class="westron-chip__label">Home</span></label>
     </main>`,
  );
  const all = () => page.evaluate(() => document.getAnimations().length);
  expect(await all()).toBe(0);
  await page.evaluate(() => {
    const main = document.querySelector("main");
    main.remove();
    document.body.append(main);
  });
  expect(await all()).toBe(0);
  const width = (id) => page.locator(`#${id}`).evaluate((element) => element.getBoundingClientRect().width);
  const lit = await width("home");

  // An icon's chip: the icon and the check cross-fade, in and out; its width does not change.
  await page.locator("#work-input").uncheck();
  expect(await running(page)).toEqual(["work westron-chip__icon::after opacity", "work westron-icon opacity"]);
  await settle(page);
  await page.locator("#work-input").check();
  expect(await running(page)).toEqual(["work westron-chip__icon::after opacity", "work westron-icon opacity"]);
  await settle(page);

  // Text alone: unchecking takes the check and its room away at once, as Apple does under Reduce Motion; checking
  // gives the room at once and fades the check in.
  await page.locator("#home-input").uncheck();
  expect(await running(page)).toEqual([]);
  const unlit = await width("home");
  expect(unlit).toBeLessThan(lit - 4);
  expect(await computed(page, "#home", "opacity", "::before")).toBe("0");
  await page.locator("#home-input").check();
  expect(await running(page)).toEqual(["home::before opacity"]);
  expect(await width("home")).toBeCloseTo(lit, 1);
});

test("reduced motion drops the press scale", async ({ page }) => {
  await page.emulateMedia({ reducedMotion: "reduce" });
  await behaviour(page);
  await page.locator("#add").hover();
  await page.mouse.down();
  await page.waitForTimeout(200);
  expect(await computed(page, "#add", "transform")).toBe("none");
  await page.mouse.up();
});

test("the check prints", async ({ page }) => {
  await mount(
    page,
    `<label id="lit" class="westron-chip" data-variant="chip"><input type="checkbox" class="westron-chip__input" checked>${slots()}<span class="westron-chip__label">Work</span></label>`,
  );
  await page.emulateMedia({ media: "print" });
  expect(await computed(page, "#lit .westron-chip__icon", "print-color-adjust", "::after")).toBe("exact");
});

test("forced colors keep the capsule's edge in the same box, the check in the chip's text color, the ring visible", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  await mount(
    page,
    `<label id="lit" class="westron-chip" data-variant="chip"><input type="checkbox" class="westron-chip__input" checked>${slots()}<span class="westron-chip__label">Work</span></label>
     <label id="off" class="westron-chip" data-variant="chip"><input type="checkbox" class="westron-chip__input" checked disabled><span class="westron-chip__label">Off</span></label>
     <button id="focus" type="button" class="westron-chip" data-variant="chip" data-westron-state="focus"><span class="westron-chip__label">Add</span></button>
     <span id="system" style="forced-color-adjust: none"></span>`,
  );
  const before = await page.locator("#lit").boundingBox();
  await page.emulateMedia({ forcedColors: "active" });
  const system = (color) =>
    page.evaluate((color) => {
      const probe = document.getElementById("system");
      probe.style.color = color;
      return getComputedStyle(probe).color;
    }, color);
  // The check's color fades into the system's as any change of its color does.
  await settle(page);
  const after = await page.locator("#lit").boundingBox();
  expect(after.width).toBeCloseTo(before.width, 1);
  expect(after.height).toBeCloseTo(before.height, 1);
  expect(await computed(page, "#lit", "border-top-style")).toBe("solid");
  expect(await computed(page, "#lit .westron-chip__icon", "background-color", "::after")).toBe(await system("CanvasText"));
  expect(await computed(page, "#off", "background-color", "::before")).toBe(await system("GrayText"));
  expect(await computed(page, "#focus", "outline-style")).toBe("solid");
});

test("a chip with no data-variant draws only westron.base", async ({ page }) => {
  await mount(page, `<button id="plain" type="button" class="westron-chip"><span class="westron-chip__label">Plain</span></button>`);
  expect(await computed(page, "#plain", "border-top-left-radius")).toBe("0px");
  expect(await computed(page, "#plain", "background-color")).toBe("rgba(0, 0, 0, 0)");
});

test.describe("under a finger", () => {
  test.use({ hasTouch: true, isMobile: true });
  test("a tap above the capsule, inside the hit area, toggles it; hover draws no tint", async ({ page, browserName }) => {
    test.skip(browserName !== "chromium", "Playwright emulates a mobile pointer in Chromium only");
    await mount(
      page,
      `<div style="display: flex; flex-wrap: wrap; gap: 4px; padding: 20px">
         <label id="work" class="westron-chip" data-variant="chip"><input id="work-input" type="checkbox" class="westron-chip__input"><span class="westron-chip__label">Work</span></label>
         <button id="add" type="button" class="westron-chip" data-variant="chip"><span class="westron-chip__label">Add</span></button>
       </div>`,
    );
    await page.evaluate(() => {
      window.clicks = 0;
      document.getElementById("add").addEventListener("click", () => window.clicks++);
    });
    const work = await page.locator("#work").boundingBox();
    const reach = parseFloat(await computed(page, "#work", "margin-top"));
    expect(work.height + 2 * reach).toBeGreaterThanOrEqual(parseFloat(await token(page, "size.target.minimum", "inline-size")) - 0.05);
    expect(reach).toBeGreaterThan(2);
    await page.touchscreen.tap(work.x + work.width / 2, work.y - reach + 1);
    await expect(page.locator("#work-input")).toBeChecked();
    const add = await page.locator("#add").boundingBox();
    await page.touchscreen.tap(add.x + add.width / 2, add.y + add.height + reach - 1);
    expect(await page.evaluate(() => window.clicks)).toBe(1);
    expect(await computed(page, "#add", "background-color")).toBe(await token(page, "color.background.muted"));
  });
});
