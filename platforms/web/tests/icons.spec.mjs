// The web's glyphs (generated/icons.css, from spec/icons/icons.yaml and spec/icons/web/): every name of the icon
// registry resolves to a mask, its own where spec/icons/web/ has its SVG and the registry's default otherwise, as does a
// name this version does not know; and each glyph's data URI decodes to a picture in the engine.
import { test, expect } from "@playwright/test";
import { readdirSync, readFileSync } from "node:fs";

const registryText = readFileSync(new URL("../../../spec/icons/icons.yaml", import.meta.url), "utf8");
const names = [...registryText.matchAll(/^  - name: (\w+)$/gm)].map((match) => match[1]);
const fallback = registryText.match(/^default: (\w+)$/m)[1];
const glyphs = new Set(
  readdirSync(new URL("../../../spec/icons/web/", import.meta.url))
    .filter((file) => file.endsWith(".svg"))
    .map((file) => file.slice(0, -4)),
);

test("every registry name resolves to a mask: its own glyph where it has one, else the default, as an unknown name", async ({ page }) => {
  expect(names.length).toBeGreaterThan(30);
  expect(glyphs.has(fallback)).toBe(true);
  await page.goto("catalog/index.html");
  const masks = await page.evaluate(
    async (names) => {
      document.body.innerHTML = names
        .map((name) => `<span class="westron-icon" data-glyph="${name}" aria-hidden="true"></span>`)
        .join("");
      const result = {};
      for (const span of document.querySelectorAll(".westron-icon")) {
        const style = getComputedStyle(span);
        const mask = style.getPropertyValue("mask-image");
        const url = mask.match(/^url\("?(data:image\/svg\+xml,.*?)"?\)$/)?.[1] ?? null;
        let decoded = false;
        if (url !== null) {
          const image = new Image();
          image.src = url;
          decoded = await image.decode().then(
            () => image.naturalWidth > 0,
            () => false,
          );
        }
        result[span.dataset.glyph] = { mask, decoded, width: span.getBoundingClientRect().width };
      }
      return result;
    },
    [...names, "noSuchGlyph"],
  );
  const problems = [];
  const owners = new Map();
  for (const name of [...names, "noSuchGlyph"]) {
    const { mask, decoded, width } = masks[name];
    if (!decoded) problems.push(`${name}: its mask, ${mask.slice(0, 60)}…, is not a picture`);
    if (width <= 0) problems.push(`${name}: no box`);
    if (glyphs.has(name)) {
      if (owners.has(mask)) problems.push(`${name}: the same mask as ${owners.get(mask)}`);
      owners.set(mask, name);
    } else if (mask !== masks[fallback].mask) {
      problems.push(`${name}: has no glyph in spec/icons/web/, yet draws something other than the default`);
    }
  }
  expect(problems).toEqual([]);
  expect(owners.size).toBe(glyphs.size);
});
