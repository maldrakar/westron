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

test("forced colors keep every button's edge", async ({ page, browserName }) => {
  test.skip(browserName !== "chromium", "Playwright emulates forced colors in Chromium only");
  await page.emulateMedia({ forcedColors: "active" });
  await behaviour(page);
  expect(await computed(page, "#last", "border-top-style")).toBe("solid");
  expect(await computed(page, "#last", "border-top-width")).toBe("1px");
});

test.describe("under a finger", () => {
  test.use({ hasTouch: true, isMobile: true });
  test("the hit area reaches size.target.minimum around a smaller button", async ({ page, browserName }) => {
    test.skip(browserName !== "chromium", "Playwright emulates a mobile pointer in Chromium only");
    await behaviour(page);
    await page.locator("#other").evaluate((button) => button.setAttribute("data-size", "s"));
    const sizes = await page.locator("#other").evaluate((button) => {
      const area = getComputedStyle(button, "::after");
      return { height: button.offsetHeight, top: parseFloat(area.top), bottom: parseFloat(area.bottom) };
    });
    expect(sizes.height).toBe(28);
    expect(sizes.height - sizes.top - sizes.bottom).toBe(44);
  });
});
