// What the web's tests share: the generated matrix (tests/generated/matrix.json, from the contracts) and the measure
// that holds a page's buttons to the tokens their contract binds.
import { readFileSync } from "node:fs";

export const matrix = JSON.parse(readFileSync(new URL("generated/matrix.json", import.meta.url), "utf8"));
export const themes = matrix.themes;
export const pages = matrix.pages;

/** Each theme's section of a catalog page, by its data-theme. */
export const themedSections = themes.map((theme) => ({ selector: `section[data-theme="${theme}"]`, theme }));

/**
 * Runs in the page: every drawn cell's button in each section, held to the tokens of its contract's bindings
 * (`cell.tokens`) and to what the contract's description and platforms.web block say the bindings cannot. A token's
 * value is read from a probe in the same section, so it is that theme's. Returns the differences, one line each.
 */
export function measureButtons({ cells, sections, checkMotion, reducedMotion }) {
  const problems = [];
  // The bindings this measure holds; a binding the contract gains fails here until the measure holds it too.
  const known = new Set([
    "container.height", "container.shape", "container.paddingHorizontal", "container.gap", "container.background",
    "container.opacity", "container.shadow", "container.pressMotion", "container.hoverMotion",
    "label.font", "label.color", "icon.font", "icon.color", "progress.color",
  ]);
  for (const name of new Set(cells.flatMap((cell) => Object.keys(cell.tokens ?? {})))) {
    if (!known.has(name)) problems.push(`the binding ${name} is not held by measureButtons`);
  }
  const property = (path, part) => `--westron-${path.replaceAll(".", "-")}${part ? `-${part}` : ""}`;
  const v = (path, part) => `var(${property(path, part)})`;
  const layers = (value) => value.split(/,(?![^()]*\))/).map((layer) => layer.trim());
  for (const { selector, theme } of sections) {
    const section = document.querySelector(selector);
    const host = document.createElement("div");
    host.setAttribute("aria-hidden", "true");
    section.append(host);
    const cache = new Map();
    const probe = (styles, read) => {
      const key = JSON.stringify([styles, read]);
      if (!cache.has(key)) {
        const element = document.createElement("div");
        for (const [name, value] of Object.entries(styles)) element.style.setProperty(name, value);
        host.append(element);
        const style = getComputedStyle(element);
        cache.set(key, Array.isArray(read) ? read.map((name) => style.getPropertyValue(name)) : style.getPropertyValue(read));
        element.remove();
      }
      return cache.get(key);
    };
    const highContrast = theme.endsWith("-hc");
    const widths = new Map();
    for (const cell of cells) {
      if (cell.excluded !== null) continue;
      const where = `${theme} ${cell.column}/${cell.row}`;
      const button = section.querySelector(`td[data-column="${cell.column}"][data-row="${cell.row}"] .westron-button`);
      if (!button) {
        problems.push(`${where}: no button`);
        continue;
      }
      const tokens = cell.tokens;
      const options = cell.options;
      const style = getComputedStyle(button);
      const check = (what, actual, expected) => {
        if (actual !== expected) problems.push(`${where}: ${what} is ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)}`);
      };
      const value = (name) => style.getPropertyValue(name);

      // container
      const background = tokens["container.background"];
      check(
        "container.background",
        value("background-color"),
        probe({ "background-color": background === null ? "transparent" : v(background) }, "background-color"),
      );
      const opacity = tokens["container.opacity"];
      check("container.opacity", value("opacity"), opacity === null ? "1" : probe({ opacity: v(opacity) }, "opacity"));
      const shadowLayers = layers(value("box-shadow"));
      const overlay = probe({ "box-shadow": v("shadow.overlay") }, "box-shadow");
      const shadow = tokens["container.shadow"];
      if (shadow !== null) {
        check("container.shadow", shadowLayers.slice(1).join(", "), probe({ "box-shadow": v(shadow) }, "box-shadow"));
      } else if (value("box-shadow").includes(overlay)) {
        problems.push(`${where}: container.shadow is none, but the button casts shadow.overlay`);
      }
      // The high-contrast outline of a secondary (the contract's description): stroke.thin, inset, in -hc only.
      const outline =
        options.variant === "secondary"
          ? options.role === "destructive"
            ? "color.status.danger.border"
            : "color.border.strong"
          : null;
      if (highContrast && outline) {
        check(
          "the high-contrast outline",
          shadowLayers[0],
          probe({ "box-shadow": `inset 0 0 0 ${v("stroke.thin")} ${v(outline)}` }, "box-shadow"),
        );
      } else {
        const spread = shadowLayers[0].match(/(-?[\d.]+px) (-?[\d.]+px) (-?[\d.]+px) (-?[\d.]+px)/);
        const invisible = /^(rgba\(0, 0, 0, 0\)|transparent) /.test(shadowLayers[0]);
        if (!invisible && (!spread || spread[4] !== "0px")) problems.push(`${where}: an outline outside high contrast: ${shadowLayers[0]}`);
      }
      const height = probe({ "min-height": v(tokens["container.height"]) }, "min-height");
      check("container.height", value("min-height"), height);
      if (button.offsetHeight < parseFloat(height) - 0.5) problems.push(`${where}: ${button.offsetHeight}px tall, below ${height}`);
      if (tokens["container.shape"] === "capsule") {
        for (const corner of ["top-left", "top-right", "bottom-left", "bottom-right"]) {
          if (parseFloat(value(`border-${corner}-radius`)) < button.offsetHeight / 2) {
            problems.push(`${where}: not a capsule, ${corner} radius ${value(`border-${corner}-radius`)}`);
          }
        }
      }
      const iconOnly = options.iconOnly === "true";
      const padding = iconOnly ? "0px" : probe({ "padding-left": v(tokens["container.paddingHorizontal"]) }, "padding-left");
      check("container.paddingHorizontal (left)", value("padding-left"), padding);
      check("container.paddingHorizontal (right)", value("padding-right"), padding);
      if (!iconOnly) check("container.gap", value("column-gap"), probe({ "column-gap": v(tokens["container.gap"]) }, "column-gap"));

      // label, icon, progress
      const parts = ["font-family", "font-size", "font-weight", "line-height", "letter-spacing"];
      const font = (path) =>
        probe(Object.fromEntries(parts.map((part) => [part, v(path, part)])), parts);
      const label = button.querySelector(".westron-button__label");
      const labelStyle = getComputedStyle(label);
      check("label.font", JSON.stringify(parts.map((part) => labelStyle.getPropertyValue(part))), JSON.stringify(font(tokens["label.font"])));
      check("label.color", labelStyle.color, probe({ color: v(tokens["label.color"]) }, "color"));
      if (iconOnly) {
        const box = label.getBoundingClientRect();
        if (box.width > 1 || box.height > 1) problems.push(`${where}: icon-only shows its label`);
        if (Math.abs(button.offsetWidth - button.offsetHeight) > 0.5) {
          problems.push(`${where}: icon-only is ${button.offsetWidth}×${button.offsetHeight}, not a circle`);
        }
      }
      const slot = button.querySelector(".westron-button__icon");
      if (slot) {
        const slotStyle = getComputedStyle(slot);
        check("icon.font (size)", slotStyle.fontSize, font(tokens["icon.font"])[1]);
        const glyph = slot.querySelector(".westron-icon");
        check("icon.color", getComputedStyle(glyph).backgroundColor, probe({ "background-color": v(tokens["icon.color"]) }, "background-color"));
        const expectedGlyph = 0.8 * parseFloat(slotStyle.fontSize);
        if (Math.abs(glyph.offsetWidth - expectedGlyph) > 1) {
          problems.push(`${where}: the glyph is ${glyph.offsetWidth}px, not the small scale ${expectedGlyph}px`);
        }
      }
      const spinner = slot ? getComputedStyle(slot, "::after") : getComputedStyle(button, "::before");
      if (cell.state === "loading") {
        if (spinner.content === "none") problems.push(`${where}: loading draws no progress indicator`);
        // What the spinner draws: its spokes' gradient, from a quarter of progress.color to all of it.
        const progress = v(tokens["progress.color"]);
        check(
          "progress.color",
          spinner.backgroundImage,
          probe({ "background-image": `conic-gradient(color-mix(in srgb, ${progress} 25%, transparent), ${progress})` }, "background-image"),
        );
      } else if (spinner.content !== "none" && spinner.content !== "normal") {
        problems.push(`${where}: a progress indicator outside loading`);
      }
      widths.set(`${cell.column}/${cell.row}`, { width: button.offsetWidth, icon: !!slot });

      // The shared focus ring of westron.base on the web (platforms.web), the system's on Apple.
      if (cell.state === "focus") {
        check("the focus ring", [value("outline-style"), value("outline-width"), value("outline-color"), value("outline-offset")].join(" "), [
          "solid",
          probe({ "outline-style": "solid", "outline-width": v("stroke.focus") }, "outline-width"),
          probe({ "outline-color": v("color.border.focus") }, "outline-color"),
          probe({ "outline-offset": v("space.focus-offset") }, "outline-offset"),
        ].join(" "));
      } else {
        check("no focus ring", value("outline-style"), "none");
      }

      // pressed scales to 98 %, which reduced motion drops; the motions of hover and press.
      const pressed = cell.state === "pressed";
      check("the press scale", value("transform"), pressed && !reducedMotion ? "matrix(0.98, 0, 0, 0.98, 0, 0)" : "none");
      if (checkMotion) {
        const fill = pressed ? tokens["container.pressMotion"] : tokens["container.hoverMotion"];
        const press = tokens["container.pressMotion"];
        for (const [name, part] of [
          ["transition-duration", "duration"],
          ["transition-timing-function", "timing-function"],
          ["transition-delay", "delay"],
        ]) {
          check(`container motion (${part})`, value(name), probe({ [name]: `${v(fill, part)}, ${v(press, part)}` }, name));
        }
      }
    }
    // Loading keeps the width where the indicator takes the icon's place, and widens a button without an icon.
    for (const [key, rest] of widths) {
      const [column, row] = key.split("/");
      const loading = widths.get(`${column}/loading`);
      if (row !== "rest" || !loading) continue;
      if (rest.icon && Math.abs(loading.width - rest.width) > 0.5) {
        problems.push(`${theme} ${column}: loading is ${loading.width}px wide, at rest ${rest.width}px`);
      }
      if (!rest.icon && loading.width <= rest.width) {
        problems.push(`${theme} ${column}: loading without an icon does not widen (${loading.width}px)`);
      }
    }
    host.remove();
  }
  return problems;
}
