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
