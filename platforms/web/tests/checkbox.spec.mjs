// Checkbox on the web: every check of every catalog page held to its bindings in the four themes, its circle 1.2 line
// heights of its text and its mark 0.55 of the circle, its hit area a square of the target and the control's height;
// the list's control color from data-category; the keyboard, the pointer, the label and disabled; printed, and drawn
// in the system's colors under forced colors (spec/components/checkbox/checkbox.spec.yaml, platforms.web).
import { test, expect } from "@playwright/test";
import { pages, themedSections } from "./support.mjs";

const checkboxPages = pages.filter((page) => page.component === "checkbox");
const categories = ["blue", "sky", "teal", "emerald", "green", "olive", "amber", "orange", "red", "pink", "violet", "indigo"];

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

/**
 * Runs in the page: each drawn cell's checks in each section, held to the bindings (`cell.tokens`) or, with a list's
 * color around them, to its control and on-control, and to what the description says the bindings cannot: the
 * circle's and the mark's size, the hit area, the high-contrast ring and the label beside the circle. Returns the
 * differences, one line each.
 */
function measureChecks({ cells, sections, supplement, categories }) {
  const problems = [];
  const known = new Set([
    "ring.color", "ring.width", "disc.background", "mark.color", "mark.checkMotion", "disc.uncheckMotion",
    "container.pressMotion", "container.opacity",
  ]);
  for (const name of new Set(cells.flatMap((cell) => Object.keys(cell.tokens)))) {
    if (!known.has(name)) problems.push(`the binding ${name} is not held by measureChecks`);
  }
  const v = (path, part) => `var(--westron-${path.replaceAll(".", "-")}${part ? `-${part}` : ""})`;
  const near = (a, b, tolerance = 0.05) => Math.abs(a - b) <= tolerance;
  // A check drawn already checked runs no motion: its motions are transitions, which only a change of state starts.
  for (const animation of document.getAnimations()) {
    problems.push(`a motion runs at load: ${animation.effect.pseudoElement ?? ""} ${animation.transitionProperty ?? animation.animationName}`);
  }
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
    const highContrast = theme.endsWith("-hc");
    for (const cell of cells) {
      if (cell.excluded !== null) continue;
      const where = `${theme} ${cell.column}/${cell.row}`;
      const td = section.querySelector(`td[data-column="${cell.column}"][data-row="${cell.row}"]`);
      const inputs = [...td.querySelectorAll('input[type="checkbox"]')];
      const count = { "list-colors": 12, "text-roles": 2 }[supplement] ?? 1;
      if (inputs.length !== count) problems.push(`${where}: ${inputs.length} checks, expected ${count}`);
      inputs.forEach((input, index) => {
        const at = `${where} #${index}`;
        const check = (what, actual, expected) => {
          if (actual !== expected) problems.push(`${at}: ${what} is ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)}`);
        };
        const tokens = cell.tokens;
        const component = input.closest(".westron-checkbox");
        const circle = getComputedStyle(input, "::before");
        const mark = getComputedStyle(input, "::after");
        const category = input.closest("[data-category]")?.dataset.category;
        if (supplement === "list-colors") check("the list's color", category, categories[index]);
        const known = categories.includes(category);
        check("checked", input.checked, cell.state === "checked");
        check("disabled", input.disabled, cell.state === "disabled");

        // The circle and the hit area, in the text the check stands in.
        const line = parseFloat(getComputedStyle(input).lineHeight);
        const diameter = 1.2 * line;
        const side = Math.max(px(v("size.target.minimum")), px(v("size.control.m")), diameter);
        const box = input.getBoundingClientRect();
        const scale = cell.state === "pressed" ? 0.98 : 1;
        if (!near(box.width / scale, side) || !near(box.height / scale, side)) problems.push(`${at}: the hit area is ${box.width} × ${box.height}, expected ${side}`);
        if (!near(parseFloat(circle.width), diameter)) problems.push(`${at}: the circle is ${circle.width}, expected ${diameter}px`);
        if (!near(parseFloat(mark.width), diameter * 0.55)) problems.push(`${at}: the mark is ${mark.width}, expected ${diameter * 0.55}px`);
        check("the circle's shape", circle.borderTopLeftRadius, "50%");

        // ring, disc and mark.
        const shadows = circle.boxShadow.split(/,(?![^()]*\))/).map((layer) => layer.trim());
        if (tokens["ring.color"] === null) {
          check("the ring", circle.boxShadow, "none");
        } else {
          const ring = probe({ "box-shadow": `inset 0 0 0 ${v(tokens["ring.width"])} ${v(tokens["ring.color"])}` }, "box-shadow");
          check("ring.color and ring.width", shadows.at(-1), ring);
          const strong = probe(
            { "box-shadow": `inset 0 0 0 ${highContrast ? v("stroke.regular") : "0px"} ${v("color.border.strong")}` },
            "box-shadow",
          );
          check("the high-contrast ring", shadows[0], strong);
        }
        const disc = tokens["disc.background"];
        const discColor = disc === null ? "rgba(0, 0, 0, 0)" : probe({ "background-color": v(known ? `color.category.${category}.control` : disc) }, "background-color");
        check("disc.background", circle.backgroundColor, discColor);
        const markColor = tokens["mark.color"];
        check("the mark's opacity", mark.opacity, markColor === null ? "0" : "1");
        if (markColor !== null) {
          check(
            "mark.color",
            mark.backgroundColor,
            probe({ "background-color": v(known ? `color.category.${category}.on-control` : markColor) }, "background-color"),
          );
          check("the mark's glyph", mark.maskImage, probe({ "mask-image": v("glyph.check") }, "mask-image"));
        }

        // Motion: the pop in with motion.check, the fade out with motion.fade, the press with motion.press, each the
        // transition into the state the cell draws.
        const duration = (path) => probe({ "transition-duration": v(path, "duration") }, "transition-duration");
        const curve = (path) => probe({ "transition-timing-function": v(path, "timing-function") }, "transition-timing-function");
        if (cell.state === "checked") {
          check("mark.checkMotion on the disc", circle.transitionDuration, duration(tokens["mark.checkMotion"]));
          check("mark.checkMotion's curve on the disc", circle.transitionTimingFunction, curve(tokens["mark.checkMotion"]));
          check("mark.checkMotion on the mark", mark.transitionDuration, duration(tokens["mark.checkMotion"]));
          check("mark.checkMotion's curve on the mark", mark.transitionTimingFunction, curve(tokens["mark.checkMotion"]));
          check("the disc's pop", circle.transitionProperty, "background-color, --_checkbox-pop");
        } else {
          check("disc.uncheckMotion", circle.transitionDuration, duration(tokens["disc.uncheckMotion"]));
          check("disc.uncheckMotion's curve", circle.transitionTimingFunction, curve(tokens["disc.uncheckMotion"]));
          check("disc.uncheckMotion on the mark", mark.transitionDuration.split(", ")[0], duration(tokens["disc.uncheckMotion"]));
        }
        check("container.pressMotion", getComputedStyle(component).transitionDuration, duration(tokens["container.pressMotion"]));

        // container.opacity and the press scale, on the element that carries the class, its label included.
        const opacity = tokens["container.opacity"];
        check("container.opacity", getComputedStyle(component).opacity, opacity === null ? "1" : probe({ opacity: v(opacity) }, "opacity"));
        check("the press scale", getComputedStyle(component).transform, cell.state === "pressed" ? "matrix(0.98, 0, 0, 0.98, 0, 0)" : "none");

        // The shared ring's tokens, an outline around the circle, space.focus-offset off it.
        if (cell.state === "focus") {
          check("the ring's color", circle.outlineColor, probe({ color: v("color.border.focus") }, "color"));
          check("the ring's width", circle.outlineWidth, probe({ "border-top-width": v("stroke.focus"), "border-top-style": "solid" }, "border-top-width"));
          check("the ring's style", circle.outlineStyle, "solid");
          check("the ring's offset", circle.outlineOffset, probe({ "outline-offset": v("space.focus-offset") }, "outline-offset"));
        } else {
          check("the ring's style", circle.outlineStyle, "none");
        }

        // A label beside the circle: its first line centred on the circle, space.50 after the hit area.
        const label = component.querySelector(":scope > .westron-checkbox__label");
        if (label) {
          const words = label.getBoundingClientRect();
          const middle = words.top + parseFloat(getComputedStyle(label).lineHeight) / 2;
          if (!near(middle, box.top + box.height / 2, 0.75)) problems.push(`${at}: the label's first line is centred at ${middle}, the circle at ${box.top + box.height / 2}`);
          const gap = (words.left - box.right) / (cell.state === "pressed" ? 0.98 : 1);
          if (!near(gap, px(v("space.50")), 0.5)) problems.push(`${at}: the label is ${gap}px from the hit area`);
        }
      });
    }
  }
  return problems;
}

test("the catalog draws the check in every state, the list colors and two text roles", () => {
  expect(checkboxPages.map((page) => page.sheet).sort()).toEqual(["all", "list-colors_all", "text-roles_all"]);
  const states = checkboxPages[0].cells.map((cell) => cell.state);
  expect(states).toEqual([null, "checked", "pressed", "focus", "disabled"]);
});

test.describe("computed styles by data-theme", () => {
  for (const sheet of checkboxPages) {
    test(sheet.sheet, async ({ page }) => {
      await open(page, sheet.path);
      const problems = await page.evaluate(measureChecks, {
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

const behaviour = (page) =>
  mount(
    page,
    `<main class="westron-text" data-role="body.regular">
       <input id="field" aria-label="Before">
       <label id="milk" class="westron-checkbox" data-variant="check"><input id="milk-input" type="checkbox" class="westron-checkbox__input"><span class="westron-checkbox__label">Buy milk</span></label>
       <input id="bare" type="checkbox" class="westron-checkbox" data-variant="check" aria-label="Call the plumber">
       <label id="off" class="westron-checkbox" data-variant="check"><input id="off-input" type="checkbox" class="westron-checkbox__input" disabled><span class="westron-checkbox__label">Pay the rent</span></label>
       <input id="last" aria-label="After">
     </main>`,
  );

test("the keyboard reaches each check, Space toggles it, with the focus ring around the circle; disabled is skipped", async ({ page, browserName }) => {
  await behaviour(page);
  await page.locator("#field").focus();
  const tab = browserName === "webkit" ? "Alt+Tab" : "Tab";
  await page.keyboard.press(tab);
  await expect(page.locator("#milk-input")).toBeFocused();
  expect(await computed(page, "#milk-input", "outline-style", "::before")).toBe("solid");
  expect(await computed(page, "#milk-input", "outline-width", "::before")).toBe("2px");
  await page.keyboard.press("Space");
  await expect(page.locator("#milk-input")).toBeChecked();
  await page.keyboard.press(tab);
  await expect(page.locator("#bare")).toBeFocused();
  expect(await computed(page, "#bare", "outline-style", "::before")).toBe("solid");
  await page.keyboard.press("Space");
  await expect(page.locator("#bare")).toBeChecked();
  await page.keyboard.press(tab);
  await expect(page.locator("#last")).toBeFocused();
  await expect(page.locator("main")).toMatchAriaSnapshot(`
    - checkbox "Buy milk" [checked]
    - checkbox "Call the plumber" [checked]
    - checkbox "Pay the rent" [disabled]`);
});

test("a press on the label toggles, draws no focus ring, and scales the whole check while held", async ({ page }) => {
  await behaviour(page);
  const words = await page.locator("#milk .westron-checkbox__label").boundingBox();
  await page.mouse.move(words.x + words.width / 2, words.y + words.height / 2);
  await page.mouse.down();
  await expect.poll(() => computed(page, "#milk", "transform")).toBe("matrix(0.98, 0, 0, 0.98, 0, 0)");
  await page.mouse.up();
  await expect(page.locator("#milk-input")).toBeChecked();
  expect(await computed(page, "#milk-input", "outline-style", "::before")).toBe("none");
  await page.locator("#milk-input").click();
  await expect(page.locator("#milk-input")).not.toBeChecked();
});

test("disabled takes no press and dims the whole check, its label included", async ({ page }) => {
  await behaviour(page);
  await page.locator("#off .westron-checkbox__label").click({ force: true });
  await expect(page.locator("#off-input")).not.toBeChecked();
  expect(await computed(page, "#off", "opacity")).toBe("0.4");
});

test("the closest data-category colors the disc, an unknown one is the accent", async ({ page }) => {
  await mount(
    page,
    `<main data-category="teal">
       <input id="teal" type="checkbox" class="westron-checkbox" data-variant="check" aria-label="Teal" checked>
       <div data-category="mauve"><input id="unknown" type="checkbox" class="westron-checkbox" data-variant="check" aria-label="Unknown" checked></div>
       <span id="probe"></span>
     </main>`,
  );
  const seen = await page.evaluate(() => {
    const probe = document.getElementById("probe");
    const read = (value) => {
      probe.style.backgroundColor = value;
      return getComputedStyle(probe).backgroundColor;
    };
    const disc = (id) => getComputedStyle(document.getElementById(id), "::before").backgroundColor;
    const mark = (id) => getComputedStyle(document.getElementById(id), "::after").backgroundColor;
    return {
      teal: [disc("teal"), read("var(--westron-color-category-teal-control)")],
      tealMark: [mark("teal"), read("var(--westron-color-category-teal-on-control)")],
      unknown: [disc("unknown"), read("var(--westron-color-background-accent)")],
    };
  });
  for (const [name, [actual, expected]] of Object.entries(seen)) expect(actual, name).toBe(expected);
});

test("the circle follows its text and the root font size, the hit area never under the target", async ({ page }) => {
  await mount(
    page,
    `<p class="westron-text" data-role="subheadline.regular"><input id="small" type="checkbox" class="westron-checkbox" data-variant="check" aria-label="Small"></p>
     <p class="westron-text" data-role="heading.large"><input id="large" type="checkbox" class="westron-checkbox" data-variant="check" aria-label="Large"></p>`,
  );
  const sizes = () =>
    page.evaluate(() =>
      ["small", "large"].map((id) => {
        const input = document.getElementById(id);
        return {
          circle: parseFloat(getComputedStyle(input, "::before").width),
          expected: 1.2 * parseFloat(getComputedStyle(input).lineHeight),
          side: input.getBoundingClientRect().width,
        };
      }),
    );
  const before = await sizes();
  for (const { circle, expected, side } of before) {
    expect(circle).toBeCloseTo(expected, 1);
    expect(side).toBeGreaterThanOrEqual(32);
    expect(side).toBeGreaterThanOrEqual(circle - 0.01);
  }
  await page.evaluate(() => (document.documentElement.style.fontSize = "32px"));
  const after = await sizes();
  expect(after[0].circle).toBeGreaterThan(before[0].circle * 1.5);
  for (const { circle, expected } of after) expect(circle).toBeCloseTo(expected, 1);
});

/** Runs in the page: the motions running now, each its element's id, its pseudo-element and what it moves. */
const running = (page) =>
  page.evaluate(() =>
    document
      .getAnimations()
      .map((animation) => `${animation.effect.target.id}${animation.effect.pseudoElement ?? ""} ${animation.transitionProperty ?? animation.animationName}`)
      .sort(),
  );

const settle = (page) => page.evaluate(() => document.getAnimations().forEach((animation) => animation.finish()));

test("a check drawn checked, or put into the page again, runs no motion; checking and unchecking do", async ({ page }) => {
  await mount(
    page,
    `<main class="westron-text" data-role="body.regular">
       <label id="milk" class="westron-checkbox" data-variant="check"><input id="milk-input" type="checkbox" class="westron-checkbox__input" checked><span class="westron-checkbox__label">Buy milk</span></label>
       <input id="bare" type="checkbox" class="westron-checkbox" data-variant="check" aria-label="Call the plumber" checked>
     </main>`,
  );
  expect(await running(page)).toEqual([]);
  await page.evaluate(() => {
    const main = document.querySelector("main");
    main.remove();
    document.body.append(main);
  });
  expect(await running(page)).toEqual([]);
  await page.evaluate(() => {
    const main = document.querySelector("main");
    main.style.display = "none";
    main.getBoundingClientRect();
    main.style.display = "";
  });
  expect(await running(page)).toEqual([]);
  // Toggled with no press: a pointer's toggle starts the press motion's transform too whenever a frame falls between
  // the button's down and up and sees the check :active, which this test does not hold (a loaded machine lists it).
  const toggle = () => page.locator("#bare").evaluate((input) => input.click());
  await toggle();
  expect(await page.locator("#bare").isChecked()).toBe(false);
  expect(await running(page)).toEqual(["bare::after opacity", "bare::after scale", "bare::before background-color", "bare::before box-shadow"]);
  // The mark's scale goes back to the pop's start at once, but only once the fade has taken it out of sight.
  expect(await page.evaluate(() => document.getAnimations().find((animation) => animation.transitionProperty === "scale").effect.getTiming().duration)).toBe(0);
  await settle(page);
  await toggle();
  expect(await page.locator("#bare").isChecked()).toBe(true);
  expect(await running(page)).toEqual(["bare::after opacity", "bare::after scale", "bare::before --_checkbox-pop", "bare::before background-color"]);
});

test("reduced motion keeps the disc's and the mark's fade, with no pop and no press scale", async ({ page }) => {
  await page.emulateMedia({ reducedMotion: "reduce" });
  await behaviour(page);
  await page.locator("#bare").check();
  expect(await running(page)).toEqual(["bare::after opacity", "bare::before background-color"]);
  await settle(page);
  await page.locator("#milk .westron-checkbox__label").hover();
  await page.mouse.down();
  await page.waitForTimeout(200);
  expect(await computed(page, "#milk", "transform")).toBe("none");
  await page.mouse.up();
  await settle(page);
  await page.emulateMedia({ reducedMotion: "no-preference" });
  await page.locator("#bare").uncheck();
  await settle(page);
  expect(await computed(page, "#bare", "scale", "::after")).toBe("0.8");
  expect(await computed(page, "#bare", "--_checkbox-pop", "::before")).toBe("0.8");
});

test("the circle and its mark print", async ({ page }) => {
  await mount(page, `<input id="check" type="checkbox" class="westron-checkbox" data-variant="check" aria-label="Milk" checked>`);
  await page.emulateMedia({ media: "print" });
  expect(await computed(page, "#check", "print-color-adjust", "::before")).toBe("exact");
  expect(await computed(page, "#check", "print-color-adjust", "::after")).toBe("exact");
});

test("forced colors draw the ring in CanvasText and a checked circle in Highlight, its mark in HighlightText", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  await mount(
    page,
    `<input id="off" type="checkbox" class="westron-checkbox" data-variant="check" aria-label="Off">
     <input id="on" type="checkbox" class="westron-checkbox" data-variant="check" aria-label="On" checked>
     <input id="focus" type="checkbox" class="westron-checkbox" data-variant="check" data-westron-state="focus" aria-label="Focus">
     <span id="system" style="forced-color-adjust: none"></span>`,
  );
  await page.emulateMedia({ forcedColors: "active" });
  // Switched on under checks already drawn, forced colors start their transitions, as any change of the ring's or the
  // disc's colors does: the ring's shadow fades out and the disc's fill into Highlight. Whether a frame drew the checks
  // before the switch decides whether they run, so they are finished first, and the reads below see their ends.
  await settle(page);
  const system = (color) =>
    page.evaluate((color) => {
      const probe = document.getElementById("system");
      probe.style.color = color;
      return getComputedStyle(probe).color;
    }, color);
  expect(await computed(page, "#off", "border-top-color", "::before")).toBe(await system("CanvasText"));
  // The ring is the border alone: the shadows that draw it otherwise are gone, or it would be drawn twice.
  expect(await computed(page, "#off", "box-shadow", "::before")).toBe("none");
  expect(await computed(page, "#on", "background-color", "::before")).toBe(await system("Highlight"));
  expect(await computed(page, "#on", "background-color", "::after")).toBe(await system("HighlightText"));
  expect(await computed(page, "#focus", "outline-style", "::before")).toBe("solid");
  expect(await computed(page, "#focus", "outline-color", "::before")).toBe(await system("Highlight"));
});

test("a check with no data-variant draws only westron.base: no circle", async ({ page }) => {
  await mount(page, `<input id="plain" type="checkbox" class="westron-checkbox" aria-label="Plain">`);
  expect(await computed(page, "#plain", "appearance")).toBe("none");
  expect(await computed(page, "#plain", "content", "::before")).toBe("none");
});
