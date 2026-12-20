// ListRow on the web: every row of every catalog page held to its bindings in the four themes, its level's indent and
// guides, its slots on the title's first line and its height; on the contract's sheets each state's highlight, bar,
// ring, dimming, motion and focus ring; the keyboard, the pointer over the whole row, a control at the start and a
// chevron taking their own presses, disabled, the insertion mark, levels past ten, right to left, a larger root font,
// a tile's clearance, a finger and data-pointer; printed, and drawn in the system's colors under forced colors
// (spec/components/list-row/list-row.spec.yaml, platforms.web).
import { test, expect } from "@playwright/test";
import { pages, themedSections } from "./support.mjs";

const rowPages = pages.filter((page) => page.component === "list-row");

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

/**
 * Runs in the page: each drawn cell's rows in each section, held to the bindings (`cell.tokens`) and to what the
 * description says the bindings cannot: the indent and the guides of its level, the slots centred on the title's first
 * line, the height. On the contract's sheets, where each cell is one row in the cell's state, the state's bindings
 * too; a supplement's rows carry states of their own, which the contract's sheets check. Returns the differences.
 */
function measureRows({ cells, sections, supplement }) {
  const problems = [];
  const known = new Set([
    "container.minHeight", "container.paddingHorizontal", "container.paddingVertical", "container.gap",
    "container.trailingGap", "container.indent", "container.radius", "container.background", "container.opacity",
    "container.pressMotion", "container.highlightMotion", "ring.color", "ring.width", "bar.color", "bar.width",
    "title.font", "title.color", "subtitle.font", "subtitle.color", "subtitle.gap", "leading.font", "trailing.font",
    "guide.color", "guide.width",
  ]);
  for (const name of new Set(cells.flatMap((cell) => Object.keys(cell.tokens)))) {
    if (!known.has(name)) problems.push(`the binding ${name} is not held by measureRows`);
  }
  const v = (path, part) => `var(--westron-${path.replaceAll(".", "-")}${part ? `-${part}` : ""})`;
  const near = (a, b, tolerance = 0.05) => Math.abs(a - b) <= tolerance;
  // A row drawn in a state runs no motion: its fades are transitions, which only a change of state starts.
  for (const animation of document.getAnimations()) {
    problems.push(`a motion runs at load: ${animation.effect.pseudoElement ?? ""} ${animation.transitionProperty ?? animation.animationName}`);
  }
  const parts = ["font-family", "font-size", "font-weight", "line-height", "letter-spacing"];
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
    // A text role's parts set together, so that a line height relative to the size resolves against the role's size.
    const font = (path) => {
      const element = document.createElement("div");
      for (const part of parts) element.style.setProperty(part, v(path, part));
      section.append(element);
      const result = fontOf(element);
      element.remove();
      return result;
    };
    const fontOf = (element) => JSON.stringify(parts.map((part) => getComputedStyle(element).getPropertyValue(part)));
    for (const cell of cells) {
      if (cell.excluded !== null) continue;
      const where = `${theme} ${cell.column}/${cell.row}`;
      const td = section.querySelector(`td[data-column="${cell.column}"][data-row="${cell.row}"]`);
      const rows = [...td.querySelectorAll(".westron-list-row")];
      if (rows.length === 0 || (supplement === null && rows.length !== 1)) problems.push(`${where}: ${rows.length} rows`);
      const tokens = cell.tokens;
      const padX = px(v(tokens["container.paddingHorizontal"]));
      const padY = px(v(tokens["container.paddingVertical"]));
      const indent = px(v(tokens["container.indent"]));
      const gap = px(v(tokens["container.gap"]));
      const trailingGap = px(v(tokens["container.trailingGap"]));
      const guideWidth = px(v(tokens["guide.width"]));
      const minHeight = px(v(tokens["container.minHeight"]));
      rows.forEach((row, index) => {
        const at = `${where} #${index}`;
        // A row in a collapsed group's content is not drawn.
        if (row.getClientRects().length === 0) return;
        const check = (what, actual, expected) => {
          if (actual !== expected) problems.push(`${at}: ${what} is ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)}`);
        };
        const style = getComputedStyle(row);
        const rtl = style.direction === "rtl";
        const level = Number(row.dataset.level ?? 0);
        const action = row.querySelector(":scope > .westron-list-row__action");
        const title = row.querySelector(":scope > .westron-list-row__title, :scope > .westron-list-row__action > .westron-list-row__title");
        const subtitle = row.querySelector(":scope > .westron-list-row__subtitle, :scope > .westron-list-row__action > .westron-list-row__subtitle");
        const leading = row.querySelector(":scope > .westron-list-row__leading");
        const trailing = row.querySelector(":scope > .westron-list-row__trailing, :scope > .westron-list-row__action > .westron-list-row__trailing");
        const chevron = row.querySelector(":scope > .westron-disclosure__chevron");
        const current = (element) => element?.hasAttribute("aria-current") && element.getAttribute("aria-current") !== "false";
        const selected = current(action) || current(row);
        const disabled = action?.disabled || row.getAttribute("aria-disabled") === "true";

        // The container: the indent of its level, container.paddingHorizontal at both ends, the height and the radius.
        const start = parseFloat(rtl ? style.paddingRight : style.paddingLeft);
        const end = parseFloat(rtl ? style.paddingLeft : style.paddingRight);
        if (!near(start, padX + level * indent)) problems.push(`${at}: the leading padding is ${start}, expected ${padX + level * indent} at level ${level}`);
        if (!near(end, padX)) problems.push(`${at}: the trailing padding is ${end}, expected ${padX}`);
        check("container.minHeight", style.minHeight, `${minHeight}px`);
        const box = row.getBoundingClientRect();
        if (box.height < minHeight - 0.05) problems.push(`${at}: ${box.height}px tall, below ${minHeight}`);
        const top = parseFloat(style.paddingTop);
        if (top < padY - 0.05 || !near(top, parseFloat(style.paddingBottom))) problems.push(`${at}: the padding is ${style.paddingTop} over ${style.paddingBottom}, under ${padY}px or uneven`);
        check("container.radius", style.borderTopLeftRadius, probe({ "border-top-left-radius": v(tokens["container.radius"]) }, "border-top-left-radius"));

        // The words and the slots in their fonts and colors; the gaps between them.
        if (!title) {
          problems.push(`${at}: no title`);
          return;
        }
        if (!title.classList.contains("westron-text")) {
          check("title.font", fontOf(title), selected ? font("typography.body.strong") : font("typography.body.regular"));
          check("title.color", getComputedStyle(title).color, color(tokens["title.color"]));
        }
        if (subtitle) {
          check("subtitle.font", fontOf(subtitle), font(tokens["subtitle.font"]));
          check("subtitle.color", getComputedStyle(subtitle).color, color(tokens["subtitle.color"]));
          check("subtitle.gap", getComputedStyle(subtitle).marginTop, `${px(v(tokens["subtitle.gap"]))}px`);
        }
        if (leading) {
          check("leading.font", fontOf(leading), font(tokens["leading.font"]));
          check("container.gap", getComputedStyle(leading).getPropertyValue(rtl ? "margin-left" : "margin-right"), `${gap}px`);
        }
        if (trailing) {
          check("trailing.font", fontOf(trailing), font(tokens["trailing.font"]));
          check("container.trailingGap", getComputedStyle(trailing).getPropertyValue(rtl ? "margin-right" : "margin-left"), `${trailingGap}px`);
        }
        if (chevron) check("the chevron's container.trailingGap", getComputedStyle(chevron).getPropertyValue(rtl ? "margin-right" : "margin-left"), `${trailingGap}px`);

        // Every slot centred on the title's first line, whatever its height: a glyph, a tile, a check, a chip, a chevron.
        const titleBox = title.getBoundingClientRect();
        const line = titleBox.top + parseFloat(getComputedStyle(title).lineHeight) / 2;
        const scale = (element) => (element.closest('[data-westron-state~="pressed"]') && element.matches(".westron-checkbox, .westron-chip") ? 0.98 : 1);
        for (const [name, element] of [
          ["the leading slot's content", leading?.firstElementChild],
          ["the trailing slot's content", trailing?.firstElementChild ?? trailing],
          ["the chevron", chevron],
        ]) {
          if (!element) continue;
          const rect = element.getBoundingClientRect();
          const middle = rect.top + rect.height / 2;
          if (!near(middle, line, 0.75 / scale(element))) problems.push(`${at}: ${name} is centred at ${middle}, the title's first line at ${line}`);
        }
        // A frame taller than the line stands in the padding, never past the row.
        for (const element of [leading?.firstElementChild, chevron]) {
          if (!element) continue;
          const rect = element.getBoundingClientRect();
          if (rect.top < box.top - 0.5 || rect.bottom > box.bottom + 0.5) problems.push(`${at}: ${element.className} reaches past the row (${rect.top}–${rect.bottom}, the row ${box.top}–${box.bottom})`);
        }

        // The guides: one per ancestor level, guide.width wide in guide.color, the first under level 0's leading slot.
        const guides = getComputedStyle(leading ?? row, "::before");
        if (row.dataset.guides === "false") {
          check("the guides, left out", guides.content, "none");
        } else {
          const width = Math.max(0, (level - 1) * indent + guideWidth);
          if (!near(parseFloat(guides.width), width)) problems.push(`${at}: the guides are ${guides.width} across, expected ${width}px at level ${level}`);
          if (!disabled) {
            check(
              "guide.color and guide.width",
              guides.backgroundImage,
              probe({ "background-image": `linear-gradient(to right, ${v(tokens["guide.color"])} 0 ${v(tokens["guide.width"])}, transparent 0)` }, "background-image"),
            );
          }
          const offset = parseFloat(guides.getPropertyValue(rtl ? "right" : "left"));
          const expected = leading
            ? Math.min(leading.getBoundingClientRect().width / 2, indent - gap / 2) - level * indent - guideWidth / 2
            : padX;
          if (!near(offset, expected, 0.1)) problems.push(`${at}: the guides start at ${offset}, expected ${expected}`);
        }

        // A pressable row's hit area is the whole row: its action's ::after, the row its containing block.
        if (action) {
          const area = getComputedStyle(action, "::after");
          check("the hit area's position", [area.position, area.top, area.left].join(" "), "absolute 0px 0px");
          if (!near(parseFloat(area.width), box.width, 0.01) || !near(parseFloat(area.height), box.height, 0.01)) {
            problems.push(`${at}: the hit area is ${area.width} by ${area.height}, the row ${box.width} by ${box.height}`);
          }
        }

        if (supplement !== null) return;
        // The contract's sheets: the cell's state, on its one row.
        check("selected", selected, cell.state === "selected");
        check("disabled", !!disabled, cell.state === "disabled");
        check("dropTarget", row.hasAttribute("data-drop-target"), cell.state === "dropTarget");
        if (cell.options.form === "pressable") {
          check("the action", action?.localName, "button");
          check("chosen", action.getAttribute("role") === "radio" && action.getAttribute("aria-checked") === "true", cell.state === "chosen");
        } else {
          check("no action", action, null);
          check("chosen", row.hasAttribute("data-chosen"), cell.state === "chosen");
        }
        check("container.background", style.backgroundColor, color(tokens["container.background"]));
        const opacity = tokens["container.opacity"];
        for (const child of row.children) {
          check(`container.opacity on ${child.className}`, getComputedStyle(child).opacity, opacity === null ? "1" : probe({ opacity: v(opacity) }, "opacity"));
        }
        const bar = getComputedStyle(title, "::before");
        const barRadius = px(v(tokens["container.radius"]));
        const barInset = Math.min(barRadius, px(v("space.150")));
        check("bar.color", bar.backgroundColor, color(tokens["bar.color"]));
        if (tokens["bar.width"] !== null) check("bar.width", bar.width, `${px(v(tokens["bar.width"]))}px`);
        check("the bar at the leading edge", bar.getPropertyValue(rtl ? "right" : "left"), "0px");
        check("the bar's top inset", bar.top, `${barInset}px`);
        check("the bar's bottom inset", bar.bottom, `${barInset}px`);
        const expectedBarClip = probe(
          {
            "clip-path": rtl
              ? `inset(${-barInset}px 0px ${-barInset}px ${-2 * barRadius}px round ${barRadius}px)`
              : `inset(${-barInset}px ${-2 * barRadius}px ${-barInset}px 0px round ${barRadius}px)`,
          },
          "clip-path",
        );
        if (!bar.clipPath.startsWith("inset(") || bar.clipPath !== expectedBarClip) {
          problems.push(`${at}: the bar's clip-path is ${JSON.stringify(bar.clipPath)}, expected ${JSON.stringify(expectedBarClip)}`);
        }
        const ring = getComputedStyle(title, "::after");
        check("ring.color", ring.borderTopColor, color(tokens["ring.color"]));
        if (tokens["ring.width"] !== null) check("ring.width", ring.borderTopWidth, `${px(v(tokens["ring.width"]))}px`);
        if (!near(parseFloat(ring.width), box.width, 0.01) || !near(parseFloat(ring.height), box.height, 0.01)) {
          problems.push(`${at}: the ring is ${ring.width} by ${ring.height}, the row ${box.width} by ${box.height}`);
        }
        // The motions: container.highlightMotion, container.pressMotion while pressed.
        const motion = cell.state === "pressed" ? tokens["container.pressMotion"] : tokens["container.highlightMotion"];
        check("the highlight's motion", style.transitionDuration, probe({ "transition-duration": v(motion, "duration") }, "transition-duration"));
        check("the highlight's curve", style.transitionTimingFunction, probe({ "transition-timing-function": v(motion, "timing-function") }, "transition-timing-function"));
        // The shared focus ring, inside the row's edge.
        if (cell.state === "focus") {
          check("the focus ring", [style.outlineStyle, style.outlineWidth, style.outlineColor, style.outlineOffset].join(" "), [
            "solid",
            `${px(v("stroke.focus"))}px`,
            color("color.border.focus"),
            `${-px(v("stroke.focus"))}px`,
          ].join(" "));
        } else {
          check("no focus ring", style.outlineStyle, "none");
        }
      });
    }
  }
  return problems;
}

test("the catalog draws the row in every form and state, with the supplements", () => {
  const sheets = rowPages.map((page) => page.sheet);
  expect(sheets.filter((sheet) => !sheet.includes("_form") || sheet.startsWith("form")).sort()).toEqual(["form-pressable_rows-1", "form-pressable_rows-2", "form-static"]);
  const states = (sheet) => rowPages.find((page) => page.sheet === sheet).cells.filter((cell) => cell.column === "true").map((cell) => cell.state);
  expect(states("form-pressable_rows-1")).toEqual([null, "hover", "focus", "pressed", "selected", "chosen"]);
  expect(states("form-pressable_rows-2")).toEqual(["disabled", "dropTarget"]);
  expect(states("form-static")).toEqual([null, "selected", "chosen", "disabled", "dropTarget"]);
  expect(new Set(rowPages.map((page) => page.supplement).filter(Boolean))).toEqual(
    new Set(["selected", "tree", "slots", "task", "long-title", "drag", "right-to-left", "composition"]),
  );
});

test.describe("computed styles by data-theme", () => {
  for (const sheet of rowPages) {
    test(sheet.sheet, async ({ page }) => {
      await open(page, sheet.path);
      const problems = await page.evaluate(measureRows, { cells: sheet.cells, sections: themedSections, supplement: sheet.supplement });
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

const settle = (page) => page.evaluate(() => document.getAnimations().forEach((animation) => animation.finish()));

/** The color a token resolves to on the page, as getComputedStyle writes it. */
const tokenColor = (page, path) =>
  page.evaluate((path) => {
    const probe = document.createElement("span");
    probe.style.color = `var(--westron-${path.replaceAll(".", "-")})`;
    document.body.append(probe);
    const value = getComputedStyle(probe).color;
    probe.remove();
    return value;
  }, path);

const icon = (glyph) => `<span class="westron-icon" data-glyph="${glyph}" aria-hidden="true"></span>`;

const list = `
  <main class="westron-text" data-role="body.regular" style="inline-size: 20em">
    <input id="field" aria-label="Before">
    <ul role="list" style="margin: 0; padding: 0">
      <li id="inbox" class="westron-list-row"><span class="westron-list-row__leading">${icon("tray")}</span><button id="inbox-action" type="button" class="westron-list-row__action"><span class="westron-list-row__title">Inbox</span><span class="westron-list-row__subtitle">Due today</span><span class="westron-list-row__trailing">12</span></button></li>
      <li id="static" class="westron-list-row"><span class="westron-list-row__title">Static</span></li>
      <li id="off" class="westron-list-row"><button id="off-action" type="button" class="westron-list-row__action" disabled><span class="westron-list-row__title">Archive</span></button></li>
      <li id="task" class="westron-list-row" data-level="1"><span class="westron-list-row__leading"><input id="task-check" type="checkbox" class="westron-checkbox" data-variant="check" aria-labelledby="task-title"></span><button id="task-action" type="button" class="westron-list-row__action"><span id="task-title" class="westron-list-row__title">Call the plumber</span></button></li>
      <li class="westron-disclosure" data-variant="chevron">
        <div id="work" class="westron-list-row"><span class="westron-list-row__leading">${icon("briefcase")}</span><button id="work-action" type="button" class="westron-list-row__action"><span id="work-title" class="westron-list-row__title">Work</span><span class="westron-list-row__trailing">9</span></button><button id="work-chevron" type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-controls="work-items" aria-labelledby="work-title" data-westron-toggle></button></div>
        <ul id="work-items" class="westron-disclosure__content" role="list" hidden>
          <li class="westron-list-row" data-level="1"><button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Errands</span></button></li>
        </ul>
      </li>
    </ul>
    <input id="last" aria-label="After">
  </main>
  <script>
    window.presses = {};
    for (const action of document.querySelectorAll(".westron-list-row__action")) {
      action.addEventListener("click", () => (window.presses[action.id] = (window.presses[action.id] ?? 0) + 1));
    }
  </script>`;

/** The list, with a click counter on each action: innerHTML runs no script. */
async function mountList(page) {
  await mount(page, list);
  await page.evaluate(() => {
    window.presses = {};
    for (const action of document.querySelectorAll(".westron-list-row__action")) {
      action.addEventListener("click", () => (window.presses[action.id] = (window.presses[action.id] ?? 0) + 1));
    }
  });
}

test("the keyboard reaches each pressable row, Enter and Space press it, the ring drawn around the row; a static and a disabled row are skipped", async ({ page, browserName }) => {
  await mountList(page);
  await page.locator("#field").focus();
  const tab = browserName === "webkit" ? "Alt+Tab" : "Tab";
  await page.keyboard.press(tab);
  await expect(page.locator("#inbox-action")).toBeFocused();
  expect(await computed(page, "#inbox", "outline-style")).toBe("solid");
  expect(await computed(page, "#inbox", "outline-width")).toBe("2px");
  expect(await computed(page, "#inbox", "outline-offset")).toBe("-2px");
  expect(await computed(page, "#inbox-action", "outline-style")).toBe("none");
  await page.keyboard.press("Enter");
  await page.keyboard.press("Space");
  expect(await page.evaluate(() => window.presses)).toEqual({ "inbox-action": 2 });
  await page.keyboard.press(tab);
  await expect(page.locator("#task-check")).toBeFocused();
  expect(await computed(page, "#task", "outline-style")).toBe("none");
  await page.keyboard.press(tab);
  await expect(page.locator("#task-action")).toBeFocused();
  await page.keyboard.press(tab);
  await expect(page.locator("#work-action")).toBeFocused();
  await page.keyboard.press(tab);
  await expect(page.locator("#work-chevron")).toBeFocused();
  expect(await computed(page, "#work", "outline-style")).toBe("none");
  await page.keyboard.press(tab);
  await expect(page.locator("#last")).toBeFocused();
  await expect(page.locator("main > ul")).toMatchAriaSnapshot(`
    - list:
      - listitem:
        - button "Inbox Due today 12"
      - listitem: Static
      - listitem:
        - button "Archive" [disabled]
      - listitem:
        - checkbox "Call the plumber"
        - button "Call the plumber"
      - listitem:
        - button "Work 9"
        - button "Work"`);
});

test("a press anywhere on the row presses its action; a check at the start and the chevron take their own", async ({ page }) => {
  await mountList(page);
  const box = await page.locator("#inbox").boundingBox();
  // The start padding, the glyph in the leading slot, the gap after it and the end padding.
  await page.mouse.click(box.x + 3, box.y + box.height / 2);
  const glyph = await page.locator("#inbox .westron-icon").boundingBox();
  await page.mouse.click(glyph.x + glyph.width / 2, glyph.y + glyph.height / 2);
  await page.mouse.click(box.x + box.width - 3, box.y + 3);
  expect(await page.evaluate(() => window.presses)).toEqual({ "inbox-action": 3 });
  // A press draws no focus ring.
  expect(await computed(page, "#inbox", "outline-style")).toBe("none");

  await page.locator("#task-check").click();
  await expect(page.locator("#task-check")).toBeChecked();
  const check = await page.locator("#task-check").boundingBox();
  await page.mouse.click(check.x + 2, check.y + check.height - 2);
  await expect(page.locator("#task-check")).not.toBeChecked();
  expect(await page.evaluate(() => window.presses["task-action"])).toBeUndefined();

  await page.locator("#work-chevron").click();
  await expect(page.locator("#work-chevron")).toHaveAttribute("aria-expanded", "true");
  await expect(page.locator("#work-items")).toBeVisible();
  expect(await page.evaluate(() => window.presses["work-action"])).toBeUndefined();
  await page.locator("#work .westron-list-row__title").click();
  expect(await page.evaluate(() => window.presses["work-action"])).toBe(1);
  await expect(page.locator("#work-chevron")).toHaveAttribute("aria-expanded", "true");
});

test("hover and a held press tint the row; a disabled row takes no press, enters neither, and dims its words once", async ({ page }) => {
  await mountList(page);
  const background = () => computed(page, "#inbox", "background-color");
  await page.locator("#inbox .westron-list-row__subtitle").hover();
  await settle(page);
  expect(await background()).toBe(await tokenColor(page, "color.background.hover"));
  await page.mouse.down();
  await settle(page);
  expect(await background()).toBe(await tokenColor(page, "color.background.pressed"));
  expect(await computed(page, "#inbox", "transition-duration")).toBe(
    await page.evaluate(() => {
      const probe = document.createElement("div");
      probe.style.transitionDuration = "var(--westron-motion-press-duration)";
      document.body.append(probe);
      const value = getComputedStyle(probe).transitionDuration;
      probe.remove();
      return value;
    }),
  );
  await page.mouse.up();
  await page.mouse.move(0, 0);
  await settle(page);
  expect(await background()).toBe("rgba(0, 0, 0, 0)");

  await page.locator("#off").hover();
  await page.mouse.down();
  await settle(page);
  expect(await computed(page, "#off", "background-color")).toBe("rgba(0, 0, 0, 0)");
  await page.mouse.up();
  expect(await page.evaluate(() => window.presses["off-action"])).toBeUndefined();
  expect(await computed(page, "#off-action", "opacity")).toBe("0.4");
  expect(await computed(page, "#off .westron-list-row__title", "opacity")).toBe("1");
});

test("a disabled branch dims its words and slots, not its chevron, which still folds", async ({ page }) => {
  await mountList(page);
  await page.evaluate(() => (document.getElementById("work-action").disabled = true));
  expect(await computed(page, "#work .westron-list-row__leading", "opacity")).toBe("0.4");
  expect(await computed(page, "#work-action", "opacity")).toBe("0.4");
  expect(await computed(page, "#work-chevron", "opacity")).toBe("1");
  await page.locator("#work-chevron").click();
  await expect(page.locator("#work-chevron")).toHaveAttribute("aria-expanded", "true");
});

test("a disabled row with a check at its start: the product disables the check too, dimmed once with the slot, and a press does nothing", async ({ page }) => {
  await mount(page, `
    <main class="westron-text" data-role="body.regular" style="inline-size: 20em">
      <div id="bare" class="westron-list-row" aria-disabled="true"><span class="westron-list-row__leading"><input id="bare-check" type="checkbox" class="westron-checkbox" data-variant="check" aria-labelledby="bare-title" disabled></span><span id="bare-title" class="westron-list-row__title">Call the plumber</span></div>
      <div id="labelled" class="westron-list-row" aria-disabled="true"><span class="westron-list-row__leading"><label id="labelled-check" class="westron-checkbox" data-variant="check"><input id="labelled-input" type="checkbox" class="westron-checkbox__input" disabled><span class="westron-checkbox__label">Done</span></label></span><span class="westron-list-row__title">Pay the rent</span></div>
    </main>`);
  for (const id of ["bare", "labelled"]) {
    expect(await computed(page, `#${id} > .westron-list-row__leading`, "opacity")).toBe("0.4");
    expect(await computed(page, `#${id}-check`, "opacity")).toBe("1");
  }
  await page.locator("#bare-check").evaluate((check) => check.click());
  await page.locator("#labelled-check").evaluate((label) => label.click());
  await page.locator("#bare-check").click({ force: true });
  expect(await page.evaluate(() => [document.getElementById("bare-check").checked, document.getElementById("labelled-input").checked])).toEqual([false, false]);
  await expect(page.locator("#bare-check")).toBeDisabled();
});

test("data-westron-state forces nothing on a static row, which enters no hover, pressed or focus", async ({ page }) => {
  await mount(page, `
    <div id="static" class="westron-list-row" data-westron-state="hover pressed focus"><span class="westron-list-row__title">Static</span></div>
    <div id="pressable" class="westron-list-row" data-westron-state="hover focus"><button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Pressable</span></button></div>`);
  expect(await computed(page, "#static", "background-color")).toBe("rgba(0, 0, 0, 0)");
  expect(await computed(page, "#static", "outline-style")).toBe("none");
  expect(await computed(page, "#pressable", "background-color")).toBe(await tokenColor(page, "color.background.hover"));
  expect(await computed(page, "#pressable", "outline-style")).toBe("solid");
});

test("a row with no words is named by aria-label on its action, which replaces every word the action holds; a static <div> takes no name", async ({ page }) => {
  await mount(page, `
    <ul role="list" style="margin: 0; padding: 0">
      <li class="westron-list-row"><span class="westron-list-row__leading">${icon("tray")}</span><button id="named" type="button" class="westron-list-row__action" aria-label="Inbox, 12 due"><span class="westron-list-row__trailing">12</span></button></li>
    </ul>
    <ul role="list" style="margin: 0; padding: 0"><li id="item" class="westron-list-row" aria-label="Inbox"><span class="westron-list-row__leading">${icon("tray")}</span></li></ul>
    <section id="alone" aria-label="Alone"><div class="westron-list-row" aria-label="Inbox"><span class="westron-list-row__leading">${icon("tray")}</span></div></section>`);
  await expect(page.locator("#named")).toHaveAccessibleName("Inbox, 12 due");
  // On an <li>, the three engines give the listitem the name; what a screen reader reads of it is its own.
  await expect(page.locator("#item")).toHaveAccessibleName("Inbox");
  // aria-label is prohibited on a generic <div> (axe's aria-prohibited-attr): the accessibility tree drops it.
  expect(await page.locator("#alone").ariaSnapshot()).toBe(`- region "Alone"`);
});

test("a link as the action: named by its words, a press follows it anywhere on the row; the title keeps its color under a page's own link color, the trailing slot takes it", async ({ page }) => {
  await mount(page, `
    <ul role="list" style="margin: 0; padding: 0; inline-size: 20em">
      <li id="row" class="westron-list-row"><span class="westron-list-row__leading">${icon("tray")}</span><a id="link" class="westron-list-row__action" href="#opened"><span class="westron-list-row__title">Inbox</span><span class="westron-list-row__subtitle">Due today</span><span class="westron-list-row__trailing">12</span></a></li>
    </ul>`);
  await expect(page.locator("#link")).toHaveAccessibleName("Inbox Due today 12");
  await expect(page.locator("#row")).toMatchAriaSnapshot(`- link "Inbox Due today 12"`);
  // catalog.css, unlayered, colors every link: what the action's own color does not reach.
  const pageLink = await tokenColor(page, "color.text.accent");
  expect(await computed(page, "#link", "color")).toBe(pageLink);
  expect(await computed(page, "#row .westron-list-row__title", "color")).toBe(await tokenColor(page, "color.text.primary"));
  expect(await computed(page, "#row .westron-list-row__subtitle", "color")).toBe(await tokenColor(page, "color.text.secondary"));
  expect(await computed(page, "#row .westron-list-row__trailing", "color")).toBe(pageLink);
  const box = await page.locator("#row").boundingBox();
  await page.mouse.click(box.x + 3, box.y + box.height / 2);
  expect(await page.evaluate(() => location.hash)).toBe("#opened");
});

test("rows of one line with a tile keep space.50 above and below it, a chip or a chevron beside it or not; with a check or a chevron alone as high as a title; data-disclosure-aligns-leaves lines the leaves' ends up with the branches'", async ({ page }) => {
  const tile = (glyph) => `<span class="westron-icon-tile" data-glyph="${glyph}" aria-hidden="true"></span>`;
  await mount(page, `
    <main class="westron-text" data-role="body.regular">
      <ul role="list" style="margin: 0; padding: 0; inline-size: 20em" data-disclosure-aligns-leaves>
        <li id="tile" class="westron-list-row"><span class="westron-list-row__leading">${tile("tray")}</span><button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Inbox</span><span id="tile-end" class="westron-list-row__trailing">12</span></button></li>
        <li id="trailing-tile" class="westron-list-row"><button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Inbox</span><span class="westron-list-row__trailing">${tile("tray")}</span></button></li>
        <li id="chip" class="westron-list-row"><span class="westron-list-row__leading">${tile("bag")}</span><button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Groceries</span><span id="chip-end" class="westron-list-row__trailing"><span class="westron-chip" data-variant="chip"><span class="westron-chip__label">Shared</span></span></span></button></li>
        <li id="check" class="westron-list-row"><span class="westron-list-row__leading"><input type="checkbox" class="westron-checkbox" data-variant="check" aria-labelledby="check-title"></span><span id="check-title" class="westron-list-row__title">Task</span></li>
        <li class="westron-disclosure" data-variant="chevron"><div id="branch" class="westron-list-row"><span class="westron-list-row__leading">${tile("briefcase")}</span><button type="button" class="westron-list-row__action"><span id="branch-title" class="westron-list-row__title">Work</span><span id="branch-end" class="westron-list-row__trailing">9</span></button><button type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-controls="branch-items" aria-labelledby="branch-title"></button></div><ul id="branch-items" role="list" class="westron-disclosure__content" hidden></ul></li>
        <li id="title" class="westron-list-row"><span class="westron-list-row__title">Title alone</span></li>
        <li class="westron-disclosure" data-variant="chevron"><div id="bare-branch" class="westron-list-row"><button type="button" class="westron-list-row__action"><span id="bare-title" class="westron-list-row__title">Errands</span></button><button type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-controls="bare-items" aria-labelledby="bare-title"></button></div><ul id="bare-items" role="list" class="westron-disclosure__content" hidden></ul></li>
        <li id="tile-two" class="westron-list-row"><span class="westron-list-row__leading">${tile("tray")}</span><button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Inbox</span><span class="westron-list-row__subtitle">Due today</span></button></li>
        <li id="two" class="westron-list-row"><button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Inbox</span><span class="westron-list-row__subtitle">Due today</span></button></li>
      </ul>
    </main>`);
  const seen = await page.evaluate(() => {
    const box = (id) => document.getElementById(id).getBoundingClientRect();
    const probe = document.createElement("div");
    probe.style.blockSize = "var(--westron-space-50)";
    document.body.append(probe);
    const clearance = probe.getBoundingClientRect().height;
    probe.remove();
    const tiles = ["tile", "trailing-tile", "chip", "branch"].map((id) => {
      const row = box(id);
      const tile = document.querySelector(`#${id} .westron-icon-tile`).getBoundingClientRect();
      return { height: row.height, above: tile.top - row.top, below: row.bottom - tile.bottom, side: tile.height };
    });
    return {
      clearance,
      tiles,
      heights: ["check", "bare-branch", "title"].map((id) => box(id).height),
      two: ["tile-two", "two"].map((id) => box(id).height),
      target: parseFloat(getComputedStyle(document.getElementById("title")).minHeight),
      ends: ["tile-end", "chip-end", "branch-end"].map((id) => box(id).right),
    };
  });
  // The tile, 1.5 lines, with space.50 clear above and below it: a leaf with a tile as high as a branch with one.
  for (const tile of seen.tiles) {
    expect(Math.abs(tile.above - seen.clearance)).toBeLessThan(0.25);
    expect(Math.abs(tile.below - seen.clearance)).toBeLessThan(0.25);
    expect(tile.height).toBeCloseTo(Math.max(seen.target, tile.side + 2 * seen.clearance), 1);
    expect(tile.height).toBeCloseTo(seen.tiles[0].height, 1);
  }
  // Without a tile, a check or a chevron keeps the row as high as a title alone.
  for (const height of seen.heights) expect(height).toBeCloseTo(seen.heights[2], 1);
  // A second line keeps its padding, a tile beside it or not.
  expect(seen.two[0]).toBeCloseTo(seen.two[1], 1);
  for (const end of seen.ends) expect(end).toBeCloseTo(seen.ends[2], 1);
});

test("data-pointer sets a finger's sizes or a mouse's for what it holds, whatever the device's, the nearest winning: the target, the control sizes, the guides and a tile's row", async ({ page }) => {
  const tile = `<span class="westron-icon-tile" data-glyph="tray" aria-hidden="true"></span>`;
  const list = (id) =>
    `<ul role="list" style="margin: 0; padding: 0; inline-size: 20em"><li id="${id}" class="westron-list-row" data-level="1"><span class="westron-list-row__leading">${tile}</span><span class="westron-list-row__title">Inbox</span></li></ul>`;
  await mount(page, `
    <main class="westron-text" data-role="body.regular">
      ${list("device")}
      <div data-pointer="coarse">
        ${list("coarse")}
        <div data-pointer="fine">${list("fine")}</div>
      </div>
      <div data-pointer="fine">${list("fine-alone")}</div>
    </main>`);
  const seen = await page.evaluate(() => {
    const read = (id) => {
      const row = document.getElementById(id);
      const style = getComputedStyle(row);
      return {
        target: style.getPropertyValue("--westron-size-target-minimum").trim(),
        control: style.getPropertyValue("--westron-size-control-m").trim(),
        guide: getComputedStyle(row.querySelector(".westron-list-row__leading"), "::before").width,
        height: Math.round(row.getBoundingClientRect().height * 100) / 100,
      };
    };
    return {
      coarseDevice: matchMedia("(pointer: coarse)").matches,
      rows: Object.fromEntries(["device", "coarse", "fine", "fine-alone"].map((id) => [id, read(id)])),
    };
  });
  const finger = { target: "44px", control: "36px", guide: "1.5px" };
  const mouse = { target: "28px", control: "32px", guide: "1px" };
  expect(seen.rows.device).toMatchObject(seen.coarseDevice ? finger : mouse);
  expect(seen.rows.coarse).toMatchObject(finger);
  expect(seen.rows.fine).toMatchObject(mouse);
  expect(seen.rows.fine).toEqual(seen.rows["fine-alone"]);
  // A tile's row of one line: the target's 44 px under a finger, more than the tile's clearance asks.
  expect(seen.rows.coarse.height).toBeCloseTo(44, 1);
  expect(seen.rows.fine.height).toBeLessThan(44);
});

test("selected tints the row, sets the title in body.strong and draws the bar at the leading edge; aria-current=\"false\" is none", async ({ page }) => {
  await mountList(page);
  await page.evaluate(() => document.getElementById("inbox-action").setAttribute("aria-current", "page"));
  await settle(page);
  expect(await computed(page, "#inbox", "background-color")).toBe(await tokenColor(page, "color.background.selected"));
  expect(await computed(page, "#inbox .westron-list-row__title", "font-weight")).toBe(
    await page.evaluate(() => getComputedStyle(document.documentElement).getPropertyValue("--westron-typography-body-strong-font-weight").trim()),
  );
  expect(await computed(page, "#inbox .westron-list-row__title", "background-color", "::before")).toBe(await tokenColor(page, "color.border.focus"));
  const expectedBar = await page.evaluate(() => {
    const probe = document.createElement("div");
    probe.style.paddingTop = "min(var(--westron-radius-row), var(--westron-space-150))";
    probe.style.clipPath =
      "inset(calc(-1 * min(var(--westron-radius-row), var(--westron-space-150))) calc(-2 * var(--westron-radius-row)) calc(-1 * min(var(--westron-radius-row), var(--westron-space-150))) 0 round var(--westron-radius-row))";
    document.body.append(probe);
    const style = getComputedStyle(probe);
    const result = { inset: style.paddingTop, clipPath: style.clipPath };
    probe.remove();
    return result;
  });
  expect(await computed(page, "#inbox .westron-list-row__title", "top", "::before")).toBe(expectedBar.inset);
  expect(await computed(page, "#inbox .westron-list-row__title", "bottom", "::before")).toBe(expectedBar.inset);
  const barClip = await computed(page, "#inbox .westron-list-row__title", "clip-path", "::before");
  expect(barClip.startsWith("inset(")).toBe(true);
  expect(barClip).toBe(expectedBar.clipPath);
  await page.evaluate(() => document.getElementById("inbox-action").setAttribute("aria-current", "false"));
  await settle(page);
  expect(await computed(page, "#inbox", "background-color")).toBe("rgba(0, 0, 0, 0)");
  expect(await computed(page, "#inbox .westron-list-row__title", "background-color", "::before")).toBe("rgba(0, 0, 0, 0)");
});

test("the level indents the row by container.indent, ten through data-level and any through the custom property", async ({ page }) => {
  await mount(
    page,
    [0, 1, 3, 10]
      .map((level) => `<div id="l${level}" class="westron-list-row" data-level="${level}"><span class="westron-list-row__title">L${level}</span></div>`)
      .join("") +
      `<div id="l12" class="westron-list-row" data-level="12" style="--westron-list-row-level: 12"><span class="westron-list-row__title">L12</span></div>` +
      `<div id="l14" class="westron-list-row" style="--westron-list-row-level: 14"><span class="westron-list-row__title">L14</span></div>`,
  );
  for (const level of [0, 1, 3, 10, 12, 14]) {
    expect(await computed(page, `#l${level}`, "padding-left")).toBe(`${12 + level * 24}px`);
    expect(await computed(page, `#l${level}`, "padding-right")).toBe("12px");
  }
  // A row at level 0 draws no guide; one at level 3 two, then three at its own start.
  expect(parseFloat(await computed(page, "#l0", "width", "::before"))).toBe(0);
  expect(await computed(page, "#l3", "width", "::before")).toBe(`${2 * 24 + 1}px`);
});

test("the insertion mark: over the top or the bottom edge, from its level's leading slot, above the next row", async ({ page }) => {
  await mount(
    page,
    `<div style="inline-size: 20em">
       <div id="top" class="westron-list-row" data-list-row-insertion="top"><span class="westron-list-row__title">Top</span></div>
       <div id="bottom" class="westron-list-row" data-level="1" data-list-row-insertion="bottom" data-list-row-insertion-level="2"><span class="westron-list-row__title">Bottom</span></div>
       <div id="none" class="westron-list-row" aria-current="true"><span class="westron-list-row__title">None</span></div>
     </div>`,
  );
  const mark = (id) =>
    page.evaluate((id) => {
      const style = getComputedStyle(document.getElementById(id), "::after");
      return { opacity: style.opacity, left: style.left, right: style.right, top: style.top, bottom: style.bottom, height: style.height };
    }, id);
  const top = await mark("top");
  expect(top).toMatchObject({ opacity: "1", left: "12px", right: "12px", top: "-1px", height: "2px" });
  const bottom = await mark("bottom");
  expect(bottom).toMatchObject({ opacity: "1", left: `${12 + 2 * 24}px`, right: "12px", bottom: "-1px", height: "2px" });
  expect((await mark("none")).opacity).toBe("0");
  expect(await computed(page, "#top", "background-color", "::after")).toBe(await tokenColor(page, "color.border.insertion"));
  // The row with the mark stands above the selected row after it.
  expect(await computed(page, "#bottom", "z-index")).toBe("1");
  expect(await computed(page, "#none", "z-index")).toBe("0");
  // The mark fades in motion.fade, moving at once to another edge.
  await page.evaluate(() => document.getElementById("none").setAttribute("data-list-row-insertion", "top"));
  expect(await page.evaluate(() => document.getAnimations().map((animation) => `${animation.effect.pseudoElement} ${animation.transitionProperty}`))).toEqual(["::after opacity"]);
});

test("right to left: the indent and the slots from the right, the bar at the right edge, the guides under the slots", async ({ page }) => {
  await mount(
    page,
    `<div dir="rtl" style="inline-size: 20em">
       <div id="rtl" class="westron-list-row" data-level="2"><span class="westron-list-row__leading">${icon("tray")}</span><button type="button" class="westron-list-row__action" aria-current="true"><span class="westron-list-row__title">Inbox</span><span class="westron-list-row__trailing">12</span></button></div>
     </div>`,
  );
  expect(await computed(page, "#rtl", "padding-right")).toBe(`${12 + 2 * 24}px`);
  expect(await computed(page, "#rtl", "padding-left")).toBe("12px");
  expect(await computed(page, "#rtl .westron-list-row__title", "right", "::before")).toBe("0px");
  expect(await computed(page, "#rtl .westron-list-row__title", "top", "::before")).toBe("12px");
  expect(await computed(page, "#rtl .westron-list-row__title", "bottom", "::before")).toBe("12px");
  const rtlBarClip = await computed(page, "#rtl .westron-list-row__title", "clip-path", "::before");
  expect(rtlBarClip.startsWith("inset(")).toBe(true);
  expect(rtlBarClip).toBe(
    await page.evaluate(() => {
      const probe = document.createElement("div");
      probe.style.clipPath =
        "inset(calc(-1 * min(var(--westron-radius-row), var(--westron-space-150))) 0 calc(-1 * min(var(--westron-radius-row), var(--westron-space-150))) calc(-2 * var(--westron-radius-row)) round var(--westron-radius-row))";
      document.body.append(probe);
      const value = getComputedStyle(probe).clipPath;
      probe.remove();
      return value;
    }),
  );
  const seen = await page.evaluate(() => {
    const row = document.getElementById("rtl").getBoundingClientRect();
    const leading = document.querySelector("#rtl .westron-list-row__leading").getBoundingClientRect();
    const trailing = document.querySelector("#rtl .westron-list-row__trailing").getBoundingClientRect();
    return { leading: row.right - leading.right, trailing: trailing.left - row.left };
  });
  expect(seen.leading).toBeCloseTo(12 + 2 * 24, 1);
  expect(seen.trailing).toBeCloseTo(12, 1);
});

test("a larger root font grows the row with its text, the slots still on the first line", async ({ page }) => {
  await mountList(page);
  await page.evaluate(() => (document.documentElement.style.fontSize = "32px"));
  const seen = await page.evaluate(() => {
    const title = document.querySelector("#inbox .westron-list-row__title");
    const line = title.getBoundingClientRect().top + parseFloat(getComputedStyle(title).lineHeight) / 2;
    const middle = (selector) => {
      const rect = document.querySelector(selector).getBoundingClientRect();
      return rect.top + rect.height / 2;
    };
    return {
      line,
      glyph: middle("#inbox .westron-icon"),
      count: middle("#inbox .westron-list-row__trailing"),
      chevronLine: (() => {
        const work = document.querySelector("#work .westron-list-row__title");
        return work.getBoundingClientRect().top + parseFloat(getComputedStyle(work).lineHeight) / 2;
      })(),
      chevron: middle("#work-chevron"),
      chevronSide: document.getElementById("work-chevron").getBoundingClientRect().width,
      chevronLineHeight: parseFloat(getComputedStyle(document.getElementById("work-chevron")).lineHeight),
      height: document.getElementById("inbox").getBoundingClientRect().height,
      fontSize: parseFloat(getComputedStyle(title).fontSize),
    };
  });
  expect(seen.fontSize).toBeGreaterThan(28);
  expect(Math.abs(seen.glyph - seen.line)).toBeLessThan(0.75);
  expect(Math.abs(seen.count - seen.line)).toBeLessThan(0.75);
  expect(Math.abs(seen.chevron - seen.chevronLine)).toBeLessThan(0.75);
  expect(seen.chevronSide).toBeGreaterThanOrEqual(seen.chevronLineHeight - 0.05);
  expect(seen.height).toBeGreaterThan(2 * seen.fontSize);
});

test("selected fades the row's tint and its bar in; reduced motion keeps the fades", async ({ page }) => {
  await mountList(page);
  // The styles before the change, read, so that the change starts a transition from them.
  const flip = (on) =>
    page.evaluate((on) => {
      getComputedStyle(document.getElementById("inbox")).backgroundColor;
      getComputedStyle(document.querySelector("#inbox .westron-list-row__title"), "::before").backgroundColor;
      const action = document.getElementById("inbox-action");
      if (on) action.setAttribute("aria-current", "true");
      else action.removeAttribute("aria-current");
    }, on);
  await flip(true);
  const running = () =>
    page.evaluate(() =>
      document
        .getAnimations()
        .map((animation) => `${animation.effect.target.id || animation.effect.target.className}${animation.effect.pseudoElement ?? ""} ${animation.transitionProperty}`)
        .sort(),
    );
  expect(await running()).toEqual(["inbox background-color", "westron-list-row__title::before background-color"]);
  await settle(page);
  await page.emulateMedia({ reducedMotion: "reduce" });
  await settle(page);
  await flip(false);
  expect(await running()).toEqual(["inbox background-color", "westron-list-row__title::before background-color"]);
});

test("the guides, the bar, the ring and the mark print", async ({ page }) => {
  await mount(
    page,
    `<div id="row" class="westron-list-row" data-level="2" data-drop-target aria-current="true" data-list-row-insertion="top"><span class="westron-list-row__leading">${icon("tray")}</span><span class="westron-list-row__title">Inbox</span></div>`,
  );
  await page.emulateMedia({ media: "print" });
  for (const [selector, pseudo] of [
    ["#row", "::after"],
    ["#row .westron-list-row__leading", "::before"],
    ["#row .westron-list-row__title", "::before"],
    ["#row .westron-list-row__title", "::after"],
  ]) {
    expect(await computed(page, selector, "print-color-adjust", pseudo), `${selector}${pseudo}`).toBe("exact");
  }
});

test("forced colors draw the guides in GrayText, the bar, the ring and the mark in Highlight", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  await mount(
    page,
    `<div id="row" class="westron-list-row" data-level="2" data-drop-target aria-current="true" data-list-row-insertion="top"><span class="westron-list-row__leading">${icon("tray")}</span><span class="westron-list-row__title">Inbox</span></div>
     <div id="bare" class="westron-list-row" data-level="2"><span class="westron-list-row__title">Bare</span></div>
     <span id="system" style="forced-color-adjust: none"></span>`,
  );
  await page.emulateMedia({ forcedColors: "active" });
  await settle(page);
  const system = (color) =>
    page.evaluate((color) => {
      const probe = document.getElementById("system");
      probe.style.color = color;
      return getComputedStyle(probe).color;
    }, color);
  const gray = await system("GrayText");
  expect(await computed(page, "#row .westron-list-row__leading", "background-image", "::before")).toContain(gray);
  expect(await computed(page, "#bare", "background-image", "::before")).toContain(gray);
  const highlight = await system("Highlight");
  expect(await computed(page, "#row", "background-color", "::after")).toBe(highlight);
  expect(await computed(page, "#row .westron-list-row__title", "background-color", "::before")).toBe(highlight);
  expect(await computed(page, "#row .westron-list-row__title", "border-top-color", "::after")).toBe(highlight);
});

test("a section that is a choice: the row is the product's heading, its title a labelled Rule inside the action", async ({ page }) => {
  // A heading inside a <button> would lose its role (a button's children are presentational) and is not valid HTML;
  // so the row's element is the heading and the action its child. The Rule is a <span> inside the title, not the
  // title itself, whose ::before and ::after are the row's bar and ring.
  await mount(
    page,
    `<ul role="list" style="margin: 0; padding: 0; inline-size: 20em"><li><h3 id="row" class="westron-list-row"><button type="button" class="westron-list-row__action"><span class="westron-list-row__title"><span id="title" class="westron-rule"><span class="westron-rule__label">Work</span></span></span></button></h3></li></ul>`,
  );
  await expect(page.locator("ul")).toMatchAriaSnapshot(`
    - list:
      - listitem:
        - heading "Work" [level=3]:
          - button "Work"`);
  // Rule draws the label in heading.overline and its line after it, across the rest of the title's column.
  expect(await computed(page, "#title .westron-rule__label", "font-size")).toBe(await page.evaluate(() => {
    const probe = document.createElement("span");
    probe.style.fontSize = "var(--westron-typography-heading-overline-font-size)";
    document.body.append(probe);
    return getComputedStyle(probe).fontSize;
  }));
  const label = await page.locator("#title .westron-rule__label").boundingBox();
  const title = await page.locator("#title").boundingBox();
  const line = parseFloat(await computed(page, "#title", "width", "::after"));
  expect(line).toBeGreaterThan(title.width / 2);
  expect(label.width + 8 + line).toBeCloseTo(title.width, 0);
  // The browser's margins and weight of a heading are the row's: none, and body.regular's. (Without the catalog's own
  // rule on h3, which, unlayered, wins over westron's layers, as a product's would.)
  await page.evaluate(() => document.querySelector('link[href="catalog.css"]').remove());
  expect(await computed(page, "#row", "margin-top")).toBe("0px");
  expect(await computed(page, "#row", "font-weight")).toBe(await page.evaluate(() => {
    const probe = document.createElement("span");
    probe.style.fontWeight = "var(--westron-typography-body-regular-font-weight)";
    document.body.append(probe);
    return getComputedStyle(probe).fontWeight;
  }));
  expect((await page.locator("#row").boundingBox()).height).toBeGreaterThanOrEqual(28);
});

test.describe("under a finger", () => {
  test.use({ hasTouch: true, isMobile: true });
  test("the guides are stroke.regular, a tap presses the row, and a pointer over it draws no hover tint", async ({ page, browserName }) => {
    test.skip(browserName !== "chromium", "Playwright emulates a mobile pointer in Chromium only");
    await mountList(page);
    expect(await computed(page, "#task .westron-list-row__leading", "width", "::before")).toBe("1.5px");
    const box = await page.locator("#inbox").boundingBox();
    await page.touchscreen.tap(box.x + box.width - 4, box.y + box.height / 2);
    expect(await page.evaluate(() => window.presses)).toEqual({ "inbox-action": 1 });
    // The row under the pointer, not held: no hover, which only a pointer that hovers draws.
    await page.locator("#static").hover();
    await page.locator("#off").hover();
    await page.mouse.move(box.x + box.width / 2, box.y + box.height / 2);
    await settle(page);
    expect(await page.locator("#inbox").evaluate((row) => [row.matches(":hover"), matchMedia("(hover: hover)").matches])).toEqual([true, false]);
    expect(await computed(page, "#inbox", "background-color")).toBe("rgba(0, 0, 0, 0)");
    // The target under a finger is 44 px: the row is never lower.
    expect((await page.locator("#static").boundingBox()).height).toBeGreaterThanOrEqual(44);
  });

  test("data-pointer=\"fine\" draws a mouse's sizes and guides under a finger", async ({ page, browserName }) => {
    test.skip(browserName !== "chromium", "Playwright emulates a mobile pointer in Chromium only");
    await mount(
      page,
      `<div data-pointer="fine" style="inline-size: 20em"><div id="row" class="westron-list-row" data-level="1"><span class="westron-list-row__leading">${icon("tray")}</span><span class="westron-list-row__title">Inbox</span></div></div>`,
    );
    expect(await page.evaluate(() => matchMedia("(pointer: coarse)").matches)).toBe(true);
    expect((await computed(page, "#row", "--westron-size-target-minimum")).trim()).toBe("28px");
    expect(await computed(page, "#row .westron-list-row__leading", "width", "::before")).toBe("1px");
    expect((await page.locator("#row").boundingBox()).height).toBeLessThan(44);
  });
});

test("data-list-row-pins-trailing widens a horizontal tree for deep branches and pins the trailing slot and chevron at the visible inline end", async ({ page }) => {
  await mount(
    page,
    `<div id="scroller" style="overflow-x: auto; inline-size: 340px">
       <ul role="list" style="margin: 0; padding: 0" data-disclosure-aligns-leaves data-list-row-pins-trailing>
         <li class="westron-disclosure" data-variant="chevron">
           <div id="shallow" class="westron-list-row" data-level="0">
             <span class="westron-list-row__leading">${icon("briefcase")}</span>
             <button type="button" class="westron-list-row__action">
               <span id="shallow-title" class="westron-list-row__title">Work</span>
               <span id="shallow-count" class="westron-list-row__trailing">9</span>
             </button>
             <button id="shallow-chevron" type="button" class="westron-disclosure__chevron" aria-expanded="true" aria-controls="branch-items" aria-labelledby="shallow-title" data-westron-toggle></button>
           </div>
           <ul id="branch-items" class="westron-disclosure__content" role="list">
             <li id="deep" class="westron-list-row" data-level="6">
               <span class="westron-list-row__leading">${icon("folder")}</span>
               <button type="button" class="westron-list-row__action">
                 <span class="westron-list-row__title">A deeply nested project list with a very long title that overflows</span>
                 <span id="deep-count" class="westron-list-row__trailing">14</span>
               </button>
             </li>
             <li id="deep-disabled" class="westron-list-row" data-level="2">
               <span class="westron-list-row__leading">${icon("folder")}</span>
               <button type="button" class="westron-list-row__action" disabled>
                 <span class="westron-list-row__title">Disabled row with a long scrolling title</span>
                 <span id="deep-disabled-count" class="westron-list-row__trailing">3</span>
               </button>
             </li>
           </ul>
         </li>
       </ul>
     </div>`,
  );
  const measure = () =>
    page.evaluate(() => {
      const scroller = document.getElementById("scroller");
      const box = (id) => document.getElementById(id).getBoundingClientRect();
      const deepTrailingAfter = getComputedStyle(document.getElementById("deep-count"), "::after");
      return {
        clientWidth: scroller.clientWidth,
        scrollWidth: scroller.scrollWidth,
        scrollerRight: scroller.getBoundingClientRect().right,
        shallowWidth: box("shallow").width,
        deepWidth: box("deep").width,
        shallowCountRight: box("shallow-count").right,
        deepCountRight: box("deep-count").right,
        chevronRight: box("shallow-chevron").right,
        deepAfterWidth: parseFloat(deepTrailingAfter.width),
        disabledActionOpacity: parseFloat(getComputedStyle(document.querySelector("#deep-disabled .westron-list-row__action")).opacity),
        disabledCountOpacity: parseFloat(getComputedStyle(document.getElementById("deep-disabled-count")).opacity),
      };
    });
  const atStart = await measure();
  expect(atStart.scrollWidth).toBeGreaterThan(atStart.clientWidth + 100);
  // Every row spans the full scrollable tree width.
  expect(Math.abs(atStart.shallowWidth - atStart.deepWidth)).toBeLessThanOrEqual(1);
  expect(atStart.shallowWidth).toBeGreaterThanOrEqual(atStart.scrollWidth - 1);
  // Trailing counts and chevron stay pinned at the visible inline end, aligned across branches and leaves.
  expect(Math.abs(atStart.chevronRight - (atStart.scrollerRight - 12))).toBeLessThanOrEqual(1);
  expect(Math.abs(atStart.shallowCountRight - atStart.deepCountRight)).toBeLessThanOrEqual(1);
  expect(atStart.shallowCountRight).toBeLessThan(atStart.chevronRight);
  // Leaf row's opaque ::after covers the empty chevron column and trailing padding all the way to the inline end.
  expect(atStart.deepCountRight + atStart.deepAfterWidth).toBeGreaterThanOrEqual(atStart.scrollerRight - 1);
  // Disabled pinned rows keep the sticky cover opaque so scrolling words do not bleed through behind the count.
  expect(atStart.disabledActionOpacity).toBe(1);
  expect(atStart.disabledCountOpacity).toBe(1);
  // Scroll partway horizontally: the pinned chevron and counts remain at the visible inline end.
  await page.evaluate(() => (document.getElementById("scroller").scrollLeft = 80));
  const scrolled = await measure();
  expect(Math.abs(scrolled.chevronRight - (scrolled.scrollerRight - 12))).toBeLessThanOrEqual(1);
  expect(Math.abs(scrolled.shallowCountRight - scrolled.deepCountRight)).toBeLessThanOrEqual(1);
  expect(Math.abs(scrolled.shallowCountRight - atStart.shallowCountRight)).toBeLessThanOrEqual(1);
  // The pinned chevron remains interactive after horizontal scrolling.
  await page.locator("#shallow-chevron").click();
  await expect(page.locator("#shallow-chevron")).toHaveAttribute("aria-expanded", "false");
});

test("data-list-row-pins-trailing supports div/section trees, static rows with subtitles, and sunken surface ground", async ({ page }) => {
  await mount(
    page,
    `<style>*, *::before, *::after { box-sizing: border-box; }</style>
     <aside class="westron-surface" data-variant="sunken" style="overflow-x: auto; inline-size: 340px">
       <div id="div-tree" data-disclosure-aligns-leaves data-list-row-pins-trailing>
         <section id="area">
           <div id="static-row" class="westron-list-row" data-level="0">
             <span class="westron-list-row__leading">${icon("tray")}</span>
             <span id="static-title" class="westron-list-row__title">Inbox</span>
             <span id="static-subtitle" class="westron-list-row__subtitle">Due today</span>
             <span id="static-count" class="westron-list-row__trailing">2</span>
           </div>
           <div id="deep-div" class="westron-list-row" data-level="5">
             <span class="westron-list-row__leading">${icon("folder")}</span>
             <button type="button" class="westron-list-row__action">
               <span class="westron-list-row__title">A deeply nested div-based row with a very long title that overflows</span>
               <span id="deep-div-count" class="westron-list-row__trailing">7</span>
             </button>
           </div>
         </section>
       </div>
     </aside>`,
  );
  const measured = await page.evaluate(() => {
    const aside = document.querySelector("aside");
    const box = (id) => document.getElementById(id).getBoundingClientRect();
    const countRange = document.createRange();
    countRange.selectNodeContents(document.getElementById("static-count"));
    const countText = countRange.getBoundingClientRect();
    return {
      clientWidth: aside.clientWidth,
      scrollWidth: aside.scrollWidth,
      asideRight: aside.getBoundingClientRect().right,
      staticRowWidth: box("static-row").width,
      deepDivWidth: box("deep-div").width,
      title: box("static-title"),
      subtitle: box("static-subtitle"),
      staticCount: box("static-count"),
      staticCountTextMid: countText.top + countText.height / 2,
      deepDivCount: box("deep-div-count"),
      sunkenBg: getComputedStyle(aside).backgroundColor,
      trailingBg: getComputedStyle(document.getElementById("static-count")).backgroundColor,
    };
  });
  expect(measured.scrollWidth).toBeGreaterThan(measured.clientWidth + 80);
  // Div and section containers expand to the widest row so shallow and deep rows share one width.
  expect(Math.abs(measured.staticRowWidth - measured.deepDivWidth)).toBeLessThanOrEqual(1);
  expect(measured.staticRowWidth).toBeGreaterThanOrEqual(measured.scrollWidth - 1);
  // Static row's subtitle stacks directly below the title, aligned with its inline-start, while trailing stays on line 1
  // and its sticky cover spans both lines even under an unlayered border-box reset.
  expect(measured.subtitle.top).toBeGreaterThanOrEqual(measured.title.bottom);
  expect(Math.abs(measured.subtitle.left - measured.title.left)).toBeLessThanOrEqual(1);
  expect(Math.abs(measured.staticCount.top - measured.title.top)).toBeLessThanOrEqual(2);
  expect(measured.staticCount.bottom).toBeGreaterThanOrEqual(measured.subtitle.bottom - 1);
  expect(Math.abs(measured.staticCountTextMid - (measured.title.top + measured.title.height / 2))).toBeLessThanOrEqual(2);
  expect(Math.abs(measured.staticCount.right - measured.deepDivCount.right)).toBeLessThanOrEqual(1);
  // Inside a sunken Surface, the pinned trailing backdrop takes sunken ground rather than canvas.
  expect(measured.trailingBg).toBe(measured.sunkenBg);
});

test("data-list-row-pins-trailing padded containers fit without horizontal overflow and keep symmetrical inline margins", async ({ page }) => {
  await mount(
    page,
    `<div id="scroller" style="overflow-x: auto; inline-size: 340px">
       <div id="tree" style="padding: 24px 8px 16px" data-disclosure-aligns-leaves data-list-row-pins-trailing>
         <div class="westron-disclosure" data-variant="chevron">
           <div id="branch" class="westron-list-row" data-level="0">
             <span class="westron-list-row__leading">${icon("briefcase")}</span>
             <button type="button" class="westron-list-row__action">
               <span id="branch-title" class="westron-list-row__title">Work</span>
               <span id="branch-count" class="westron-list-row__trailing">9</span>
             </button>
             <button id="branch-chevron" type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-controls="branch-items" aria-labelledby="branch-title" data-westron-toggle></button>
           </div>
           <div id="branch-items" class="westron-disclosure__content" hidden>
             <div id="deep" class="westron-list-row" data-level="6">
               <span class="westron-list-row__leading">${icon("folder")}</span>
               <button type="button" class="westron-list-row__action">
                 <span class="westron-list-row__title">A deeply nested project list with a very long title that overflows</span>
                 <span id="deep-count" class="westron-list-row__trailing">14</span>
               </button>
             </div>
           </div>
         </div>
         <div id="leaf" class="westron-list-row" data-level="0">
           <span class="westron-list-row__leading">${icon("house")}</span>
           <button type="button" class="westron-list-row__action">
             <span class="westron-list-row__title">Home</span>
             <span id="leaf-count" class="westron-list-row__trailing">2</span>
           </button>
         </div>
       </div>
     </div>`,
  );
  const measure = () =>
    page.evaluate(() => {
      const scroller = document.getElementById("scroller");
      const scrollerBox = scroller.getBoundingClientRect();
      const box = (id) => document.getElementById(id).getBoundingClientRect();
      const leafAfterWidth = parseFloat(getComputedStyle(document.getElementById("leaf-count"), "::after").width);
      return {
        clientWidth: scroller.clientWidth,
        scrollWidth: scroller.scrollWidth,
        scrollerLeft: scrollerBox.left,
        scrollerRight: scrollerBox.right,
        branch: box("branch"),
        leaf: box("leaf"),
        branchCount: box("branch-count"),
        leafCount: box("leaf-count"),
        chevron: box("branch-chevron"),
        leafAfterWidth,
      };
    });

  // Collapsed: no title overflows, so horizontal padding adds no spurious scroll and both sides keep 8 px margins.
  const collapsed = await measure();
  expect(collapsed.scrollWidth).toBe(collapsed.clientWidth);
  expect(Math.abs(collapsed.branch.left - (collapsed.scrollerLeft + 8))).toBeLessThanOrEqual(1);
  expect(Math.abs(collapsed.branch.right - (collapsed.scrollerRight - 8))).toBeLessThanOrEqual(1);
  expect(Math.abs(collapsed.leaf.right - (collapsed.scrollerRight - 8))).toBeLessThanOrEqual(1);
  expect(Math.abs(collapsed.branchCount.right - collapsed.leafCount.right)).toBeLessThanOrEqual(1);
  expect(Math.abs(collapsed.leafCount.right + collapsed.leafAfterWidth - collapsed.leaf.right)).toBeLessThanOrEqual(1);
  expect(Math.abs(collapsed.chevron.right - (collapsed.branch.right - 12))).toBeLessThanOrEqual(1);

  // Expanded: deep branch widens the tree and keeps the 8 px trailing padding at the end of scroll.
  await page.locator("#branch-chevron").click();
  await expect(page.locator("#branch-chevron")).toHaveAttribute("aria-expanded", "true");
  await settle(page);
  const expanded = await measure();
  expect(expanded.scrollWidth).toBeGreaterThan(expanded.clientWidth + 80);
  expect(Math.abs(expanded.branch.width - (expanded.scrollWidth - 16))).toBeLessThanOrEqual(1);
  expect(Math.abs(expanded.leaf.width - expanded.branch.width)).toBeLessThanOrEqual(1);
  expect(Math.abs(expanded.chevron.right - (expanded.scrollerRight - 12))).toBeLessThanOrEqual(1);
  expect(Math.abs(expanded.branchCount.right - expanded.leafCount.right)).toBeLessThanOrEqual(1);

  await page.evaluate(() => {
    const scroller = document.getElementById("scroller");
    scroller.scrollLeft = scroller.scrollWidth;
  });
  const atEnd = await measure();
  expect(Math.abs(atEnd.branch.right - (atEnd.scrollerRight - 8))).toBeLessThanOrEqual(1);
  expect(Math.abs(atEnd.leaf.right - (atEnd.scrollerRight - 8))).toBeLessThanOrEqual(1);
});

test("data-list-row-pins-trailing covers match every highlight state without a double-gradient seam and transition in lockstep", async ({ page }) => {
  await mount(
    page,
    `<div id="dark-host" data-theme="dark" style="margin: 32px; overflow-x: auto; inline-size: 340px">
       <ul role="list" style="margin: 0; padding: 0" data-disclosure-aligns-leaves data-list-row-pins-trailing>
         <li class="westron-disclosure" data-variant="chevron">
           <div id="pin-trailing" class="westron-list-row" data-level="0">
             <span class="westron-list-row__leading">${icon("briefcase")}</span>
             <button id="pin-trailing-action" type="button" class="westron-list-row__action">
               <span id="pin-trailing-title" class="westron-list-row__title">Projects with a long overflowing title</span>
               <span id="pin-trailing-count" class="westron-list-row__trailing">14</span>
             </button>
             <button id="pin-trailing-chevron" type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-controls="pin-branch-items" aria-labelledby="pin-trailing-title" data-westron-toggle></button>
           </div>
           <ul id="pin-branch-items" class="westron-disclosure__content" role="list" hidden></ul>
         </li>
         <li class="westron-disclosure" data-variant="chevron">
           <div id="pin-chevron-only" class="westron-list-row" data-level="0">
             <span class="westron-list-row__leading">${icon("folder")}</span>
             <button id="pin-chevron-action" type="button" class="westron-list-row__action">
               <span id="pin-chevron-title" class="westron-list-row__title">Notes without a trailing count</span>
             </button>
             <button id="pin-chevron" type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-controls="pin-notes-items" aria-labelledby="pin-chevron-title" data-westron-toggle></button>
           </div>
           <ul id="pin-notes-items" class="westron-disclosure__content" role="list" hidden></ul>
         </li>
         <li id="pin-drop" class="westron-list-row" data-level="0" data-drop-target>
           <span class="westron-list-row__leading">${icon("tray")}</span>
           <span class="westron-list-row__title">Inbox</span>
           <span id="pin-drop-count" class="westron-list-row__trailing">4</span>
         </li>
         <li id="pin-disabled-selected" class="westron-list-row" data-level="0">
           <span class="westron-list-row__leading">${icon("house")}</span>
           <button type="button" class="westron-list-row__action" disabled aria-current="page">
             <span class="westron-list-row__title">Disabled selected</span>
             <span id="pin-disabled-count" class="westron-list-row__trailing">3</span>
           </button>
         </li>
       </ul>
       <div dir="rtl" data-list-row-pins-trailing style="margin-top: 8px">
         <div id="pin-rtl" class="westron-list-row" data-level="0">
           <button type="button" class="westron-list-row__action">
             <span class="westron-list-row__title">RTL</span>
             <span id="pin-rtl-count" class="westron-list-row__trailing">5</span>
           </button>
         </div>
       </div>
     </div>`,
  );
  await page.mouse.move(0, 0);
  await settle(page);
  const probe = (styles, read) =>
    page.evaluate(
      ([styles, read]) => {
        const host = document.getElementById("dark-host");
        const el = document.createElement("div");
        for (const [name, value] of Object.entries(styles)) el.style.setProperty(name, value);
        host.append(el);
        const computed = getComputedStyle(el);
        const result = Array.isArray(read) ? read.map((prop) => computed.getPropertyValue(prop)) : computed.getPropertyValue(read);
        el.remove();
        return result;
      },
      [styles, read],
    );

  const canvasBg = await probe({ "background-color": "var(--westron-color-background-canvas)" }, "background-color");
  const hoverBg = await probe({ "background-color": "var(--westron-color-background-hover)" }, "background-color");
  const selectedBg = await probe({ "background-color": "var(--westron-color-background-selected)" }, "background-color");
  const pressedBg = await probe({ "background-color": "var(--westron-color-background-pressed)" }, "background-color");
  const dropBg = await probe({ "background-color": "var(--westron-color-background-accent-subtle)" }, "background-color");
  const disabledSelectedBg = await probe(
    {
      "background-color":
        "color-mix(in srgb, var(--westron-color-background-selected) calc(var(--westron-opacity-disabled) * 100%), var(--westron-color-background-canvas))",
    },
    "background-color",
  );
  const radiusRow = await probe({ "border-top-right-radius": "var(--westron-radius-row)" }, "border-top-right-radius");
  const fadeMotion = await probe(
    {
      "transition-duration": "var(--westron-motion-fade-duration)",
      "transition-timing-function": "var(--westron-motion-fade-timing-function)",
    },
    ["transition-duration", "transition-timing-function"],
  );
  const pressMotion = await probe(
    {
      "transition-duration": "var(--westron-motion-press-duration)",
      "transition-timing-function": "var(--westron-motion-press-timing-function)",
    },
    ["transition-duration", "transition-timing-function"],
  );
  const ltrMask = await probe({ "mask-image": "linear-gradient(to right, transparent, var(--westron-color-text-primary))" }, "mask-image");
  const rtlMask = await probe({ "mask-image": "linear-gradient(to left, transparent, var(--westron-color-text-primary))" }, "mask-image");

  const readCovers = () =>
    page.evaluate(() => {
      const count = document.getElementById("pin-trailing-count");
      const chevron = document.getElementById("pin-chevron");
      const read = (el, pseudo = null) => {
        const s = getComputedStyle(el, pseudo);
        return {
          bg: s.backgroundColor,
          bgImage: s.backgroundImage,
          maskImage: s.maskImage,
          duration: s.transitionDuration,
          timing: s.transitionTimingFunction,
        };
      };
      const chevronStyle = getComputedStyle(chevron);
      return {
        row: read(document.getElementById("pin-trailing")),
        trailing: read(count),
        before: read(count, "::before"),
        after: read(count, "::after"),
        chevronRow: read(document.getElementById("pin-chevron-only")),
        chevron: {
          ...read(chevron),
          boxShadow: chevronStyle.boxShadow,
          radii: [
            chevronStyle.borderTopLeftRadius,
            chevronStyle.borderBottomLeftRadius,
            chevronStyle.borderTopRightRadius,
            chevronStyle.borderBottomRightRadius,
          ],
          height: chevron.getBoundingClientRect().height,
        },
        dropCount: read(document.getElementById("pin-drop-count")),
        dropBefore: read(document.getElementById("pin-drop-count"), "::before"),
        dropAfter: read(document.getElementById("pin-drop-count"), "::after"),
        disabledCount: read(document.getElementById("pin-disabled-count")),
        disabledBefore: read(document.getElementById("pin-disabled-count"), "::before"),
        disabledAfter: read(document.getElementById("pin-disabled-count"), "::after"),
        rtlBeforeMask: getComputedStyle(document.getElementById("pin-rtl-count"), "::before").maskImage,
      };
    });

  const motionLayers = (value) => value.split(/,(?![^()]*\))/).map((layer) => layer.trim());
  const expectMotion = (part, expected) => {
    expect(new Set(motionLayers(part.duration))).toEqual(new Set([expected[0]]));
    expect(new Set(motionLayers(part.timing))).toEqual(new Set([expected[1]]));
  };

  // Rest: solid fill matching ground, no stacked background-image, alpha mask on ::before, rounded trailing corners on chevron-only.
  const atRest = await readCovers();
  for (const part of [atRest.trailing, atRest.before, atRest.after, atRest.chevron]) {
    expect(part.bg).toBe(canvasBg);
    expect(part.bgImage).toBe("none");
    expectMotion(part, fadeMotion);
  }
  expect(atRest.before.maskImage).toBe(ltrMask);
  expect(atRest.rtlBeforeMask).toBe(rtlMask);
  expect(atRest.chevron.radii).toEqual(["0px", "0px", radiusRow, radiusRow]);
  expect(atRest.dropCount.bg).toBe(dropBg);
  expect(atRest.dropBefore.bg).toBe(dropBg);
  expect(atRest.dropAfter.bg).toBe(dropBg);
  expect(atRest.disabledCount.bg).toBe(disabledSelectedBg);
  expect(atRest.disabledBefore.bg).toBe(disabledSelectedBg);
  expect(atRest.disabledAfter.bg).toBe(disabledSelectedBg);

  // Selected: flipping aria-current starts lockstep fade transitions on the row and all sticky covers.
  await page.evaluate(() => {
    const count = document.getElementById("pin-trailing-count");
    const chevron = document.getElementById("pin-chevron");
    getComputedStyle(document.getElementById("pin-trailing")).backgroundColor;
    getComputedStyle(document.getElementById("pin-trailing-title"), "::before").backgroundColor;
    getComputedStyle(count).backgroundColor;
    getComputedStyle(count, "::before").backgroundColor;
    getComputedStyle(count, "::after").backgroundColor;
    getComputedStyle(document.getElementById("pin-chevron-only")).backgroundColor;
    getComputedStyle(document.getElementById("pin-chevron-title"), "::before").backgroundColor;
    getComputedStyle(chevron).backgroundColor;
    getComputedStyle(chevron).boxShadow;
    document.getElementById("pin-trailing-action").setAttribute("aria-current", "page");
    document.getElementById("pin-chevron-action").setAttribute("aria-current", "page");
  });
  const animations = await page.evaluate(() =>
    document
      .getAnimations()
      .map((a) => `${a.effect.target.id || a.effect.target.className}${a.effect.pseudoElement ?? ""} ${a.transitionProperty}`)
      .sort(),
  );
  expect(animations).toEqual([
    "pin-chevron background-color",
    "pin-chevron box-shadow",
    "pin-chevron-only background-color",
    "pin-chevron-title::before background-color",
    "pin-trailing background-color",
    "pin-trailing-count background-color",
    "pin-trailing-count::after background-color",
    "pin-trailing-count::before background-color",
    "pin-trailing-title::before background-color",
  ]);
  await settle(page);
  const selected = await readCovers();
  for (const part of [selected.row, selected.trailing, selected.before, selected.after, selected.chevronRow, selected.chevron]) {
    expect(part.bg).toBe(selectedBg);
    expect(part.bgImage).toBe("none");
  }
  const expectedSelectedShadow = await probe(
    {
      "box-shadow":
        "var(--westron-space-150) 0 0 0 var(--westron-color-background-selected), calc(-1 * var(--westron-space-100)) 0 0 0 var(--westron-color-background-selected)",
    },
    "box-shadow",
  );
  expect(selected.chevron.boxShadow).toBe(expectedSelectedShadow);

  await page.evaluate(() => {
    document.getElementById("pin-trailing-action").removeAttribute("aria-current");
    document.getElementById("pin-chevron-action").removeAttribute("aria-current");
  });
  await settle(page);

  // Hover & pressed: covers match hover/pressed tokens and switch to pressMotion.
  await page.locator("#pin-trailing-title").hover({ position: { x: 20, y: 8 } });
  await settle(page);
  const hovered = await readCovers();
  for (const part of [hovered.row, hovered.trailing, hovered.before, hovered.after]) {
    expect(part.bg).toBe(hoverBg);
    expect(part.bgImage).toBe("none");
  }

  await page.mouse.down();
  await settle(page);
  const pressed = await readCovers();
  for (const part of [pressed.row, pressed.trailing, pressed.before, pressed.after]) {
    expect(part.bg).toBe(pressedBg);
    expectMotion(part, pressMotion);
  }
  await page.mouse.up();
  await page.mouse.move(0, 0);
  await settle(page);

  // Branch-without-trailing hover/pressed and keyboard focus ring radius.
  await page.locator("#pin-chevron-title").hover({ position: { x: 20, y: 8 } });
  await settle(page);
  expect((await readCovers()).chevron.bg).toBe(hoverBg);
  await page.mouse.down();
  await settle(page);
  const pressedChevron = (await readCovers()).chevron;
  expect(pressedChevron.bg).toBe(pressedBg);
  expectMotion(pressedChevron, pressMotion);
  await page.mouse.up();
  await page.mouse.move(0, 0);
  await settle(page);

  await page.evaluate(() => document.getElementById("pin-chevron").setAttribute("data-westron-state", "focus"));
  const focused = await readCovers();
  expect(parseFloat(focused.chevron.radii[0])).toBeGreaterThanOrEqual(focused.chevron.height / 2);
});

test("data-list-row-animates-from-field animates words, departing capsule and trailing/chevron, and respects false override and reduced motion", async ({ page }) => {
  await mount(
    page,
    `<ul role="list" style="margin: 0; padding: 0; inline-size: 20em" data-list-row-animates-from-field>
       <li id="row" class="westron-list-row" data-level="1">
         <span id="leading" class="westron-list-row__leading"><span class="westron-icon" data-glyph="folder" aria-hidden="true"></span></span>
         <button type="button" class="westron-list-row__action">
           <span id="title" class="westron-list-row__title">Groceries</span>
           <span id="subtitle" class="westron-list-row__subtitle">4 items</span>
           <span id="trailing" class="westron-list-row__trailing">4</span>
         </button>
         <button id="chevron" type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-label="Groceries"></button>
       </li>
       <li id="off-row" class="westron-list-row" data-list-row-animates-from-field="false">
         <span class="westron-list-row__leading"><span class="westron-icon" data-glyph="folder" aria-hidden="true"></span></span>
         <button type="button" class="westron-list-row__action">
           <span id="off-title" class="westron-list-row__title">Off</span>
           <span id="off-trailing" class="westron-list-row__trailing">1</span>
         </button>
       </li>
     </ul>
     <ul role="list" style="margin: 0; padding: 0; inline-size: 20em">
       <li id="resting-row" class="westron-list-row">
         <button type="button" class="westron-list-row__action">
           <span id="resting-title" class="westron-list-row__title">Resting</span>
           <span id="resting-trailing" class="westron-list-row__trailing">2</span>
         </button>
       </li>
     </ul>`,
  );

  expect(await computed(page, "#leading", "animation-name")).toBe("none");
  expect(await computed(page, "#title", "animation-name")).toBe("westron-list-row-words-from-field");
  expect(await computed(page, "#subtitle", "animation-name")).toBe("westron-list-row-words-from-field");
  expect(await computed(page, "#trailing", "animation-name")).toBe("westron-list-row-trailing-from-field");
  expect(await computed(page, "#chevron", "animation-name")).toBe("westron-list-row-trailing-from-field");
  expect(await computed(page, "#row", "animation-name", "::before")).toBe("westron-list-row-departing-field");
  expect(await computed(page, "#row", "z-index", "::before")).toBe("-1");
  expect(await computed(page, "#row", "pointer-events", "::before")).toBe("none");
  const controlM = parseFloat(
    await page.evaluate(() => {
      const probe = document.createElement("div");
      probe.style.blockSize = "var(--westron-size-control-m)";
      document.body.append(probe);
      const h = probe.getBoundingClientRect().height;
      probe.remove();
      return String(h);
    }),
  );
  expect(parseFloat(await computed(page, "#row", "height", "::before"))).toBeGreaterThanOrEqual(controlM - 0.5);

  expect(await computed(page, "#off-title", "animation-name")).toBe("none");
  expect(await computed(page, "#off-trailing", "animation-name")).toBe("none");
  expect(await computed(page, "#off-row", "content", "::before")).toBe("none");
  expect(await computed(page, "#resting-title", "animation-name")).toBe("none");
  expect(await computed(page, "#resting-trailing", "animation-name")).toBe("none");

  await page.emulateMedia({ reducedMotion: "reduce" });
  expect(await computed(page, "#title", "animation-name")).toBe("none");
  expect(await computed(page, "#subtitle", "animation-name")).toBe("none");
  expect(await computed(page, "#trailing", "animation-name")).toBe("westron-list-row-trailing-from-field");
  expect(await computed(page, "#chevron", "animation-name")).toBe("westron-list-row-trailing-from-field");
  expect(await computed(page, "#row", "animation-name", "::before")).toBe("westron-list-row-departing-field");
  const fadeTiming = await page.evaluate(() => {
    const probe = document.createElement("div");
    probe.style.transitionDuration = "var(--westron-motion-fade-duration)";
    probe.style.transitionTimingFunction = "var(--westron-motion-fade-timing-function)";
    document.body.append(probe);
    const s = getComputedStyle(probe);
    const out = [s.transitionDuration, s.transitionTimingFunction];
    probe.remove();
    return out;
  });
  expect(await computed(page, "#row", "animation-duration", "::before")).toBe(fadeTiming[0]);
  expect(await computed(page, "#row", "animation-timing-function", "::before")).toBe(fadeTiming[1]);
});

test("data-list-row-navigation uses body.medium at rest, keeps body.strong when selected, respects false opt-out, and adds space.100 padding under coarse pointers", async ({ page }) => {
  await mount(
    page,
    `<div data-pointer="fine">
       <ul role="list" style="margin: 0; padding: 0; inline-size: 20em" data-list-row-navigation>
         <li id="nav-rest" class="westron-list-row"><button type="button" class="westron-list-row__action"><span id="nav-rest-title" class="westron-list-row__title">Inbox</span></button></li>
         <li id="nav-selected" class="westron-list-row"><button type="button" class="westron-list-row__action" aria-current="page"><span id="nav-selected-title" class="westron-list-row__title">Today</span></button></li>
         <li id="nav-custom" class="westron-list-row"><button type="button" class="westron-list-row__action"><span id="nav-custom-title" class="westron-list-row__title westron-text" data-role="callout.regular">Nested</span></button></li>
         <li id="nav-off" class="westron-list-row" data-list-row-navigation="false"><button type="button" class="westron-list-row__action"><span id="nav-off-title" class="westron-list-row__title">Compact</span></button></li>
       </ul>
     </div>
     <div data-pointer="coarse">
       <ul role="list" style="margin: 0; padding: 0; inline-size: 20em" data-list-row-navigation>
         <li id="nav-coarse" class="westron-list-row"><button type="button" class="westron-list-row__action"><span id="nav-coarse-title" class="westron-list-row__title">Projects</span></button></li>
         <li id="nav-coarse-off" class="westron-list-row" data-list-row-navigation="false"><button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Task</span></button></li>
       </ul>
     </div>`,
  );

  expect(await computed(page, "#nav-rest-title", "font-weight")).toBe("500");
  expect(await computed(page, "#nav-selected-title", "font-weight")).toBe("600");
  expect(await computed(page, "#nav-custom-title", "font-weight")).toBe("400");
  expect(await computed(page, "#nav-off-title", "font-weight")).toBe("400");
  expect(await computed(page, "#nav-coarse-title", "font-weight")).toBe("500");

  // Fine pointer keeps space.75 (6px, or centred in 28px minHeight = 3px -> max 6px); coarse navigation uses space.75 + space.100 (14px).
  expect(parseFloat(await computed(page, "#nav-rest", "padding-top"))).toBeCloseTo(6, 1);
  expect(parseFloat(await computed(page, "#nav-coarse", "padding-top"))).toBeCloseTo(14, 1);
  expect(parseFloat(await computed(page, "#nav-coarse", "padding-bottom"))).toBeCloseTo(14, 1);
  expect(parseFloat(await computed(page, "#nav-coarse-off", "padding-top"))).toBeLessThan(14);
});

test("data-list-row-animates-insertion fades newly inserted rows on motion.enter, respects false override, and switches to motion.fade under reduced motion", async ({ page }) => {
  await mount(
    page,
    `<ul role="list" style="margin: 0; padding: 0; inline-size: 20em" data-list-row-animates-insertion>
       <li id="inserted-ancestor" class="westron-list-row">
         <button type="button" class="westron-list-row__action"><span class="westron-list-row__title">New list</span></button>
       </li>
       <li id="inserted-off" class="westron-list-row" data-list-row-animates-insertion="false">
         <button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Opted out</span></button>
       </li>
     </ul>
     <ul role="list" style="margin: 0; padding: 0; inline-size: 20em">
       <li id="inserted-self" class="westron-list-row" data-list-row-animates-insertion>
         <button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Direct</span></button>
       </li>
       <li id="inserted-resting" class="westron-list-row">
         <button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Resting</span></button>
       </li>
     </ul>`,
  );

  const motionTokens = (motion) =>
    page.evaluate((motion) => {
      const probe = document.createElement("div");
      probe.style.transitionDuration = `var(--westron-motion-${motion}-duration)`;
      probe.style.transitionTimingFunction = `var(--westron-motion-${motion}-timing-function)`;
      probe.style.transitionDelay = `var(--westron-motion-${motion}-delay)`;
      document.body.append(probe);
      const s = getComputedStyle(probe);
      const out = [s.transitionDuration, s.transitionTimingFunction, s.transitionDelay];
      probe.remove();
      return out;
    }, motion);

  const enterTiming = await motionTokens("enter");
  for (const id of ["#inserted-ancestor", "#inserted-self"]) {
    expect(await computed(page, id, "animation-name")).toBe("westron-list-row-insert");
    expect(await computed(page, id, "animation-duration")).toBe(enterTiming[0]);
    expect(await computed(page, id, "animation-timing-function")).toBe(enterTiming[1]);
    expect(await computed(page, id, "animation-delay")).toBe(enterTiming[2]);
    expect(await computed(page, id, "animation-fill-mode")).toBe("both");
  }
  expect(await computed(page, "#inserted-off", "animation-name")).toBe("none");
  expect(await computed(page, "#inserted-resting", "animation-name")).toBe("none");

  await page.emulateMedia({ reducedMotion: "reduce" });
  const fadeTiming = await motionTokens("fade");
  for (const id of ["#inserted-ancestor", "#inserted-self"]) {
    expect(await computed(page, id, "animation-name")).toBe("westron-list-row-insert");
    expect(await computed(page, id, "animation-duration")).toBe(fadeTiming[0]);
    expect(await computed(page, id, "animation-timing-function")).toBe(fadeTiming[1]);
    expect(await computed(page, id, "animation-delay")).toBe(fadeTiming[2]);
  }
  expect(await computed(page, "#inserted-off", "animation-name")).toBe("none");
  expect(await computed(page, "#inserted-resting", "animation-name")).toBe("none");
});
