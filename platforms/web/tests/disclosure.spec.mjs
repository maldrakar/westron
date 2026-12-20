// Disclosure on the web: every chevron of every catalog page held to its bindings in the four themes, its cell and
// circle, its glyph and the way it points, centred on its header's first line, its content shown exactly while
// expanded; the keyboard, the pointer, a product's own state, disabled, the turn and the reveal and reduced motion,
// right to left, a larger root font and a finger; printed, and drawn in the system's colors under forced colors
// (spec/components/disclosure/disclosure.spec.yaml, platforms.web).
import { test, expect } from "@playwright/test";
import { pages, themedSections } from "./support.mjs";

const disclosurePages = pages.filter((page) => page.component === "disclosure");

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

/**
 * Runs in the page: each drawn cell's chevrons in each section, every one in the cell's state, held to the bindings
 * (`cell.tokens`) and to what the description says they cannot: a line of the text where that is more than the cell
 * and the circle, the glyph at 0.8 of the text, the way it points, its place on the header's first line and the
 * content it controls. Returns the differences.
 */
function measureChevrons({ cells, sections }) {
  const problems = [];
  const known = new Set([
    "chevron.color", "chevron.turnMotion", "indicator.shape", "indicator.size", "indicator.background",
    "indicator.opacity", "indicator.pressMotion", "indicator.hoverMotion", "hitArea.size", "content.revealMotion",
  ]);
  for (const name of new Set(cells.flatMap((cell) => Object.keys(cell.tokens)))) {
    if (!known.has(name)) problems.push(`the binding ${name} is not held by measureChevrons`);
  }
  const v = (path, part) => `var(--westron-${path.replaceAll(".", "-")}${part ? `-${part}` : ""})`;
  const near = (a, b, tolerance = 0.05) => Math.abs(a - b) <= tolerance;
  const firstTransitionItem = (value) => {
    let depth = 0;
    for (let i = 0; i < value.length; i += 1) {
      if (value[i] === "(") depth += 1;
      else if (value[i] === ")") depth -= 1;
      else if (value[i] === "," && depth === 0) return value.slice(0, i).trim();
    }
    return value.trim();
  };
  const expandedTokens = cells.find((cell) => cell.state === "expanded")?.tokens;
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
    const color = (path) => (path === null ? "rgba(0, 0, 0, 0)" : probe({ color: v(path) }, "color"));
    const duration = (path) => probe({ "transition-duration": v(path, "duration") }, "transition-duration");
    const curve = (path) => probe({ "transition-timing-function": v(path, "timing-function") }, "transition-timing-function");
    const glyph = probe({ "mask-image": "var(--westron-glyph-chevron)" }, "mask-image");
    for (const cell of cells) {
      if (cell.excluded !== null) continue;
      const where = `${theme} ${cell.row}`;
      const td = section.querySelector(`td[data-column="${cell.column}"][data-row="${cell.row}"]`);
      const chevrons = [...td.querySelectorAll(".westron-disclosure__chevron")];
      if (chevrons.length === 0) problems.push(`${where}: no chevron`);
      const tokens = cell.tokens;
      chevrons.forEach((chevron, index) => {
        const at = `${where} #${index}`;
        const check = (what, actual, expected) => {
          if (actual !== expected) problems.push(`${at}: ${what} is ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)}`);
        };
        const style = getComputedStyle(chevron);
        const circle = getComputedStyle(chevron, "::before");
        const mark = getComputedStyle(chevron, "::after");
        const line = parseFloat(style.lineHeight);
        const expanded = chevron.getAttribute("aria-expanded") === "true";
        const rtl = style.direction === "rtl";

        // The state the cell names, on every chevron of it.
        check("disabled", chevron.disabled, cell.state === "disabled");
        if (cell.state === "expanded") check("expanded", expanded, true);

        // hitArea.size, or a line; indicator.size, or a line; both round.
        const box = chevron.getBoundingClientRect();
        const hit = Math.max(px(v(tokens["hitArea.size"])), line);
        if (!near(box.width, hit) || !near(box.height, hit)) problems.push(`${at}: the cell is ${box.width} by ${box.height}, expected ${hit}`);
        const size = Math.max(px(v(tokens["indicator.size"])), line);
        check("indicator.size", [circle.width, circle.height].join(" "), `${size}px ${size}px`);
        check("indicator.shape", parseFloat(circle.borderTopLeftRadius) >= size / 2, true);
        check("the cell's shape", parseFloat(style.borderTopLeftRadius) >= hit / 2, true);
        check("indicator.background", circle.backgroundColor, color(tokens["indicator.background"]));
        const motion = cell.state === "pressed" ? tokens["indicator.pressMotion"] : tokens["indicator.hoverMotion"];
        check("the indicator's motion", circle.transitionDuration, duration(motion));
        check("the indicator's curve", circle.transitionTimingFunction, curve(motion));
        check("indicator.opacity", style.opacity, tokens["indicator.opacity"] === null ? "1" : probe({ opacity: v(tokens["indicator.opacity"]) }, "opacity"));

        // The glyph: the registry's chevron, 0.8 of the text, in chevron.color, to the trailing side or down.
        const glyphSize = 0.8 * parseFloat(style.fontSize);
        if (!near(parseFloat(mark.width), glyphSize) || !near(parseFloat(mark.height), glyphSize)) problems.push(`${at}: the glyph is ${mark.width} by ${mark.height}, expected ${glyphSize}`);
        check("the glyph", mark.maskImage, glyph);
        check("chevron.color", mark.backgroundColor, color(tokens["chevron.color"]));
        const motionTokens = expanded && cell.state !== "expanded" ? expandedTokens : tokens;
        check("the way it points", mark.rotate, expanded ? "0deg" : rtl ? "90deg" : "-90deg");
        check("the press", mark.scale, cell.state === "pressed" ? "0.98" : "none");
        check("chevron.turnMotion", mark.transitionDuration.split(", ")[0], duration(motionTokens["chevron.turnMotion"]));
        check("chevron.turnMotion's curve", firstTransitionItem(mark.transitionTimingFunction), curve(motionTokens["chevron.turnMotion"]));
        check("indicator.pressMotion on the glyph", mark.transitionDuration.split(", ")[1], duration(tokens["indicator.pressMotion"]));

        // The shared ring.
        if (cell.state === "focus") {
          check("the focus ring", [style.outlineStyle, style.outlineWidth, style.outlineColor, style.outlineOffset].join(" "), [
            "solid",
            `${px(v("stroke.focus"))}px`,
            color("color.border.focus"),
            `${px(v("space.focus-offset"))}px`,
          ].join(" "));
        } else {
          check("no focus ring", style.outlineStyle, "none");
        }

        // Centred on the header's first line: the row's title, or the element that names it.
        const named = chevron.getRootNode().getElementById(chevron.getAttribute("aria-labelledby"));
        const first = getComputedStyle(named).display === "inline" ? named.parentElement : named;
        const top = first.getBoundingClientRect().top + parseFloat(getComputedStyle(first).paddingTop);
        const middle = top + parseFloat(getComputedStyle(first).lineHeight) / 2;
        if (!near(box.top + box.height / 2, middle, 0.75)) problems.push(`${at}: the chevron is centred at ${box.top + box.height / 2}, the header's first line at ${middle}`);

        // The content it controls: shown exactly while expanded, its reveal in content.revealMotion.
        const content = chevron.getRootNode().getElementById(chevron.getAttribute("aria-controls"));
        check("the content's hidden", content.hidden, !expanded);
        check("the content shown", content.getClientRects().length > 0, expanded);
        const contentStyle = getComputedStyle(content);
        check("content.revealMotion", contentStyle.transitionDuration.split(", ")[0], duration(motionTokens["content.revealMotion"]));
        check("content.revealMotion's curve", firstTransitionItem(contentStyle.transitionTimingFunction), curve(motionTokens["content.revealMotion"]));

        // The cell inside its header, a ListRow or the group's first row, and above the content: it never takes a
        // press meant for what is beside or under it. The content directly under the header, across the group.
        const group = chevron.closest(".westron-disclosure");
        const row = chevron.closest(".westron-list-row");
        const header = (row ?? group).getBoundingClientRect();
        if (box.top < header.top - 0.05) problems.push(`${at}: the cell reaches ${header.top - box.top}px above its header`);
        if (row && box.bottom > header.bottom + 0.05) problems.push(`${at}: the cell reaches ${box.bottom - header.bottom}px below its row`);
        if (expanded) {
          const shown = content.getBoundingClientRect();
          const label = group.querySelector(":scope > .westron-disclosure__label");
          const headerBottom = row ? header.bottom : Math.max(box.bottom, label.getBoundingClientRect().bottom);
          if (box.bottom > shown.top + 0.05) problems.push(`${at}: the cell reaches ${box.bottom - shown.top}px into the content`);
          if (!near(shown.top, headerBottom)) problems.push(`${at}: the content starts at ${shown.top}, the header ends at ${headerBottom}`);
          const across = group.getBoundingClientRect();
          if (!near(shown.left, across.left) || !near(shown.right, across.right)) problems.push(`${at}: the content spans ${shown.left} to ${shown.right}, the group ${across.left} to ${across.right}`);
        }
      });
    }
  }
  return problems;
}

test("the catalog draws the chevron in every state, with the supplements", () => {
  expect(disclosurePages.map((page) => page.supplement)).toEqual([null, "expanded", "right-to-left", "tree", "block-header"]);
  for (const page of disclosurePages) {
    expect(page.cells.map((cell) => cell.state)).toEqual([null, "expanded", "hover", "focus", "pressed", "disabled"]);
  }
});

test.describe("computed styles by data-theme", () => {
  for (const sheet of disclosurePages) {
    test(sheet.sheet, async ({ page }) => {
      await open(page, sheet.path);
      expect(await page.evaluate(measureChevrons, { cells: sheet.cells, sections: themedSections })).toEqual([]);
    });
  }
});

async function mount(page, html) {
  await open(page, "catalog/index.html");
  await page.evaluate((html) => (document.body.innerHTML = html), html);
}

const computed = (page, selector, property, pseudo) =>
  page.locator(selector).evaluate((element, [property, pseudo]) => getComputedStyle(element, pseudo).getPropertyValue(property), [property, pseudo ?? null]);

const settle = (page) => page.evaluate(() => document.getAnimations().forEach((animation) => animation.finish()));

const group = (id, { expanded = false, toggle = true, extra = "" } = {}) => `
  <div class="westron-disclosure" data-variant="chevron" style="inline-size: 16em">
    <span id="${id}-label" class="westron-disclosure__label">Groceries</span>
    <button id="${id}" type="button" class="westron-disclosure__chevron" aria-expanded="${expanded}" aria-controls="${id}-items" aria-labelledby="${id}-label"${toggle ? " data-westron-toggle" : ""}${extra}></button>
    <div id="${id}-items" class="westron-disclosure__content"${expanded ? "" : " hidden"}><p>Milk, eggs, bread</p></div>
  </div>`;

const groups = `
  <main class="westron-text" data-role="body.regular">
    <input id="field" aria-label="Before">
    ${group("one")}
    ${group("own", { toggle: false })}
    ${group("off", { extra: " disabled" })}
    ${group("held", { extra: ' aria-disabled="true"' })}
  </main>`;

test("Tab reaches the chevron, Space and Enter fold and unfold it; the label does not; disabled is skipped", async ({ page, browserName }) => {
  await mount(page, groups);
  await page.locator("#field").focus();
  const tab = browserName === "webkit" ? "Alt+Tab" : "Tab";
  await page.keyboard.press(tab);
  await expect(page.locator("#one")).toBeFocused();
  expect(await computed(page, "#one", "outline-style")).toBe("solid");
  await expect(page.locator("#one-items")).toBeHidden();
  await page.keyboard.press("Space");
  await expect(page.locator("#one")).toHaveAttribute("aria-expanded", "true");
  await expect(page.locator("#one-items")).toBeVisible();
  await expect(page.locator("#one").locator("..")).toMatchAriaSnapshot(`
    - text: Groceries
    - button "Groceries" [expanded]
    - paragraph: Milk, eggs, bread`);
  await page.keyboard.press("Enter");
  await expect(page.locator("#one")).toHaveAttribute("aria-expanded", "false");
  await expect(page.locator("#one-items")).toBeHidden();
  await expect(page.locator("#one").locator("..")).toMatchAriaSnapshot(`
    - text: Groceries
    - button "Groceries"`);
  await page.locator("#one-label").click();
  await expect(page.locator("#one")).toHaveAttribute("aria-expanded", "false");
  await page.locator("#one").focus();
  await page.keyboard.press(tab);
  await expect(page.locator("#own")).toBeFocused();
  await page.keyboard.press(tab);
  await expect(page.locator("#held")).toBeFocused();
});

test("a press on the chevron toggles it; a product keeps the state itself without data-westron-toggle or by preventDefault; disabled stays", async ({ page }) => {
  await mount(page, groups);
  await page.locator("#one").click();
  await expect(page.locator("#one")).toHaveAttribute("aria-expanded", "true");
  await expect(page.locator("#one-items")).toBeVisible();
  // A press draws no focus ring.
  expect(await computed(page, "#one", "outline-style")).toBe("none");
  await page.locator("#own").click();
  await expect(page.locator("#own")).toHaveAttribute("aria-expanded", "false");
  await expect(page.locator("#own-items")).toBeHidden();
  await page.evaluate(() => document.getElementById("one").addEventListener("click", (event) => event.preventDefault()));
  await page.locator("#one").click();
  await expect(page.locator("#one")).toHaveAttribute("aria-expanded", "true");
  // Playwright refuses to press either; the page's own press reaches the aria-disabled one, which stays.
  await page.locator("#off").evaluate((element) => element.click());
  await expect(page.locator("#off")).toHaveAttribute("aria-expanded", "false");
  await page.locator("#held").evaluate((element) => element.click());
  await expect(page.locator("#held")).toHaveAttribute("aria-expanded", "false");
  await expect(page.locator("#held-items")).toBeHidden();
});

test("hover and a held press fill the circle; disabled dims the cell and enters neither", async ({ page }) => {
  await mount(page, groups);
  const fill = (id) => computed(page, `#${id}`, "background-color", "::before");
  const token = (path) =>
    page.evaluate((path) => {
      const probe = document.createElement("span");
      probe.style.color = `var(--westron-${path.replaceAll(".", "-")})`;
      document.body.append(probe);
      const value = getComputedStyle(probe).color;
      probe.remove();
      return value;
    }, path);
  await page.locator("#one").hover();
  await settle(page);
  expect(await fill("one")).toBe(await token("color.background.hover"));
  await page.mouse.down();
  await settle(page);
  expect(await fill("one")).toBe(await token("color.background.pressed"));
  expect(await computed(page, "#one", "scale", "::after")).toBe("0.98");
  await page.mouse.up();
  await page.locator("#off").hover({ force: true });
  await settle(page);
  expect(await fill("off")).toBe("rgba(0, 0, 0, 0)");
  expect(await computed(page, "#off", "opacity")).toBe("0.4");
  // aria-disabled="true" is disabled too: dimmed, still, and not toggled by westron.js.
  await page.locator("#held").hover();
  await page.mouse.down();
  await settle(page);
  expect(await fill("held")).toBe("rgba(0, 0, 0, 0)");
  expect(await computed(page, "#held", "scale", "::after")).toBe("none");
  expect(await computed(page, "#held", "opacity")).toBe("0.4");
  await page.mouse.up();
});

test("a product that keeps the state itself fades the reveal of a press too; content unhidden with the chevron neither hovered nor focused, or drawn with the page, appears at once", async ({ page }) => {
  await mount(page, groups);
  await page.evaluate(() =>
    document.getElementById("own").addEventListener("click", (event) => {
      const chevron = event.currentTarget;
      const expanded = chevron.getAttribute("aria-expanded") !== "true";
      chevron.setAttribute("aria-expanded", String(expanded));
      document.getElementById("own-items").hidden = !expanded;
    }),
  );
  // Every motion that runs but the press's feedback, the circle's fill and the glyph's scale: a keyboard's press holds
  // the chevron :active too, and when the list is read its release may still be in motion (WebKit on the CI runner).
  // What this test proves is the reveal, the content's fade and the glyph's turn; any other motion still fails it.
  const feedback = ["::before background-color", "::after scale"];
  const running = () =>
    page.evaluate(
      (feedback) =>
        document
          .getAnimations()
          .map((animation) => `${animation.effect.target.id}${animation.effect.pseudoElement ?? ""} ${animation.transitionProperty}`)
          .filter((motion) => !feedback.some((press) => motion.endsWith(press)))
          .sort(),
      feedback,
    );
  await page.locator("#own").focus();
  await page.keyboard.press("Space");
  await expect(page.locator("#own")).toHaveAttribute("aria-expanded", "true");
  expect(await running()).toEqual(["own-items opacity", "own::after rotate"]);
  await settle(page);
  await page.locator("#field").focus();
  await page.evaluate(() => {
    document.getElementById("one").setAttribute("aria-expanded", "true");
    document.getElementById("one-items").hidden = false;
  });
  expect(await running()).toEqual(["one::after rotate"]);
  await open(page, disclosurePages.find((sheet) => sheet.supplement === "expanded").path);
  expect(await page.evaluate(() => document.getAnimations().length)).toBe(0);
});

test("westron.js folds a chevron inside a shadow root", async ({ page }) => {
  await mount(page, `<div id="host"></div>`);
  const seen = await page.evaluate((html) => {
    const root = document.getElementById("host").attachShadow({ mode: "open" });
    root.innerHTML = html;
    root.getElementById("shadow").click();
    return [root.getElementById("shadow").getAttribute("aria-expanded"), root.getElementById("shadow-items").hidden];
  }, group("shadow"));
  expect(seen).toEqual(["true", false]);
});

test("a tree's content list keeps no margin, padding or marker of its own: a child row's indent is the level's alone", async ({ page }) => {
  await mount(page, `
    <ul role="list" style="margin: 0; padding: 0; inline-size: 20em">
      <li class="westron-disclosure" data-variant="chevron">
        <div id="branch" class="westron-list-row"><span id="branch-title" class="westron-list-row__title">Work</span><button type="button" class="westron-disclosure__chevron" aria-expanded="true" aria-controls="branch-items" aria-labelledby="branch-title"></button></div>
        <ul id="branch-items" role="list" class="westron-disclosure__content"><li id="child" class="westron-list-row" data-level="1"><span class="westron-list-row__title">Errands</span></li></ul>
      </li>
    </ul>`);
  const seen = await page.evaluate(() => {
    const list = getComputedStyle(document.getElementById("branch-items"));
    const branch = document.getElementById("branch").getBoundingClientRect();
    return {
      list: [list.marginBlockStart, list.paddingInlineStart, list.listStyleType],
      edge: document.getElementById("child").getBoundingClientRect().left - branch.left,
      gap: document.getElementById("branch-items").getBoundingClientRect().top - branch.bottom,
    };
  });
  expect(seen).toEqual({ list: ["0px", "0px", "none"], edge: 0, gap: 0 });
});

test("unfolding turns the glyph in motion.unfold and fades the content in; folding shuts in motion.fold; reduced motion turns at once", async ({ page, browserName }) => {
  await mount(page, groups);
  const readMotion = (name) =>
    page.evaluate((name) => {
      const probe = document.createElement("div");
      probe.style.transitionDuration = `var(--westron-motion-${name}-duration)`;
      probe.style.transitionTimingFunction = `var(--westron-motion-${name}-timing-function)`;
      document.body.append(probe);
      const s = getComputedStyle(probe);
      const out = [s.transitionDuration, s.transitionTimingFunction];
      probe.remove();
      return out;
    }, name);
  const unfoldMotion = await readMotion("unfold");
  const foldMotion = await readMotion("fold");
  const firstTransitionItem = (value) => {
    let depth = 0;
    for (let i = 0; i < value.length; i += 1) {
      if (value[i] === "(") depth += 1;
      else if (value[i] === ")") depth -= 1;
      else if (value[i] === "," && depth === 0) return value.slice(0, i).trim();
    }
    return value.trim();
  };
  // Collapsed at rest: ready to fold shut in motion.fold.
  expect(firstTransitionItem(await computed(page, "#one", "transition-duration", "::after"))).toBe(foldMotion[0]);
  expect(firstTransitionItem(await computed(page, "#one", "transition-timing-function", "::after"))).toBe(foldMotion[1]);
  expect(firstTransitionItem(await computed(page, "#one-items", "transition-duration"))).toBe(foldMotion[0]);
  expect(firstTransitionItem(await computed(page, "#one-items", "transition-timing-function"))).toBe(foldMotion[1]);
  const running = () =>
    page.evaluate(() =>
      document
        .getAnimations()
        .map((animation) => `${animation.effect.target.id}${animation.effect.pseudoElement ?? ""} ${animation.transitionProperty}`)
        .sort(),
    );
  // A press from the script, the chevron focused as a press leaves it: a pointer's press would add the scale's motion.
  const press = () =>
    page.evaluate(() => {
      getComputedStyle(document.getElementById("one"), "::after").rotate;
      document.getElementById("one").focus();
      document.getElementById("one").click();
    });
  await press();
  // Expanded: unfolding runs in motion.unfold.
  expect(firstTransitionItem(await computed(page, "#one", "transition-duration", "::after"))).toBe(unfoldMotion[0]);
  expect(firstTransitionItem(await computed(page, "#one", "transition-timing-function", "::after"))).toBe(unfoldMotion[1]);
  expect(firstTransitionItem(await computed(page, "#one-items", "transition-duration"))).toBe(unfoldMotion[0]);
  expect(firstTransitionItem(await computed(page, "#one-items", "transition-timing-function"))).toBe(unfoldMotion[1]);
  expect(await running()).toEqual(["one-items opacity", "one::after rotate"]);
  await settle(page);
  await press();
  // Collapsed again: folding runs in motion.fold.
  expect(firstTransitionItem(await computed(page, "#one", "transition-duration", "::after"))).toBe(foldMotion[0]);
  expect(firstTransitionItem(await computed(page, "#one", "transition-timing-function", "::after"))).toBe(foldMotion[1]);
  expect(firstTransitionItem(await computed(page, "#one-items", "transition-duration"))).toBe(foldMotion[0]);
  expect(firstTransitionItem(await computed(page, "#one-items", "transition-timing-function"))).toBe(foldMotion[1]);
  if (browserName === "firefox") {
    // Firefox runs no transition of display: the content leaves at once, without the fade.
    expect(await running()).toEqual(["one::after rotate"]);
  } else {
    expect(await running()).toEqual(["one-items display", "one-items opacity", "one::after rotate"]);
    // While it fades out, the content is still drawn.
    await expect(page.locator("#one-items")).toBeVisible();
  }
  await settle(page);
  await expect(page.locator("#one-items")).toBeHidden();

  await page.emulateMedia({ reducedMotion: "reduce" });
  await settle(page);
  expect(await computed(page, "#one", "transition-property", "::after")).toBe("none");
  const fade = await page.evaluate(() => getComputedStyle(document.documentElement).getPropertyValue("--westron-motion-fade-duration").trim());
  const contentDuration = await computed(page, "#one-items", "transition-duration");
  expect(parseFloat(contentDuration) * (contentDuration.endsWith("ms") ? 1 : 1000)).toBeCloseTo(parseFloat(fade) * (fade.endsWith("ms") ? 1 : 1000), 3);
  await press();
  expect(await computed(page, "#one", "transition-property", "::after")).toBe("none");
  expect(await running()).toEqual(["one-items opacity"]);
});

test("right to left, the collapsed chevron points left and sits at the header's left end", async ({ page }) => {
  await mount(page, `<div dir="rtl">${group("rtl")}</div>`);
  expect(await computed(page, "#rtl", "rotate", "::after")).toBe("90deg");
  const seen = await page.evaluate(() => {
    const chevron = document.getElementById("rtl").getBoundingClientRect();
    const label = document.getElementById("rtl-label").getBoundingClientRect();
    return chevron.right <= label.left + 0.5;
  });
  expect(seen).toBe(true);
});

test("a larger root font grows the cell and the glyph with the text, centred on the first line", async ({ page }) => {
  await mount(page, `<div class="westron-text" data-role="body.regular">${group("big")}</div>`);
  await page.evaluate(() => (document.documentElement.style.fontSize = "32px"));
  const seen = await page.evaluate(() => {
    const chevron = document.getElementById("big");
    const style = getComputedStyle(chevron);
    const box = chevron.getBoundingClientRect();
    const named = document.getElementById("big-label");
    const label = { top: named.getBoundingClientRect().top + parseFloat(getComputedStyle(named).paddingTop) };
    return {
      line: parseFloat(style.lineHeight),
      fontSize: parseFloat(style.fontSize),
      side: box.width,
      height: box.height,
      glyph: parseFloat(getComputedStyle(chevron, "::after").width),
      middle: box.top + box.height / 2,
      lineMiddle: label.top + parseFloat(style.lineHeight) / 2,
    };
  });
  expect(seen.fontSize).toBeGreaterThan(28);
  expect(seen.side).toBeCloseTo(Math.max(28, seen.line), 1);
  expect(seen.height).toBeCloseTo(seen.side, 1);
  expect(seen.glyph).toBeCloseTo(0.8 * seen.fontSize, 1);
  expect(Math.abs(seen.middle - seen.lineMiddle)).toBeLessThan(0.75);
});

test("the glyph prints", async ({ page }) => {
  await mount(page, group("print"));
  await page.emulateMedia({ media: "print" });
  expect(await computed(page, "#print", "print-color-adjust", "::after")).toBe("exact");
});

test("forced colors draw the glyph in CanvasText, GrayText while disabled, and keep the ring", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  await mount(page, `${group("on")}${group("off", { extra: " disabled" })}<span id="system" style="forced-color-adjust: none"></span>`);
  await page.emulateMedia({ forcedColors: "active" });
  await settle(page);
  const system = (color) =>
    page.evaluate((color) => {
      const probe = document.getElementById("system");
      probe.style.color = color;
      return getComputedStyle(probe).color;
    }, color);
  expect(await computed(page, "#on", "background-color", "::after")).toBe(await system("CanvasText"));
  expect(await computed(page, "#off", "background-color", "::after")).toBe(await system("GrayText"));
  await page.locator("#on").focus();
  await page.keyboard.press("Shift+Tab");
  await page.keyboard.press("Tab");
  expect(await computed(page, "#on", "outline-style")).toBe("solid");
});

test.describe("under a finger", () => {
  test.use({ hasTouch: true, isMobile: true });
  test("the cell is the 44 px target, and a tap toggles it; the content under it is not the cell", async ({ page, browserName }) => {
    test.skip(browserName !== "chromium", "Playwright emulates a mobile pointer in Chromium only");
    await mount(page, group("tap"));
    const box = await page.locator("#tap").boundingBox();
    expect(box.width).toBeGreaterThanOrEqual(44);
    await page.touchscreen.tap(box.x + 2, box.y + box.height / 2);
    await expect(page.locator("#tap")).toHaveAttribute("aria-expanded", "true");
    await settle(page);
    const content = await page.locator("#tap-items").boundingBox();
    expect(content.y).toBeGreaterThanOrEqual(box.y + box.height - 0.05);
    // What is under a point 5 px into the content, below the cell's middle, is the content, not the chevron (a real
    // tap there is the browser's: Chromium's touch adjustment moves a tap near a button onto it).
    const under = await page.evaluate(([x, y]) => document.elementFromPoint(x, y).closest("#tap, #tap-items")?.id, [box.x + box.width / 2, content.y + 5]);
    expect(under).toBe("tap-items");
  });

  for (const sheet of disclosurePages) {
    test(`computed styles under a finger: ${sheet.sheet}`, async ({ page, browserName }) => {
      test.skip(browserName !== "chromium", "Playwright emulates a mobile pointer in Chromium only");
      await open(page, sheet.path);
      expect(await page.evaluate(() => matchMedia("(pointer: coarse)").matches)).toBe(true);
      expect(await page.evaluate(measureChevrons, { cells: sheet.cells, sections: themedSections })).toEqual([]);
    });
  }
});
