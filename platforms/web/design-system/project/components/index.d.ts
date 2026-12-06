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
 * Text: A text role on the platform's own text view: westron adds no text type of its own, only the role.
 *
 * Markup: <p class="westron-text" data-role="heading.large">Tasks · Дела</p>
 */
export type TextRole = "heading.large" | "heading.medium" | "heading.small" | "heading.overline" | "body.regular" | "body.strong" | "callout.regular" | "callout.strong" | "subheadline.regular" | "subheadline.medium" | "subheadline.strong" | "footnote.regular" | "footnote.medium" | "footnote.strong" | "caption.medium" | "code.regular" | "code.strong";
/** The slots: `label`, the element's content. */
export type TextSlot = "label";
export interface TextProps {
  /** `data-role`; required. No default: every call of the role names one. */
  role: TextRole;
}
