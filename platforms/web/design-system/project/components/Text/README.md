# Text

A text role on the platform's own text view: westron adds no text type of its own, only the role.

## Markup

A native element with the class `westron-text`; westron's stylesheet draws it, and nothing of the page's own may redraw
or imitate it. The options are data attributes on it, `data-role`, which has no default: every instance writes it.

```html
<p class="westron-text" data-role="heading.large">Tasks · Дела</p>
```

## Options

- `role`, `data-role`: a typography token's path after `typography.`, `"heading.large"`, `"heading.medium"`,
  `"heading.small"`, `"heading.overline"`, `"body.regular"`, `"body.medium"`, `"body.strong"`, `"callout.regular"`,
  `"callout.strong"`, `"subheadline.regular"`, `"subheadline.medium"`, `"subheadline.strong"`, `"footnote.regular"`,
  `"footnote.medium"`, `"footnote.strong"`, `"caption.medium"`, `"code.regular"` or `"code.strong"`. Required: every
  instance names one. No default: every call of the role names one. A text a component draws in a slot its contract
  binds to a role, such as a ListRow's title or a Button's label, takes that role and needs no call. The values are the
  tokens under typography, by their path after it, heading.large to code.strong, so the contract and the tokens cannot
  drift. A role is chosen by what the text is, never by its size; a product that needs a size the roles do not have asks
  for a new role (design-language/03).

## Slots

- `label`: the element's content.

## Accessibility

- Role: `text`.
- The text is its own accessible label; a role adds no trait. A heading role does not make the text a heading for
  assistive technology: the product marks a heading where the screen's structure has one, on Apple with
  .accessibilityAddTraits(.isHeader). The text scales with the person's text size and never drops below the contrast
  target, whatever its size (design-language/02, 08).

## On the web

The class westron-text on the text element the product chooses, `<p>`, `<span>`, `<h1>`…`<h6>`, `<li>` or `<label>`, so
a heading stays the element the product makes it (decisions/0020, point 1.1); `<p>` is named as the base, any text
element takes the class alike. The role is data-role, a typography token's path after "typography.",
`<h2 class="westron-text" data-role="heading.medium">`. A role sets its token's five parts together, the family, the
size, the weight, the line height and the letter spacing, and no color: the element keeps the color it inherits, which
the product sets with a color role. Differences from Apple: the letter spacing is the token's, in em of the size
(decisions/0020, note of 2026-12-06 on what the implementation found, point 2), so the tracking follows the drawn size
as on Apple; the line height is the token's, where Apple draws the font's own, since CSS's normal line height differs
between browsers and the token is one value all of them draw alike; the sizes are in rem and follow the person's root
font size, the web's nearest to Dynamic Type, but rem scales every role by one factor, where Dynamic Type grows each
text style on a curve of its own (heading.large is about 2.0 times body's size at the default and about 1.1 times at
accessibility5), and they take no Mac sizes, as the web has one set of sizes on every pointer; the fonts are WOFF2
subsets that draw fewer characters than Apple's instances (among them Romanian Ș ș Ț ț, Vietnamese, and in Geist Mono Λ
Ω λ μ π and ⌫ ⏎), and a character outside a subset falls to the stack's next family, mid-word (platforms/web/README.md,
"Fonts"); Bold Text has no web counterpart, so a role never draws a weight up; the element's own margins are reset to 0,
as Apple's Text has none, and the product spaces its text with the space tokens. Wrapping, truncation and a line limit
are CSS's own (overflow-wrap, text-overflow, line-clamp), which westron does not set.

## Behaviour

A role sets the font and the tracking and nothing else; the product sets the color with a color role, and the heading
semantics itself. The roles are the typography tokens, all eighteen, named as the tokens are (design-language/03). On
Apple a role follows its text style, so it scales with Dynamic Type and takes the Mac's sizes on macOS. Tracking is a
percentage of the size the font is drawn at, on every platform and at every text size: headings are tracked in by 1 %,
the overline out by 6 %, each the token's letterSpacing over its fontSize. With the system's Bold Text setting on, a
role in Onest or Geist Mono draws heavier, as the system font does by itself: Onest SemiBold to Bold and Bold to
ExtraBold, Geist Mono Regular to SemiBold and SemiBold to Bold. Line height comes from the font. The component has no
states. Running text wraps; a one-line label may truncate with an ellipsis when its full text is reachable, and the line
limit is the platform's own (design-language/03, "Capitals, numbers and fitting").

## On the platforms

What a platform agent writes for each attribute, generated from the contract; the westron skill's card for `text` has
the rest.

| Contract | HTML | SwiftUI |
|---|---|---|
| `role` | `data-role` | `.textRole(_:)`, a `Westron.TextRole`: the token's path as its members |

<!-- Generated from spec/components/text/text.spec.yaml, platforms/web/src/components/text.css and tools/Sources/WestronTools/Web/WebMatrixCells.swift by `tools/westron generate`. Do not edit: change the sources and generate again (platforms/web/design-system/README.md). -->
