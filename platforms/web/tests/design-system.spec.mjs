// The Design System artifact (platforms/web/design-system/README.md): each preview rendered as the artifact's page
// frames it, from the tree alone: the tokens.css the page compiles from tokens.json (unlayered, the first theme on
// :root), then components/bundle.css and components/bundle.js, and data-theme on <html>. Every token the page
// declares must compute as westron's own declaration does, so the page's copy changes nothing; the previews draw
// with no error, their fonts load, and a screenshot of each in each theme goes to .build/design-system/.
import { test, expect } from "@playwright/test";
import { existsSync, mkdirSync, readdirSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const project = fileURLToPath(new URL("../design-system/project/", import.meta.url));
const tokens = JSON.parse(readFileSync(project + "tokens.json", "utf8"));
const themes = tokens.color.themes.map((theme) => theme.id);
// Every preview in the tree, so that the next component's is rendered in the four themes with no edit here; the
// cover's viewport is its marker's 288 px row.
const previews = readdirSync(project + "components", { withFileTypes: true })
  .filter((entry) => entry.isDirectory() && existsSync(`${project}components/${entry.name}/preview.html`))
  .map((entry) => entry.name)
  .sort()
  .map((name) => ({
    name,
    viewport: name === "Cover" ? { width: 960, height: 288 } : { width: 1000, height: 800 },
  }));
const out = fileURLToPath(new URL("../.build/design-system/", import.meta.url));

/** tokens.css as the page compiles it (the type's format, "tokens.css as compiled"), for a frame `depth` folders down. */
function tokensCSS(depth) {
  const up = "../".repeat(depth);
  const first = themes[0];
  const value = (token, theme) => (typeof token.value === "string" ? token.value : token.value[theme] ?? token.value[first]);
  const themed = [...tokens.color.tokens, ...(tokens.shadow?.tokens ?? [])];
  const blocks = themes.map(
    (theme, index) =>
      `${index === 0 ? `:root, ` : ""}[data-theme="${theme}"] {\n` +
      themed.map((token) => `  --${token.name}: ${value(token, theme)};`).join("\n") +
      "\n}",
  );
  const plain = Object.entries(tokens)
    .filter(([key, family]) => !["color", "shadow", "type"].includes(key) && Array.isArray(family?.tokens))
    .flatMap(([, family]) => family.tokens);
  const families = Object.entries(tokens.type.families);
  blocks.push(
    ":root {\n" +
      [
        ...plain.map((token) => `  --${token.name}: ${token.value};`),
        ...families.map(([key, stack]) => `  --font-${key}: ${stack};`),
      ].join("\n") +
      "\n}",
  );
  for (const group of tokens.type.groups) {
    for (const style of group.styles) {
      blocks.push(
        `.${style.name} { font-family: var(--font-${style.family ?? group.family}); font-size: ${style.fontSize}; ` +
          `line-height: ${style.lineHeight}; font-weight: ${style.fontWeight}; letter-spacing: ${style.letterSpacing}; }`,
      );
    }
  }
  for (const font of tokens.type.fonts) {
    blocks.push(
      `@font-face { font-family: "${font.family}"; src: url("${up}${font.file}") format("woff2"); ` +
        `font-weight: ${font.weight}; font-style: ${font.style};` +
        (font.unicodeRange ? ` unicode-range: ${font.unicodeRange};` : "") +
        " }",
    );
  }
  return blocks.join("\n");
}

const readPreview = (name) => readFileSync(`${project}components/${name}/preview.html`, "utf8");

/** The preview inside the frame the page gives it; with no theme, no data-theme. */
function framed(name, theme) {
  const preview = readPreview(name);
  const head =
    `<style id="ds-tokens">\n${tokensCSS(2)}\n</style>\n` +
    `<link rel="stylesheet" href="../bundle.css">\n<script src="../bundle.js"></script>\n`;
  const page = preview.replace("<head>", `<head>\n${head}`);
  return theme ? page.replace(/<html\b/, `<html data-theme="${theme}"`) : page;
}

// What the documents say (platforms/web/design-system/README.md, the brand book's "Four themes"): with no data-theme,
// the page's unlayered copy of the tokens holds the first theme's values on :root, whatever the person's setting, while
// westron's own stylesheet follows it. So a mockup or a prototype always sets data-theme.
test("the page's tokens with no data-theme hold the light values in a dark setting", async ({ page }) => {
  await page.emulateMedia({ colorScheme: "dark" });
  const url = "/design-system/project/components/Cover/frame-unset.html";
  await page.route(`**${url}`, (route) =>
    route.fulfill({ contentType: "text/html; charset=utf-8", body: framed("Cover", null) }),
  );
  await page.goto(url);
  const seen = await page.evaluate(() => {
    const root = document.documentElement;
    const probe = document.createElement("div");
    document.body.append(probe);
    probe.style.setProperty("color", "var(--westron-color-background-canvas)");
    const canvas = () => getComputedStyle(probe).color;
    const unset = canvas();
    root.dataset.theme = "light";
    const light = canvas();
    root.dataset.theme = "dark";
    const dark = canvas();
    delete root.dataset.theme;
    document.getElementById("ds-tokens").sheet.disabled = true;
    const westronOnly = canvas();
    probe.remove();
    return { unset, light, dark, westronOnly, scheme: matchMedia("(prefers-color-scheme: dark)").matches };
  });
  expect(seen.scheme).toBe(true);
  expect(seen.light).not.toBe(seen.dark);
  expect(seen.unset).toBe(seen.light);
  expect(seen.westronOnly).toBe(seen.dark);
});

test.describe("the Design System artifact's previews", () => {
  for (const preview of previews) {
    for (const theme of themes) {
      test(`${preview.name} in ${theme}`, async ({ page }, info) => {
        const errors = [];
        page.on("pageerror", (error) => errors.push(error.message));
        page.on("requestfailed", (request) => errors.push(`${request.url()}: ${request.failure()?.errorText}`));
        page.on("response", (response) => {
          if (response.status() >= 400) errors.push(`${response.url()}: ${response.status()}`);
        });
        await page.setViewportSize(preview.viewport);
        // A frame beside the preview, so its relative URLs are the page's: ../bundle.css, ../../fonts/.
        const url = `/design-system/project/components/${preview.name}/frame-${theme}.html`;
        await page.route(`**${url}`, (route) =>
          route.fulfill({ contentType: "text/html; charset=utf-8", body: framed(preview.name, theme) }),
        );
        await page.goto(url);
        await page.evaluate(() => document.fonts.ready);

        const facts = await page.evaluate(
          ({ names }) => {
            const root = document.getElementById("root");
            const probe = document.createElement("div");
            root.append(probe);
            const read = () =>
              Object.fromEntries(
                names.map((name) => {
                  probe.style.setProperty("color", "");
                  probe.style.setProperty("box-shadow", "");
                  probe.style.setProperty("margin-left", "");
                  const property = name.includes("-color-")
                    ? "color"
                    : name.includes("-shadow-")
                      ? "box-shadow"
                      : name.includes("opacity")
                        ? "opacity"
                        : "margin-left";
                  probe.style.setProperty(property, `var(--${name})`);
                  const value = getComputedStyle(probe).getPropertyValue(property);
                  probe.style.removeProperty(property);
                  return [name, value];
                }),
              );
            const withPage = read();
            const sheet = document.getElementById("ds-tokens").sheet;
            sheet.disabled = true;
            const westronOnly = read();
            sheet.disabled = false;
            probe.remove();
            // A shadow whose layers are all transparent draws as none does: westron's dark shadow.raised.
            const drawn = (value) => (/^(rgba\([^)]*, 0\) [^,]*(, |$))+$/.test(value) ? "none" : value);
            const differ = names
              .filter((name) => drawn(withPage[name]) !== drawn(westronOnly[name]))
              .map((name) => `${name}: the page's ${withPage[name]}, westron's ${westronOnly[name]}`);
            return {
              differ,
              namespace: typeof window.westron,
              buttons: document.querySelectorAll(".westron-button").length,
              height: Math.ceil(root.getBoundingClientRect().height),
              colorScheme: getComputedStyle(document.documentElement).colorScheme,
            };
          },
          {
            names: [
              ...tokens.color.tokens,
              ...tokens.shadow.tokens,
              ...tokens.spacing.tokens,
              ...tokens.radius.tokens,
              ...tokens.stroke.tokens,
              ...tokens.opacity.tokens,
            ].map((token) => token.name),
          },
        );
        expect(errors).toEqual([]);
        expect(facts.differ).toEqual([]);
        expect(facts.namespace).toBe("object");
        expect(facts.colorScheme).toBe(theme.startsWith("dark") ? "dark" : "light");
        if (preview.name === "Button") expect(facts.buttons).toBeGreaterThan(20);
        // The cover's name is in the heading face, the tree's own Onest.
        if (preview.name === "Cover") {
          const onest = await page.evaluate(async () =>
            (await document.fonts.load('700 16px "Onest"', "westron")).some((face) => face.status === "loaded"),
          );
          expect(onest).toBe(true);
        }
        // The marker's height is the row the page gives the preview before it grows to fit: enough for all of it.
        const marker = Number(/^<!-- @dsCard\b[^>]*\bheight=(\d+)/.exec(readPreview(preview.name))?.[1] ?? 0);
        expect(marker).toBeGreaterThanOrEqual(Math.min(facts.height, 4000));

        mkdirSync(out, { recursive: true });
        await page.screenshot({
          path: `${out}${info.project.name}-${preview.name.toLowerCase()}-${theme}.png`,
          fullPage: true,
          animations: "disabled",
        });
      });
    }
  }
});
