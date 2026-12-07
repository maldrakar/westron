// Accessibility of every catalog page (decisions/0020, point 4.1): axe-core's automated rules over the four themes,
// and each contract's accessibility block: Button's role and label as the accessible name, also icon-only, disabled
// in the ARIA snapshot, loading as aria-busy, which an ARIA snapshot does not record; Text's own words; Icon and
// IconTile hidden when they have no label; Surface adding no role; Rule hidden, or a heading named by its label;
// Checkbox a checkbox named by its label; Chip a checkbox, a button or its text by its form; TextField a textbox
// named by aria-label, its glyphs hidden; ListRow's action a button named by its words (a radio, chosen), a static
// row its words alone, its glyphs and guides hidden; Disclosure's chevron a button named by its label, expanded or
// not, the content it controls hidden while collapsed.
import { test, expect } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";
import { pages } from "./support.mjs";

const tags = ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"];

async function open(page, path) {
  await page.goto(path);
  await page.evaluate(() => document.fonts.ready);
}

test("axe: the catalog's index", async ({ page }) => {
  await open(page, "catalog/index.html");
  const results = await new AxeBuilder({ page }).withTags(tags).analyze();
  expect(results.violations).toEqual([]);
});

// Each component's accessibility block, held on one drawn cell (`td`) of its sheets. A component brought to the web
// adds its check here; a sheet of a component with none fails.
const blocks = {
  // The label is the accessible name, also when iconOnly hides it; the icon beside it is hidden.
  button: async (td, cell) => {
    const button = td.locator(".westron-button");
    const label = cell.options.role === "destructive" ? "Delete" : "Save";
    await expect(button).toMatchAriaSnapshot(`- button "${label}"${cell.state === "disabled" ? " [disabled]" : ""}`);
    if (cell.state === "loading") {
      await expect(button).toHaveAttribute("aria-busy", "true");
    } else {
      await expect(button).not.toHaveAttribute("aria-busy");
    }
  },
  // The text is its own label, and the role adds nothing: a paragraph stays a paragraph.
  text: async (td) => {
    await expect(td.locator(".westron-text")).toMatchAriaSnapshot("- paragraph: Tasks · Дела");
  },
  // An icon without a label is decorative: hidden, and nothing of it reaches the tree.
  icon: async (td) => {
    const icons = td.locator(".westron-icon");
    expect(await icons.count()).toBeGreaterThan(0);
    for (const icon of await icons.all()) {
      await expect(icon).toHaveAttribute("aria-hidden", "true");
      expect(await icon.getAttribute("role")).toBeNull();
    }
    expect(await td.ariaSnapshot()).not.toMatch(/\bimg\b/);
  },
  // A tile without a label is decorative as an icon is: hidden, and nothing of it reaches the tree.
  "icon-tile": async (td) => {
    const tiles = td.locator(".westron-icon-tile");
    expect(await tiles.count()).toBeGreaterThan(0);
    for (const tile of await tiles.all()) {
      await expect(tile).toHaveAttribute("aria-hidden", "true");
      expect(await tile.getAttribute("role")).toBeNull();
    }
    expect(await td.ariaSnapshot()).not.toMatch(/\bimg\b/);
  },
  // A surface has no role of its own (role: none): the tree is its content's words alone.
  surface: async (td) => {
    const snapshot = await td.ariaSnapshot();
    expect(snapshot).not.toMatch(/\b(group|region|article|generic|img|separator)\b/);
    expect(snapshot).toMatch(/paragraph: (Card|Lifted|Well|Task|Column)/);
  },
  // A rule without a label is decorative: hidden, no separator in the tree; a labelled one is the product's heading,
  // named by its whole label, which the line's ellipsis does not cut.
  rule: async (td, cell, sheet) => {
    for (const rule of await td.locator("hr.westron-rule").all()) {
      await expect(rule).toHaveAttribute("aria-hidden", "true");
    }
    const snapshot = await td.ariaSnapshot();
    expect(snapshot).not.toMatch(/\bseparator\b/);
    if (sheet.supplement === "labelled" && cell.options.axis === "horizontal") {
      await expect(td.locator("h3.westron-rule")).toHaveCount(2);
      expect(snapshot).toContain('heading "WORK" [level=3]');
      expect(snapshot).toContain(`heading "${"Household errands, repairs and everything for the garden".toUpperCase()}" [level=3]`);
    } else {
      expect(snapshot).not.toMatch(/\bheading\b/);
    }
  },
  // A check is a checkbox named by its label, or by aria-label with none, its checked and disabled states the input's.
  checkbox: async (td, cell, sheet) => {
    const flags = (cell.state === "checked" ? " [checked]" : "") + (cell.state === "disabled" ? " [disabled]" : "");
    const names = { "list-colors": categories, "text-roles": ["Task", "Subtask"] }[sheet.supplement] ?? ["Buy milk"];
    const snapshot = await td.ariaSnapshot();
    expect(snapshot.match(/- checkbox "[^"]*"( \[[a-z]+\])*/g)).toEqual(names.map((name) => `- checkbox "${name}"${flags}`));
  },
  // A selectable chip is a checkbox, a pressable one a button, a static one its text, each named by its label alone:
  // the icon and the check are hidden.
  chip: async (td, cell, sheet) => {
    const names =
      sheet.supplement === "lit" ? ["accent"]
      : sheet.supplement?.startsWith("list-colors-") ? categories.slice((Number(sheet.supplement.slice(-1)) - 1) * 3).slice(0, 3)
      : sheet.supplement?.startsWith("text-only-") ? ["Work", longChip]
      : sheet.supplement === "long-label" ? [longChip]
      : ["Work"];
    const lit = sheet.supplement === "lit" || sheet.supplement?.startsWith("list-colors-") || cell.state === "checked";
    const flags = (lit ? " [checked]" : "") + (cell.state === "disabled" ? " [disabled]" : "");
    const snapshot = await td.ariaSnapshot();
    expect(snapshot).not.toMatch(/\bimg\b/);
    if (cell.options.form === "static") {
      // Its words alone, which name the cell around them: no control.
      for (const name of names) expect(snapshot).toContain(name);
      expect(snapshot).not.toMatch(/\b(checkbox|button)\b/);
      return;
    }
    const lines =
      cell.options.form === "pressable" ? names.map((name) => `- button "${name}"${cell.state === "disabled" ? " [disabled]" : ""}`)
      : names.map((name) => `- checkbox "${name}"${flags}`);
    // The cell's own line and the words a control's name repeats, left out.
    const seen = snapshot
      .split("\n")
      .map((line) => line.trim())
      .filter((line) => !line.startsWith("- cell") && !line.startsWith("- text:"));
    expect(seen).toEqual(lines);
  },
  // A field is a textbox (a searchbox for type="search"), named by aria-label; the placeholder is no name, and the
  // glyphs are not in the tree.
  "text-field": async (td, cell, sheet) => {
    const snapshot = await td.ariaSnapshot();
    const names =
      { "search-prompt": ["Search"], "card-notes": ["Title", "Notes"], "secure-field": ["Password", "Password"] }[sheet.supplement] ??
      (["glyphs-long-text", "glyphs-right-to-left"].includes(sheet.supplement) ? [cell.options.lines === "multiple" ? "Notes" : "List name"]
      : Array(2).fill(cell.options.lines === "multiple" ? "Notes" : "List name"));
    const roles = [...snapshot.matchAll(/- (textbox|searchbox) "([^"]*)"(?:[^\n]*)/g)];
    expect(roles.map((match) => match[2])).toEqual(names);
    expect(roles.map((match) => match[1])).toEqual(names.map((name) => (name === "Search" ? "searchbox" : "textbox")));
    for (const match of roles) expect(match[0].includes("[disabled]")).toBe(cell.state === "disabled");
    expect(snapshot).not.toMatch(/\bimg\b/);
  },
  // A pressable row is a button named by its words in reading order, the title, the second line and the trailing
  // slot; chosen, a radio, checked; disabled, disabled; selected is aria-current, which an ARIA snapshot does not
  // record. A static row is its words, no control. Glyphs, tiles and guides are not in the tree.
  "list-row": async (td, cell, sheet) => {
    const snapshot = await td.ariaSnapshot();
    expect(snapshot).not.toMatch(/\bimg\b/);
    if (sheet.supplement !== null) {
      // Each action is a button, or a radio where it says so, named by its own words.
      for (const action of await td.locator(".westron-list-row__action").all()) {
        const words = await action.evaluate((element) => element.textContent.replace(/\s+/g, " ").trim());
        expect(words.length).toBeGreaterThan(0);
        await expect(action).toHaveRole((await action.getAttribute("role")) ?? "button");
      }
      return;
    }
    if (cell.options.form === "static") {
      expect(snapshot).toContain("Inbox");
      expect(snapshot).not.toMatch(/\b(button|radio)\b/);
      const row = td.locator(".westron-list-row");
      if (cell.state === "selected") await expect(row).toHaveAttribute("aria-current", "true");
      if (cell.state === "disabled") await expect(row).toHaveAttribute("aria-disabled", "true");
      return;
    }
    const role = cell.state === "chosen" ? "radio" : "button";
    const flags = (cell.state === "chosen" ? " [checked]" : "") + (cell.state === "disabled" ? " [disabled]" : "");
    expect(snapshot).toContain(`- ${role} "Inbox Due today 12"${flags}`);
    const action = td.locator(".westron-list-row__action");
    if (cell.state === "selected") {
      await expect(action).toHaveAttribute("aria-current", "true");
    } else {
      await expect(action).not.toHaveAttribute("aria-current");
    }
  },
  // The chevron is a button named by its label through aria-labelledby, its aria-expanded the group's state, its
  // aria-controls the group's content, which is hidden, and out of the tree, while collapsed.
  disclosure: async (td, cell) => {
    expect(await td.ariaSnapshot()).not.toMatch(/\bimg\b/);
    const chevrons = await td.locator(".westron-disclosure__chevron").all();
    expect(chevrons.length).toBeGreaterThan(0);
    for (const chevron of chevrons) {
      const seen = await chevron.evaluate((element) => {
        const root = element.getRootNode();
        const content = root.getElementById(element.getAttribute("aria-controls"));
        return {
          label: root.getElementById(element.getAttribute("aria-labelledby")).textContent.replace(/\s+/g, " ").trim(),
          expanded: element.getAttribute("aria-expanded") === "true",
          hidden: content.hidden,
          sameGroup: content.closest(".westron-disclosure") === element.closest(".westron-disclosure"),
        };
      });
      await expect(chevron).toHaveRole("button");
      await expect(chevron).toHaveAccessibleName(seen.label);
      expect(seen.hidden).toBe(!seen.expanded);
      expect(seen.sameGroup).toBe(true);
      if (cell.state === "disabled") await expect(chevron).toBeDisabled();
      if (cell.state === "expanded") expect(seen.expanded).toBe(true);
    }
  },
};

// The list colors' names and the chip's long label, as the catalog's cells write them.
const categories = ["blue", "sky", "teal", "emerald", "green", "olive", "amber", "orange", "red", "pink", "violet", "indigo"];
const longChip = "A tag whose name runs much longer than its chip";

for (const sheet of pages) {
  test(`axe and the accessibility block: ${sheet.component} ${sheet.sheet}`, async ({ page, browserName }) => {
    await open(page, sheet.path);
    const results = await new AxeBuilder({ page }).withTags(tags).analyze();
    expect(results.violations.map(({ id, help, nodes }) => ({ id, help, targets: nodes.map((node) => node.target) }))).toEqual([]);
    // Playwright's Firefox crashes its page when axe and an ARIA snapshot both read a button named by
    // aria-labelledby (Disclosure's chevron) in one load, in either order; the block reads a fresh load there.
    if (browserName === "firefox") await open(page, sheet.path);

    const block = blocks[sheet.component];
    expect(block, `no accessibility check for ${sheet.component} in a11y.spec.mjs`).toBeDefined();
    const section = page.locator('section[data-theme="light"]');
    for (const cell of sheet.cells) {
      if (cell.excluded !== null) continue;
      await block(section.locator(`td[data-column="${cell.column}"][data-row="${cell.row}"]`), cell, sheet);
    }
  });
}
