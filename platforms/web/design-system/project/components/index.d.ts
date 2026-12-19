// Generated from spec/components by `tools/westron generate`. Do not edit.
// westron's components as types, for documentation: westron draws with classes on native elements, so a
// component's props are the data attributes its README lists, not a component call.

/** westron's icon names, `data-glyph`. */
export type IconName = "tray" | "sun" | "calendar" | "week" | "logbook" | "trash" | "briefcase" | "house" | "hourglass" | "pen" | "bag" | "wrench" | "book" | "folder" | "list" | "bullets" | "ellipsis" | "plus" | "check" | "chevron" | "grip" | "magnifier" | "microphone" | "newWindow" | "checkCircle" | "divider" | "flag" | "hash" | "note" | "expand" | "columns" | "chevronLeft" | "checkCircleFill" | "xmarkCircleFill" | "exclamationTriangleFill" | "infoCircleFill";

/**
 * Button: A push button that runs an action: westron's style on the platform's own button, with a label and a leading icon.
 *
 * Markup: <button type="button" class="westron-button" data-variant="primary"><span class="westron-button__icon"><span class="westron-icon" data-glyph="check" aria-hidden="true"></span></span><span class="westron-button__label">Save</span></button>
 */
export type ButtonVariant = "primary" | "secondary" | "tertiary";
export type ButtonSize = "s" | "m" | "l";
export type ButtonRole = "default" | "destructive";
/** The states: hover (`data-westron-state="hover"`), focus (`data-westron-state="focus"`), pressed (`data-westron-state="pressed"`), disabled (`disabled`), loading (`aria-busy="true"`). */
export type ButtonState = "hover" | "focus" | "pressed" | "disabled" | "loading";
/** The slots, children of the element: `westron-button__label`, `westron-button__icon`. */
export type ButtonSlot = "label" | "icon";
export interface ButtonProps {
  /** `data-variant`; required. No default: every use names its variant. */
  variant: ButtonVariant;
  /** `data-size`; absent: `m`. The height is size.control.s, m or l: 24, 32 and 40 with a pointer (macOS), 28, 36 and 50 on iOS and iPadOS, and 44, the only size, on watchOS. */
  size?: ButtonSize;
  /** `data-role`; absent: `default`. destructive recolors any variant in the danger colors; it is not a variant of its own. */
  role?: ButtonRole;
  /** `data-icon-only`; absent: `false`. The same button showing only its icon: a circle whose diameter equals its height; padding and gap do not apply. */
  iconOnly?: boolean;
  /** `data-floating`; absent: `false`. The button stands over content, outside the layout and any bar, rather than among it: secondary on the system's glass from OS 26 and on a raised surface before it, primary on its own fill with a shadow. */
  floating?: boolean;
}

/**
 * Checkbox: The round check that marks a task or a subtask done: westron's style on the platform's own toggle, which keeps its role, its value and its keyboard.
 *
 * Markup: <label class="westron-checkbox" data-variant="check"><input type="checkbox" class="westron-checkbox__input"><span class="westron-checkbox__label">Buy milk</span></label>
 */
export type CheckboxVariant = "check";
/** The states: checked (`checked`), pressed (`data-westron-state="pressed"`), focus (`data-westron-state="focus"`), disabled (`disabled`). */
export type CheckboxState = "checked" | "pressed" | "focus" | "disabled";
/** The slots, children of the element: `westron-checkbox__label`. */
export type CheckboxSlot = "label";
export interface CheckboxProps {
  /** `data-variant`; required. The round check; the only variant. */
  variant: CheckboxVariant;
}

/**
 * Chip: A compact capsule with a short label and an optional leading icon: a tag, a filter, a value.
 *
 * Markup: <label class="westron-chip" data-variant="chip"><input type="checkbox" class="westron-chip__input"><span class="westron-chip__icon"><span class="westron-icon" data-glyph="hash" aria-hidden="true"></span></span><span class="westron-chip__label">Work</span></label>
 */
export type ChipVariant = "chip";
/** The states: checked (`checked`), hover (`data-westron-state="hover"`), focus (`data-westron-state="focus"`), pressed (`data-westron-state="pressed"`), disabled (`disabled`). */
export type ChipState = "checked" | "hover" | "focus" | "pressed" | "disabled";
/** The slots, children of the element: `westron-chip__label`, `westron-chip__icon`. */
export type ChipSlot = "label" | "icon";
export interface ChipProps {
  /** `data-variant`; required. The chip; the only variant, so that a call reads .toggleStyle(.chip), .buttonStyle(.chip) and .labelStyle(.chip). */
  variant: ChipVariant;
}

/**
 * Disclosure: The collapse chevron of a group that folds and unfolds: westron's style on the platform's own disclosure group, which keeps its role, its expanded or collapsed value and its binding.
 *
 * Markup: <div class="westron-disclosure" data-variant="chevron" style="inline-size: 14em"><div class="westron-disclosure__label"><p class="westron-text" data-role="body.strong" id="disclosure-variant-chevron-rest-cell-label">Groceries</p></div><button type="button" class="westron-disclosure__chevron" aria-expanded="false" aria-controls="disclosure-variant-chevron-rest-cell-content" aria-labelledby="disclosure-variant-chevron-rest-cell-label" data-westron-toggle></button><div class="westron-disclosure__content" id="disclosure-variant-chevron-rest-cell-content" hidden><div style="display: grid; gap: var(--westron-space-50)"><p class="westron-text" data-role="body.regular" style="color: var(--westron-color-text-secondary)">Milk, eggs, bread</p><p class="westron-text" data-role="body.regular" style="color: var(--westron-color-text-secondary)">Apples and pears</p></div></div></div>
 */
export type DisclosureVariant = "chevron";
/** The states: expanded (`aria-expanded="true"`), hover (`data-westron-state="hover"`), focus (`data-westron-state="focus"`), pressed (`data-westron-state="pressed"`), disabled (`disabled`). */
export type DisclosureState = "expanded" | "hover" | "focus" | "pressed" | "disabled";
/** The slots, children of the element: `westron-disclosure__label`, `westron-disclosure__content`. */
export type DisclosureSlot = "label" | "content";
export interface DisclosureProps {
  /** `data-variant`; required. The chevron; the only variant, so that a call reads .disclosureGroupStyle(.chevron). */
  variant: DisclosureVariant;
}

/**
 * Icon: An icon of westron's registry, drawn as the platform's own glyph image: westron adds the names, how a glyph is drawn and what assistive technology hears of it (design-language/07, decisions/0011).
 *
 * Markup: <span class="westron-icon" data-glyph="tray" aria-hidden="true"></span>
 */
export type IconScale = "small" | "medium" | "large";
/** The slots: `label`, `role="img"` and `aria-label="…"` on the element in place of `aria-hidden="true"`, when the glyph means something no text beside it says. */
export type IconSlot = "label";
export interface IconProps {
  /** `data-glyph`; required. No default: every use names its glyph. */
  glyph: IconName;
  /** `data-scale`; absent: `medium`. The platform's relative scale against the text the icon takes its size from: medium is the text's own size. */
  scale?: IconScale;
}

/**
 * IconTile: A list's mark: a rounded square in the list's color with the list's glyph on it, which stands beside a list's title in a row, a screen header, a picker and the card a drag carries, and alone above the words of an empty screen.
 *
 * Markup: <span class="westron-icon-tile" data-glyph="tray" aria-hidden="true"></span>
 */
export type IconTileScale = "small" | "medium" | "large";
/** The slots: `label`, `role="img"` and `aria-label="…"` on the tile in place of `aria-hidden="true"`, when it stands without its list's name. */
export type IconTileSlot = "label";
export interface IconTileProps {
  /** `data-glyph`; required. No default: every use names its glyph, the list's icon as the product stores it. */
  glyph: IconName;
  /** `data-scale`; absent: `medium`. The platform's relative scale against the text role the tile takes its size from: medium is the role's own tile. */
  scale?: IconTileScale;
}

/**
 * ListRow: The core row of a list or a tree: a title, a second line under it, a leading slot and a trailing slot, at a nesting level with guide lines, on a highlight that shows hover, pressed, selected and a drop onto it.
 *
 * Markup: <div style="inline-size: 18em"><div class="westron-list-row" data-level="1"><span class="westron-list-row__leading"><span class="westron-icon" data-glyph="tray" aria-hidden="true"></span></span><button type="button" class="westron-list-row__action"><span class="westron-list-row__title">Inbox</span><span class="westron-list-row__subtitle">Due today</span><span class="westron-list-row__trailing"><span class="westron-text" data-role="subheadline.regular" style="color: var(--westron-color-text-secondary)">12</span></span></button></div></div>
 */
/** The states: hover (`data-westron-state="hover"`), focus (`data-westron-state="focus"`), pressed (`data-westron-state="pressed"`), selected (`aria-current="true"`), chosen (`role="radio" aria-checked="true"`), disabled (`disabled`), dropTarget (`data-drop-target`). */
export type ListRowState = "hover" | "focus" | "pressed" | "selected" | "chosen" | "disabled" | "dropTarget";
/** The slots, children of the element: `westron-list-row__title`, `westron-list-row__subtitle`, `westron-list-row__leading`, `westron-list-row__trailing`. */
export type ListRowSlot = "title" | "subtitle" | "leading" | "trailing";
export interface ListRowProps {
  /** `data-level`; absent: `0`. The row's nesting level: 0 at the top of a tree, one more for each level below. */
  level?: number;
  /** `data-guides`; absent: `true`. Whether a row at level 1 or deeper draws its guides. */
  guides?: boolean;
}

/**
 * Rule: A straight line that separates two groups, or marks where a dragged item would land: westron's own line, the same on every platform, rather than the system's separator, whose thickness and color the system fixes.
 *
 * Markup: <div style="display: grid; gap: var(--westron-space-100); inline-size: 12em"><p class="westron-text" data-role="body.regular" style="color: var(--westron-color-text-primary)">Above</p><hr class="westron-rule" aria-hidden="true"><p class="westron-text" data-role="body.regular" style="color: var(--westron-color-text-primary)">Below</p></div>
 */
export type RuleAxis = "horizontal" | "vertical";
export type RulePurpose = "separator" | "insertion";
/** The slots: `label`, a child `<span class="westron-rule__label">` of the product's own heading element, `<h2>` to `<h6>`, which carries the class in place of the `<hr>`: `<h3 class="westron-rule"><span class="westron-rule__label">Work</span></h3>`. */
export type RuleSlot = "label";
export interface RuleProps {
  /** `data-axis`; absent: `horizontal`. horizontal runs along the width and separates groups stacked one above the other; vertical runs along the height and separates groups side by side. */
  axis?: RuleAxis;
  /** `data-purpose`; absent: `separator`. separator divides two groups and is quiet; insertion marks where a dragged item would be dropped, between two items of a list (horizontal) or of a row of items side by side (vertical), and must be found at once. */
  purpose?: RulePurpose;
}

/**
 * Surface: The ground a card or a panel stands on, which westron draws behind content the product lays out: a background, a corner and, where it stands off what is under it, a shadow.
 *
 * Markup: <div style="padding: var(--westron-space-150)"><div class="westron-surface" data-variant="raised"><div style="display: grid; gap: var(--westron-space-25); padding: var(--westron-space-card)"><p class="westron-text" data-role="body.strong" style="color: var(--westron-color-text-primary)">Card</p><p class="westron-text" data-role="footnote.regular" style="color: var(--westron-color-text-secondary)">on the canvas</p></div></div></div>
 */
export type SurfaceVariant = "raised" | "dragged" | "sunken";
/** The slots: `content`, the element's content. */
export type SurfaceSlot = "content";
export interface SurfaceProps {
  /** `data-variant`; required. No default: every use names its kind. */
  variant: SurfaceVariant;
  /** `data-outlined`; absent: `false`. The hairline for a surface that sits on a fill rather than on the canvas. */
  outlined?: boolean;
}

/**
 * Text: A text role on the platform's own text view: westron adds no text type of its own, only the role.
 *
 * Markup: <p class="westron-text" data-role="heading.large">Tasks · Дела</p>
 */
export type TextRole = "heading.large" | "heading.medium" | "heading.small" | "heading.overline" | "body.regular" | "body.medium" | "body.strong" | "callout.regular" | "callout.strong" | "subheadline.regular" | "subheadline.medium" | "subheadline.strong" | "footnote.regular" | "footnote.medium" | "footnote.strong" | "caption.medium" | "code.regular" | "code.strong";
/** The slots: `label`, the element's content. */
export type TextSlot = "label";
export interface TextProps {
  /** `data-role`; required. No default: every call of the role names one. */
  role: TextRole;
}

/**
 * TextField: A field a person types text into: westron's style on the platform's own text field, which keeps editing, selection, input methods, the keyboard and the system's text input.
 *
 * Markup: <div style="display: grid; gap: var(--westron-space-200); inline-size: 14em; padding: var(--westron-space-100)"><input class="westron-text-field" data-variant="framed" style="inline-size: 100%" aria-label="List name" placeholder="Untitled"><input class="westron-text-field" data-variant="framed" style="inline-size: 100%" aria-label="List name" placeholder="Untitled" value="Groceries"></div>
 */
export type TextFieldVariant = "framed" | "inline";
export type TextFieldSize = "s" | "m" | "l";
export type TextFieldLines = "single" | "multiple";
/** The states: focus (`data-westron-state="focus"`), disabled (`disabled`). */
export type TextFieldState = "focus" | "disabled";
/** The slots: `label`, the element's content; `placeholder`, the element's content. */
export type TextFieldSlot = "label" | "placeholder";
export interface TextFieldProps {
  /** `data-variant`; required. No default: every use names its variant. */
  variant: TextFieldVariant;
  /** `data-size`; absent: `m`. framed: the height is size.control.s, m or l, 24, 32 and 40 with a pointer (macOS), 28, 36 and 50 on iOS and iPadOS, 44 on watchOS, as a minimum, so the field grows with its text; its padding follows the size, and its text is body.regular at every size. */
  size?: TextFieldSize;
  /** `data-lines`; absent: `single`. single is a field of one line, whose text scrolls sideways, such as a list's name; multiple is a field whose text wraps and which grows a line at a time, such as a card's notes. */
  lines?: TextFieldLines;
  /** `data-leading-icon`. The glyph at the field's start, a name of the icon registry that names what the field is for, never an action, or none, which draws no glyph there and gives the text that room. */
  leadingIcon?: IconName;
  /** `data-trailing-icon`. The glyph at the field's end, a name of the icon registry that names what the field is for, never an action, or none, such as a number sign at the end of a field that holds a tag's name. */
  trailingIcon?: IconName;
}
