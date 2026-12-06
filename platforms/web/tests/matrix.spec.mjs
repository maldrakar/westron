// The snapshot matrix (decisions/0020, point 4.1): every sheet of every catalog page photographed in the four themes and,
// in light, at a small and a large root font size; in Chromium and WebKit (point 4.4). Run through ./check.sh:
//   render: into WESTRON_MATRIX_OUT/<browser>/<component>.<sheet>.<theme>[.<text size>].png, for compare;
//   check:  against Snapshots/<browser>/, on the CI runner only;
//   record: Snapshots/<browser>/ written again, on the CI runner only.
// Each picture is its section alone: the page's other elements are taken out of the layout for it, so the section
// stands at whole pixels and nothing of a neighbour, its canvas or a shadow, reaches the picture; every picture's edges
// are held to its own canvas, and nothing in the section may reach past the box that clips it.
import { mkdirSync, writeFileSync } from "node:fs";
import { test, expect } from "@playwright/test";
import { matrix, pages } from "./support.mjs";

const mode = process.env.WESTRON_MATRIX_MODE;
const out = process.env.WESTRON_MATRIX_OUT;

test.skip(!mode, "the matrix runs through ./check.sh render, check or record");
test.skip(({ browserName }) => browserName === "firefox", "references in Chromium and WebKit only (decisions/0020)");

/**
 * Shows the section of one theme alone and returns its box in whole CSS pixels, and its canvas color. It hides the
 * others and leaves the kept elements as they are: a cell that lays itself out with an inline display keeps it (Icon's
 * color-roles), and an element hidden for an earlier theme gets its own inline display back.
 */
function isolate(theme) {
  const target = document.querySelector(`section[data-theme="${theme}"]`);
  const hidden = (window.westronIsolated ??= new Map());
  for (const element of document.querySelectorAll("body *")) {
    const keep = element === target || element.contains(target) || target.contains(element);
    if (keep && hidden.has(element)) {
      element.style.display = hidden.get(element);
      hidden.delete(element);
    } else if (!keep && !hidden.has(element)) {
      hidden.set(element, element.style.display);
      element.style.display = "none";
    }
  }
  const box = target.getBoundingClientRect();
  const left = Math.ceil(box.left + window.scrollX);
  const top = Math.ceil(box.top + window.scrollY);
  // What the section's clip (catalog.css, overflow: clip) cuts: an element's box or a run of text reaching past the
  // section's box. The edges' colors alone miss a cut that falls between two glyphs, or on a cell's blank side. What
  // an element inside the section clips on purpose is that element's to show, so the check skips an element or a run
  // of text under one that clips, by overflow or clip-path: Button's visually hidden label, whose text runs past its
  // one-pixel box, and a labelled Rule's label, cut with an ellipsis; the clipping element's own box is still held.
  // It sees boxes and text only: not pseudo-elements, outlines or shadows, which the edges' colors below catch.
  const cut = [];
  const past = (rect) =>
    rect.width > 0 && rect.height > 0 &&
    (rect.left < box.left - 0.5 || rect.top < box.top - 0.5 || rect.right > box.right + 0.5 || rect.bottom > box.bottom + 0.5);
  const describe = (element) =>
    element.localName + (element.className ? `.${String(element.className).split(" ")[0]}` : "") +
    (element.dataset.column ? `[data-column="${element.dataset.column}"]` : "");
  const clips = (element) => {
    const style = getComputedStyle(element);
    return style.overflowX !== "visible" || style.overflowY !== "visible" || style.clipPath !== "none";
  };
  const clippedInside = (element) => {
    for (let parent = element; parent && parent !== target; parent = parent.parentElement) {
      if (clips(parent)) return true;
    }
    return false;
  };
  for (const element of target.querySelectorAll("*")) {
    if (clippedInside(element.parentElement)) continue;
    if (past(element.getBoundingClientRect())) cut.push(describe(element));
  }
  const walker = document.createTreeWalker(target, NodeFilter.SHOW_TEXT);
  const range = document.createRange();
  for (let node = walker.nextNode(); node; node = walker.nextNode()) {
    if (clippedInside(node.parentElement)) continue;
    range.selectNodeContents(node);
    if ([...range.getClientRects()].some(past)) cut.push(`text "${node.data.trim()}" in ${describe(node.parentElement)}`);
  }
  return {
    clip: { x: left, y: top, width: Math.floor(box.right + window.scrollX) - left, height: Math.floor(box.bottom + window.scrollY) - top },
    canvas: getComputedStyle(target).backgroundColor,
    cut,
  };
}

/** Runs in the page: the rows and columns of a PNG's edges, two device pixels deep, that are not the canvas color. */
async function strayEdges({ data, canvas }) {
  const image = new Image();
  image.src = `data:image/png;base64,${data}`;
  await image.decode();
  const surface = document.createElement("canvas");
  surface.width = image.width;
  surface.height = image.height;
  const context = surface.getContext("2d");
  context.drawImage(image, 0, 0);
  const pixels = context.getImageData(0, 0, image.width, image.height).data;
  const expected = canvas.match(/\d+(\.\d+)?/g).slice(0, 3).map(Number);
  const stray = new Set();
  const at = (x, y, edge) => {
    const index = (y * image.width + x) * 4;
    if (expected.some((value, channel) => Math.abs(pixels[index + channel] - value) > 2)) stray.add(edge);
  };
  for (let x = 0; x < image.width; x++) {
    for (const y of [0, 1]) at(x, y, "top");
    for (const y of [image.height - 2, image.height - 1]) at(x, y, "bottom");
  }
  for (let y = 0; y < image.height; y++) {
    for (const x of [0, 1]) at(x, y, "left");
    for (const x of [image.width - 2, image.width - 1]) at(x, y, "right");
  }
  return [...stray];
}

for (const sheet of pages) {
  test(`${sheet.component}.${sheet.sheet}`, async ({ page }, testInfo) => {
    await page.goto(sheet.path);
    await page.evaluate(() => document.fonts.ready);
    const pictures = matrix.themes.map((theme) => ({ name: `${sheet.component}.${sheet.sheet}.${theme}`, theme }));
    for (const size of matrix.textSizes) {
      pictures.push({ name: `${sheet.component}.${sheet.sheet}.light.${size.name}`, theme: "light", root: size.rootFontSize });
    }
    for (const picture of pictures) {
      await page.evaluate((root) => {
        document.documentElement.style.fontSize = root ?? "";
      }, picture.root);
      const { clip, canvas, cut } = await page.evaluate(isolate, picture.theme);
      expect.soft(cut, `${picture.name}: what the section's box cuts`).toEqual([]);
      const options = { clip, fullPage: true, animations: "disabled", caret: "hide" };
      const png = await page.screenshot(options);
      const stray = await page.evaluate(strayEdges, { data: png.toString("base64"), canvas });
      expect.soft(stray, `${picture.name}: edges that are not the section's canvas, ${canvas}`).toEqual([]);
      if (mode === "render") {
        mkdirSync(`${out}/${testInfo.project.name}`, { recursive: true });
        writeFileSync(`${out}/${testInfo.project.name}/${picture.name}.png`, png);
      } else {
        await expect.soft(page).toHaveScreenshot(`${picture.name}.png`, options);
      }
    }
  });
}
