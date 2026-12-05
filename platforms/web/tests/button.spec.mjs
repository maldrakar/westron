// Button on the web: computed styles held to the contract's tokens in every cell of every catalog page, in the four
// themes by data-theme and by preference; the keyboard, the pointer, the focus ring, disabled, and the loading refusal
// of westron.js (spec/components/button/button.spec.yaml, platforms.web).
import { test, expect } from "@playwright/test";
import { measureButtons, pages, themedSections, themes } from "./support.mjs";

const buttonPages = pages.filter((page) => page.component === "button");

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

test.describe("computed styles by data-theme", () => {
  for (const sheet of buttonPages) {
    test(sheet.sheet, async ({ page }) => {
      await open(page, sheet.path);
      const problems = await page.evaluate(measureButtons, {
        cells: sheet.cells,
        sections: themedSections,
        checkMotion: true,
        reducedMotion: false,
      });
      expect(problems).toEqual([]);
    });
  }
});

test.describe("computed styles by preference", () => {
  const preferences = {
    light: { colorScheme: "light", contrast: "no-preference" },
    dark: { colorScheme: "dark", contrast: "no-preference" },
    "light-hc": { colorScheme: "light", contrast: "more" },
    "dark-hc": { colorScheme: "dark", contrast: "more" },
  };
  const sheets = buttonPages.filter((page) =>
    [
      "size-m_role-default_iconOnly-false",
      "size-m_role-destructive_iconOnly-false_floating-true",
      "label-without-icon_size-s_role-default_iconOnly-false",
    ].includes(page.sheet),
  );
  for (const sheet of sheets) {
    for (const theme of themes) {
      test(`${sheet.sheet} in ${theme}`, async ({ page }) => {
        await page.emulateMedia(preferences[theme]);
        await open(page, sheet.path);
        // The first section, its data-theme taken away, follows the preferences; with no transition from its theme.
        await page.addStyleTag({ content: ".westron-button { transition: none !important; }" });
        await page.evaluate(() => {
          document.querySelectorAll("[data-theme]").forEach((element, index) => {
            if (index === 0) element.removeAttribute("data-theme");
            else element.remove();
          });
        });
        const problems = await page.evaluate(measureButtons, {
          cells: sheet.cells,
          sections: [{ selector: "section.catalog-sheet", theme }],
          checkMotion: false,
          reducedMotion: false,
        });
        expect(problems).toEqual([]);
      });
    }
  }
});

test("reduced motion drops the press scale and stops the spinner", async ({ page }) => {
  await page.emulateMedia({ reducedMotion: "reduce" });
  await open(page, "catalog/button/size-m_role-default_iconOnly-false.html");
  const sheet = buttonPages.find((page) => page.sheet === "size-m_role-default_iconOnly-false");
  const problems = await page.evaluate(measureButtons, {
    cells: sheet.cells,
    sections: themedSections.slice(0, 1),
    checkMotion: true,
    reducedMotion: true,
  });
  expect(problems).toEqual([]);
  const animation = await page
    .locator('section[data-theme="light"] td[data-row="loading"] .westron-button__icon')
    .first()
    .evaluate((slot) => getComputedStyle(slot, "::after").animationName);
  expect(animation).toBe("none");
});

// A page of its own for the behaviour, with westron's stylesheet and script, on the catalog's server.
const fixture = `
  <main>
    <form id="form" action="about:blank">
      <input id="field" name="field" aria-label="Field">
      <button id="save" type="submit" class="westron-button" data-variant="primary">
        <span class="westron-button__icon"><span class="westron-icon" data-glyph="check" aria-hidden="true"></span></span>
        <span class="westron-button__label">Save</span>
      </button>
      <button id="other" type="button" class="westron-button" data-variant="secondary"><span class="westron-button__label">Other</span></button>
      <button id="off" type="button" class="westron-button" data-variant="secondary" disabled><span class="westron-button__label">Off</span></button>
      <button id="last" type="button" class="westron-button" data-variant="tertiary"><span class="westron-button__label">Last</span></button>
    </form>
  </main>`;

async function behaviour(page) {
  await open(page, "catalog/index.html");
  await page.evaluate((html) => {
    document.body.innerHTML = html;
    window.clicks = {};
    window.submits = 0;
    for (const button of document.querySelectorAll("button")) {
      window.clicks[button.id] = 0;
      button.addEventListener("click", () => window.clicks[button.id]++);
    }
    document.getElementById("form").addEventListener("submit", (event) => {
      event.preventDefault();
      window.submits++;
    });
  }, fixture);
}

const token = (page, selector, property, path) =>
  page.locator(selector).evaluate(
    (element, [property, name]) => {
      const probe = document.createElement("div");
      probe.style.setProperty(property, `var(${name})`);
      element.parentElement.append(probe);
      const value = getComputedStyle(probe).getPropertyValue(property);
      probe.remove();
      return value;
    },
    [property, `--westron-${path.replaceAll(".", "-")}`],
  );
const computed = (page, selector, property) =>
  page.locator(selector).evaluate((element, property) => getComputedStyle(element).getPropertyValue(property), property);

test("the keyboard reaches and activates a button, with westron's focus ring; disabled is skipped", async ({ page, browserName }) => {
  await behaviour(page);
  await page.locator("#field").focus();
  // WebKit moves Tab only between text fields unless "Press Tab to highlight each item" is on; Alt+Tab always does.
  const tab = browserName === "webkit" ? "Alt+Tab" : "Tab";
  await page.keyboard.press(tab);
  await expect(page.locator("#save")).toBeFocused();
  expect(await computed(page, "#save", "outline-style")).toBe("solid");
  expect(await computed(page, "#save", "outline-color")).toBe(await token(page, "#save", "outline-color", "color.border.focus"));
  expect(await computed(page, "#save", "outline-width")).toBe("2px");
  await page.keyboard.press(tab);
  await expect(page.locator("#other")).toBeFocused();
  await page.keyboard.press("Space");
  await page.keyboard.press("Enter");
  expect(await page.evaluate(() => window.clicks.other)).toBe(2);
  await page.keyboard.press(tab);
  await expect(page.locator("#last")).toBeFocused();
});

test("a click draws no focus ring, and hover and press tint the fill and scale it", async ({ page }) => {
  await behaviour(page);
  await page.locator("#other").hover();
  await expect.poll(() => computed(page, "#other", "background-color")).toBe(
    await token(page, "#other", "background-color", "color.background.muted-hover"),
  );
  await page.mouse.down();
  await expect.poll(() => computed(page, "#other", "background-color")).toBe(
    await token(page, "#other", "background-color", "color.background.muted-pressed"),
  );
  await expect.poll(() => computed(page, "#other", "transform")).toBe("matrix(0.98, 0, 0, 0.98, 0, 0)");
  await page.mouse.up();
  expect(await page.evaluate(() => window.clicks.other)).toBe(1);
  expect(await computed(page, "#other", "outline-style")).toBe("none");
});

test("disabled takes no click, no hover tint, and dims", async ({ page }) => {
  await behaviour(page);
  await page.locator("#off").click({ force: true });
  expect(await page.evaluate(() => window.clicks.off)).toBe(0);
  await page.locator("#off").hover({ force: true });
  await page.waitForTimeout(300);
  expect(await computed(page, "#off", "background-color")).toBe(
    await token(page, "#off", "background-color", "color.background.muted"),
  );
  expect(await computed(page, "#off", "opacity")).toBe("0.4");
});

test("loading refuses the pointer, Space, Return and implicit submission, and keeps its fill", async ({ page }) => {
  await behaviour(page);
  await page.locator("#save").evaluate((button) => button.setAttribute("aria-busy", "true"));
  await page.locator("#save").click();
  await page.locator("#save").focus();
  await page.keyboard.press("Space");
  await page.keyboard.press("Enter");
  await page.locator("#field").focus();
  await page.keyboard.press("Enter");
  expect(await page.evaluate(() => [window.clicks.save, window.submits])).toEqual([0, 0]);
  await page.locator("#save").hover();
  await page.mouse.down();
  await page.waitForTimeout(300);
  expect(await computed(page, "#save", "background-color")).toBe(
    await token(page, "#save", "background-color", "color.background.accent"),
  );
  expect(await computed(page, "#save", "transform")).toBe("none");
  await page.mouse.up();
  // Taken out of loading, the same button takes presses again.
  await page.locator("#save").evaluate((button) => button.removeAttribute("aria-busy"));
  await page.locator("#save").click();
  expect(await page.evaluate(() => [window.clicks.save, window.submits])).toEqual([1, 1]);
});

// A page of westron's stylesheet with the given buttons alone.
async function mount(page, html) {
  await open(page, "catalog/index.html");
  await page.evaluate((html) => {
    document.body.innerHTML = `<main>${html}</main>`;
  }, html);
}

const styles = (page, selector, properties) =>
  page.locator(selector).evaluate(
    (element, properties) => properties.map((name) => `${name}: ${getComputedStyle(element).getPropertyValue(name)}`),
    properties,
  );
const drawn = ["background-color", "box-shadow", "color", "padding-left", "min-height", "border-top-left-radius", "inline-size", "block-size"];
const icon = '<span class="westron-button__icon"><span class="westron-icon" data-glyph="check" aria-hidden="true"></span></span>';

test("a button with no data-variant draws only westron.base, its reset and its focus ring, and an icon with no data-glyph nothing", async ({ page }) => {
  await mount(
    page,
    `<button id="plain" type="button" class="westron-button" data-size="l" data-floating aria-busy="true">${icon}<span class="westron-button__label">Plain</span></button>
     <span id="bare" class="westron-icon"></span>`,
  );
  const button = await page.locator("#plain").evaluate((button) => {
    const style = getComputedStyle(button);
    return {
      display: style.display,
      padding: [style.paddingTop, style.paddingLeft],
      radius: style.borderTopLeftRadius,
      shadow: style.boxShadow,
      background: style.backgroundColor,
      minHeight: style.minHeight,
      spinner: getComputedStyle(button.querySelector(".westron-button__icon"), "::after").content,
      glyph: getComputedStyle(button.querySelector(".westron-icon")).visibility,
    };
  });
  expect(button).toEqual({
    display: "inline-block",
    padding: ["0px", "0px"],
    radius: "0px",
    shadow: "none",
    background: "rgba(0, 0, 0, 0)",
    minHeight: "0px",
    spinner: "none",
    glyph: "visible",
  });
  expect(await computed(page, "#bare", "background-color")).toBe("rgba(0, 0, 0, 0)");
  expect(await computed(page, "#bare", "mask-image")).toBe("none");
});

test("what the constraints forbid draws the button that does not float, and false written out is the default", async ({ page }) => {
  const pairs = [
    ['data-variant="tertiary" data-floating', 'data-variant="tertiary"'],
    ['data-variant="secondary" data-role="destructive" data-floating', 'data-variant="secondary" data-role="destructive"'],
    ['data-variant="primary" data-floating="false"', 'data-variant="primary"'],
    ['data-variant="secondary" data-floating="false"', 'data-variant="secondary"'],
    ['data-variant="primary" data-icon-only="false"', 'data-variant="primary"'],
  ];
  await mount(
    page,
    pairs
      .flatMap(([a, b], index) => [
        `<button id="a${index}" type="button" class="westron-button" ${a}>${icon}<span class="westron-button__label">Same</span></button>`,
        `<button id="b${index}" type="button" class="westron-button" ${b}>${icon}<span class="westron-button__label">Same</span></button>`,
      ])
      .join(""),
  );
  for (const index of pairs.keys()) {
    expect(await styles(page, `#a${index}`, drawn), pairs[index][0]).toEqual(await styles(page, `#b${index}`, drawn));
  }
  // And the floating ones do float, so the comparison can tell.
  await page.evaluate(() => document.querySelector("#b0").setAttribute("data-variant", "primary"));
  await page.evaluate(() => document.querySelector("#a2").setAttribute("data-floating", ""));
  expect(await computed(page, "#a2", "box-shadow")).not.toBe(await computed(page, "#b2", "box-shadow"));
});

test("a wrapped label grows the button by its lines alone, the icon on its first line", async ({ page }) => {
  await mount(
    page,
    `<div style="inline-size: 9em">
       <button id="wrapped" type="button" class="westron-button" data-variant="primary">${icon}<span class="westron-button__label">Save every change of this long list</span></button>
       <button id="spinning" type="button" class="westron-button" data-variant="secondary" aria-busy="true"><span class="westron-button__label">Save every change of this long list</span></button>
     </div>`,
  );
  for (const id of ["wrapped", "spinning"]) {
    const sizes = await page.locator(`#${id}`).evaluate((button) => {
      const label = button.querySelector(".westron-button__label");
      const lineHeight = parseFloat(getComputedStyle(label).lineHeight);
      const labelBox = label.getBoundingClientRect();
      const slot = button.querySelector(".westron-button__icon");
      const glyph = slot ? slot.firstElementChild.getBoundingClientRect() : null;
      return {
        button: button.getBoundingClientRect().height,
        label: labelBox.height,
        lines: Math.round(labelBox.height / lineHeight),
        lineHeight,
        glyphBottom: glyph ? glyph.bottom - labelBox.top : null,
      };
    });
    expect(sizes.lines, id).toBeGreaterThan(2);
    expect(Math.abs(sizes.button - sizes.label), id).toBeLessThanOrEqual(1);
    if (sizes.glyphBottom !== null) {
      expect(sizes.glyphBottom, id).toBeGreaterThan(0);
      expect(sizes.glyphBottom, id).toBeLessThanOrEqual(sizes.lineHeight);
    }
  }
  // With no icon the spinner sits at the label's vertical middle, as Apple's does. A pseudo-element has no box, so its
  // rows are the ones that change in a picture of the button when it is hidden; the frame is the same in both pictures.
  const spinning = page.locator("#spinning");
  const pictures = [];
  for (const visibility of ["visible", "hidden"]) {
    await page.addStyleTag({ content: `#spinning::before { visibility: ${visibility} !important; }` });
    pictures.push((await spinning.screenshot({ animations: "disabled" })).toString("base64"));
  }
  const middles = await spinning.evaluate(async (button, pictures) => {
    const pixels = [];
    let width = 0;
    let height = 0;
    for (const data of pictures) {
      const image = new Image();
      image.src = `data:image/png;base64,${data}`;
      await image.decode();
      width = image.naturalWidth;
      height = image.naturalHeight;
      const canvas = document.createElement("canvas");
      canvas.width = width;
      canvas.height = height;
      const context = canvas.getContext("2d");
      context.drawImage(image, 0, 0);
      pixels.push(context.getImageData(0, 0, width, height).data);
    }
    const rows = [];
    for (let y = 0; y < height; y++) {
      for (let x = 0; x < width; x++) {
        const at = (y * width + x) * 4;
        if ([0, 1, 2, 3].some((channel) => pixels[0][at + channel] !== pixels[1][at + channel])) {
          rows.push(y);
          break;
        }
      }
    }
    const box = button.getBoundingClientRect();
    const label = button.querySelector(".westron-button__label").getBoundingClientRect();
    const scale = height / box.height;
    return {
      spinner: rows.length ? (rows[0] + rows[rows.length - 1] + 1) / 2 / scale : null,
      label: (label.top + label.bottom) / 2 - box.top,
    };
  }, pictures);
  expect(middles.spinner, "the spinner draws").not.toBeNull();
  expect(Math.abs(middles.spinner - middles.label), JSON.stringify(middles)).toBeLessThanOrEqual(1);
});

test("forced colors keep every button's edge in the same box, the glyph and the spinner in the button's text color", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  const html = `
    <div style="inline-size: 9em"><button id="long" type="button" class="westron-button" data-variant="secondary">${icon}<span class="westron-button__label">Save every change of this long list</span></button></div>
    <button id="text" type="button" class="westron-button" data-variant="tertiary"><span class="westron-button__label">Text</span></button>
    <button id="glyph" type="button" class="westron-button" data-variant="primary">${icon}<span class="westron-button__label">Glyph</span></button>
    <button id="round" type="button" class="westron-button" data-variant="secondary" data-icon-only>${icon}<span class="westron-button__label">Round</span></button>
    <button id="small" type="button" class="westron-button" data-variant="secondary" data-size="s" data-icon-only>${icon}<span class="westron-button__label">Small</span></button>
    <button id="dim" type="button" class="westron-button" data-variant="primary" disabled>${icon}<span class="westron-button__label">Dim</span></button>
    <button id="busy" type="button" class="westron-button" data-variant="primary" aria-busy="true">${icon}<span class="westron-button__label">Busy</span></button>
    <button id="bare" type="button" class="westron-button" data-variant="secondary" aria-busy="true"><span class="westron-button__label">Bare</span></button>
    <button id="dimbusy" type="button" class="westron-button" data-variant="secondary" aria-busy="true" disabled><span class="westron-button__label">Dim busy</span></button>
    <span id="buttontext" style="forced-color-adjust: none; color: ButtonText"></span>
    <span id="graytext" style="forced-color-adjust: none; color: GrayText"></span>`;
  const ids = ["long", "text", "glyph", "round", "small", "dim", "busy", "bare"];
  const boxes = (page) =>
    page.evaluate((ids) => ids.map((id) => {
      const box = document.getElementById(id).getBoundingClientRect();
      return `${id} ${box.width}×${box.height}`;
    }), ids);
  // How much taller than its minimum height a button's content makes it.
  const grown = (id) =>
    page.locator(`#${id}`).evaluate((button) => button.getBoundingClientRect().height - parseFloat(getComputedStyle(button).minHeight));
  await mount(page, html);
  // At the default root font size, and at 48 px, where the content makes even an icon-only button taller.
  for (const rootSize of ["", "48px"]) {
    await page.emulateMedia({ forcedColors: "none" });
    await page.evaluate((size) => (document.documentElement.style.fontSize = size), rootSize);
    const normal = await boxes(page);
    await page.emulateMedia({ forcedColors: "active" });
    expect(await boxes(page), rootSize || "the default root font size").toEqual(normal);
    expect(await grown("long")).toBeGreaterThan(2);
    if (rootSize) for (const id of ["round", "small"]) expect(await grown(id), id).toBeGreaterThan(0);
  }
  await page.evaluate(() => (document.documentElement.style.fontSize = ""));
  expect(await computed(page, "#text", "border-top-style")).toBe("solid");
  expect(await computed(page, "#text", "border-top-width")).toBe("1px");
  const buttonText = await computed(page, "#buttontext", "color");
  const grayText = await computed(page, "#graytext", "color");
  expect(buttonText).not.toBe(grayText);
  const paint = (selector, pseudo) =>
    page.locator(selector).evaluate((element, pseudo) => getComputedStyle(element, pseudo).backgroundColor, pseudo);
  expect(await paint("#glyph .westron-icon")).toBe(buttonText);
  expect(await paint("#dim .westron-icon")).toBe(grayText);
  expect(await paint("#busy .westron-button__icon", "::after")).toBe(buttonText);
  expect(await paint("#bare", "::before")).toBe(buttonText);
  expect(await paint("#dimbusy", "::before")).toBe(grayText);
});

test.describe("under a finger", () => {
  test.use({ hasTouch: true, isMobile: true });
  test("a tap just inside a button's edge runs that button, with a neighbour 4 px away", async ({ page, browserName }) => {
    test.skip(browserName !== "chromium", "Playwright emulates a mobile pointer in Chromium only");
    await mount(
      page,
      `<div style="display: flex; gap: 4px; padding: 20px">
         <button id="left" type="button" class="westron-button" data-variant="secondary" data-size="s"><span class="westron-button__label">Left</span></button>
         <button id="right" type="button" class="westron-button" data-variant="secondary" data-size="s"><span class="westron-button__label">Right</span></button>
       </div>`,
    );
    await page.evaluate(() => {
      window.clicks = { left: 0, right: 0 };
      for (const id of ["left", "right"]) document.getElementById(id).addEventListener("click", () => window.clicks[id]++);
    });
    const left = await page.locator("#left").boundingBox();
    const right = await page.locator("#right").boundingBox();
    // Under a coarse pointer the button is its drawn area, at iOS's height for s.
    expect(left.height).toBe(28);
    expect(Math.round(right.x - (left.x + left.width))).toBe(4);
    const middle = left.y + left.height / 2;
    await page.touchscreen.tap(left.x + left.width - 1, middle);
    expect(await page.evaluate(() => window.clicks)).toEqual({ left: 1, right: 0 });
    await page.touchscreen.tap(right.x + 1, middle);
    expect(await page.evaluate(() => window.clicks)).toEqual({ left: 1, right: 1 });
    await page.touchscreen.tap(left.x + left.width / 2, left.y + 1);
    await page.touchscreen.tap(right.x + right.width / 2, right.y + right.height - 1);
    expect(await page.evaluate(() => window.clicks)).toEqual({ left: 2, right: 2 });
  });
});
