# 0011. Icons and fonts

Date: 2026-11-15. Status: accepted. Revised the same day: the owner chose Onest for headings, and system icons with
westron's own for domain icons, on the direction specimens. Revised on 2026-11-18: six font instances instead of four,
for Bold Text (the Text contract, below, "Revision of 2026-11-18").

## Context

westron serves several products on several platforms, and its look is its own, not the pilot's (decisions/0006).
SF Pro and SF Symbols are licensed for Apple platforms only. The research is in `research_notes/type-and-icons.md`:

- which open fonts have Cyrillic, which the owner's products need;
- how systems pair a brand face with the system font;
- what bundling a font costs on each platform;
- which icon sets a product may build on.

## Decision

### Fonts

| Role | Font | License |
|---|---|---|
| Headings | Onest | SIL OFL 1.1 |
| Body text and controls | the system font: SF Pro on Apple, Adwaita Sans on GNOME, Roboto on Android, `system-ui` on the web | the platform's |
| Code, logs, identifiers | Geist Mono | SIL OFL 1.1 |

- **Brand face in headings only.** Body text and controls stay in the system font, so they read like the platform.
- **Static instances.** westron ships the weights it uses and the ones they take under Bold Text: Onest SemiBold,
  Bold and ExtraBold, Geist Mono Regular, SemiBold and Bold. They are cut from the variable fonts on Google Fonts (Onest 2.001, Geist Mono 1.701) with fontTools
  4.55.3 (`varLib.instancer`, names updated). Neither license reserves a font name, so the instances keep their names.
- **Names.** A font's PostScript name is its family without spaces and the weight's name: `Onest-Bold`,
  `GeistMono-Regular`. The Apple generator derives it from the token's family and weight.
- **Fallback.** A family token names the system family to fall back on (`["Onest", "system-ui"]`). Where the font is
  missing, the text is set in the system font, not in an arbitrary one.
- **On Apple.**
  - The fonts live in `WestronUI/Fonts`, each family with its license, about 600 KB in all.
  - They are registered for the process the first time a text role needs one, so a product sets up nothing.
  - A role becomes `Font.custom(_:size:relativeTo:)` with its text style, so it follows Dynamic Type.
  - If registration fails, the role uses the system font.
  - Under Bold Text a role in Onest or Geist Mono takes the instance one weight up (spec/components/text): a rule
    in the Apple adapter, not a token.
  - watchOS draws every role in the system font and does not register the fonts.
  - A test checks that every font a role names, and its Bold Text instance, is registered and draws Cyrillic.
- **Other platforms.** The web, GNOME and Android get the same fonts with their phases: a subset WOFF2 on the web, the
  font in the Flatpak and one CSS rule on GNOME, `res/font` on Android.

### Icons

- **Two sources.**
  - Standard actions and states use the platform's own icons: SF Symbols, Adwaita icons, Material Symbols. These
    include add, delete, search, share, close and the statuses.
  - Domain icons are westron's own set, drawn on one grid. The set starts from Lucide (ISC), with Tabler (MIT) for
    its gaps. Remix Icon is out: its 2026 license forbids building an icon set on it.
- **Names.** A westron name says what the glyph draws: `tray`, `sun`, `magnifier`. Products store these names, so a
  released name is never renamed or removed. The pilot's 32 names stay as they are. Four status glyphs are added:
  `checkCircleFill`, `xmarkCircleFill`, `exclamationTriangleFill`, `infoCircleFill`.
- **The registry.** `spec/icons/icons.yaml` maps each name to its glyph per platform. The Apple generator produces
  the icon enumeration and its SwiftUI adapter from it.
- **Apple.** On Apple a name maps to an SF Symbol available on iOS 17, macOS 14 and watchOS 10. A domain icon from
  westron's own set becomes a custom symbol. Converting the masters with SwiftDraw needs a spike first, with the
  first domain icon a product needs.

## Why

- **Onest.** The owner chose it on the specimens. It was one of the fonts with full Cyrillic that were shown: Inter,
  Geist, Onest, IBM Plex and Unbounded. Half of the fashionable grotesques have no Cyrillic: Mona Sans, Instrument
  Sans, Figtree, Bricolage, Google Sans Flex.
- **Headings only.** A brand face in headings with the system font for text is what Linear does and what the HIG
  allows. It costs one font and a few hundred kilobytes, not a whole UI out of tune with the platform.
- **Geist Mono.** It has Cyrillic and box-drawing characters, which logs and tables of code need. Commit Mono has no
  Cyrillic, and Martian Mono no box drawing.
- **System icons for standard actions.** People recognize them, and they follow the platform's weight and size.
  Domain icons are where a product's character shows, and no system set has them.

## Consequences

- The rule in `.claude/rules/apple.md` changes. A view takes a text role (`.textRole(.heading.large)`, or
  `Font(.body.regular)`) and never calls `Font.custom` or `Font.system` with a size of its own. A shipped font takes
  the size the platform gives its text style, so headings keep their proportion to the system font on the Mac.
- decisions/0007 lists the fonts under the SIL OFL.
- Updating a font means cutting the instances again with the command below ("Revision of 2026-11-18") and checking
  the catalog's `typography` and `typography-in-text` pages.
- The platform phases map the icon names: phase 6 (web) to westron's own set, phase 7 (GNOME) to Adwaita icons, phase 8
  (Android) to Material Symbols. The web has no platform icon set, so there westron's own set covers standard actions
  too. The first of these phases draws the domain icons on westron's grid.

## Revision of 2026-11-18

- **Six instances instead of four.** The owner approved the Text contract (#27, spec/components/text): with the
  system's Bold Text on, a role in Onest or Geist Mono moves one weight up, as the system font does by itself. Onest
  SemiBold goes to Bold and Bold to ExtraBold; Geist Mono Regular goes to SemiBold and SemiBold to Bold, the owner's
  choice for `code.strong`. Two of those weights were not shipped, so two instances are added: `Onest-ExtraBold.ttf`
  (800, 98,236 bytes) and `GeistMono-Bold.ttf` (700, 101,784 bytes), about 200 KB more, 600,508 bytes in all.
- **Why not tokens.** `font.weight` has no 800, and a Bold Text weight per role would be a second set of weights for
  one platform setting; the owner chose a rule in the Apple adapter (`Weight.boldTextStep` in
  `WestronUI/TokenAdapters.swift`).
- **How they are cut.** From the variable fonts of google/fonts, with fontTools 4.55.3:
  - `ofl/onest/Onest[wght].ttf`, Onest 2.001, last changed in commit 4c1db3a, SHA-256
    `966c5c29b4755da84b6854d5c21dd4eaa2420225d0e9874de602de176d4a9f31`;
  - `ofl/geistmono/GeistMono[wght].ttf`, Geist Mono 1.701, last changed in commit 9e25e2b, SHA-256
    `d00e590b8eb3a59acc329b2d044fd143ae935090b7da33199ebee27cc7de8196`.

  ```sh
  SOURCE_DATE_EPOCH=<seconds> python3 -m fontTools.varLib.instancer --update-name-table \
    -o Onest-ExtraBold.ttf "Onest[wght].ttf" wght=800
  ```

  and so for each instance at its weight (400, 600, 700, 800). `SOURCE_DATE_EPOCH` fixes `head.modified`, so a cut is
  byte for byte reproducible: with the stamps of the shipped files (1794776136 for Onest, 1794776137 for Geist Mono,
  2026-11-15) the command gives the four earlier instances identical to the committed ones, and with 1794960000
  (2026-11-18) the two new ones: SHA-256 `bec07d05c49846e54edd2cec21906c3412cee22ae28114640aad79f983cb71fb` for
  `Onest-ExtraBold.ttf`, `9a733e0d833fa746feba58c0a292b2da14164ac7ed23b62cfea1df3d3c975859` for `GeistMono-Bold.ttf`.
  The licenses, `Onest-OFL.txt` and `GeistMono-OFL.txt`, are the families' `OFL.txt` from the same directories,
  unchanged; they cover every instance of the family. Neither reserves a font name, so the
  instances keep `Onest-ExtraBold` and `GeistMono-Bold`.
- **watchOS** draws every role in the system font (spec/components/text), so it does not register the fonts. SwiftPM
  copies a target's resources for every platform alike, so the files are still in the watch's bundle.

## Note of 2026-12-06: the web's icon set (#42)

The owner decided, on the coordinating agent's recommendation, what "Icons" above and "Consequences" leave open for
the web, where no platform set exists and westron's own set covers every name. The body above is unchanged.

- **Lucide (ISC) first; Tabler (MIT) for the filled glyphs**, which Lucide does not draw; a glyph drawn by westron
  only where neither set has one that draws what the registry's description says. For each name, the glyph that draws
  that description and is closest to the name's SF Symbol: an outline name from Lucide, a `…Fill` name from Tabler's
  filled set. Both sets are one 24-unit grid; Lucide strokes at 2 units with round caps and joins, and Tabler's
  filled glyphs cut their marks at about the same width, so the set keeps one weight.
- **As built** (#42's first piece): `spec/icons/web/` holds a glyph for every name of the registry but `list`, from
  `lucide-static` 1.88.0 and `@tabler/icons` 3.55.0, the npm packages of the two projects; `sources.json` names each
  one's set and name there, and the ten of Lucide's that derive from Feather (MIT), as Lucide's license lists them. The
  SVGs are the sets' own, written on one line without their size, class and license comment, and Tabler's without
  its invisible bounding square; `tools/westron generate` refuses a glyph that holds a color other than
  `currentColor`, a style, a script, an event handler or a reference outside it.
- **`list` has no glyph on the web yet** and draws the registry's default, `bullets`. Its description, "lines of text,
  each after a round check box, the first one checked", is in neither set: Lucide's `list-todo` has a square box,
  unchecked, before a bare check mark, and its `list-checks` and Tabler's `list-check` have check marks with no box.
  It is the first glyph for westron to draw on the sets' grid.
- **One visible difference between the sets**: Tabler's filled circle is 20 units across, Lucide's outlined circle
  22 with its stroke, so `checkCircleFill` stands slightly smaller than `checkCircle` beside it.
- `expand` is Lucide's `maximize-2`, whose arrows point up-right and down-left; Apple's
  `arrow.up.left.and.arrow.down.right` points up-left and down-right. Both draw what the registry says, two diagonal
  arrows pointing away from each other; the glyph is taken as the set draws it, not mirrored.

## Note of 2026-12-07: the web's glyphs in the registry

The owner left to the coordinator where the web's name-to-glyph map lives, on 2026-12-06; the coordinator decided it,
and it is recorded as decided under the owner's standing delegation (CLAUDE.md), pending the owner's confirmation. The
body above and the note of 2026-12-06 are unchanged but for where the map is written.

- **The registry holds each icon's web glyph**, `web: <set>/<name>` beside `apple`: the set, `lucide` or `tabler`, and
  the glyph's path in the set's npm package below `icons/`, without `.svg` (`lucide/shopping-bag`,
  `tabler/filled/circle-check`). So one file answers what a name draws on each platform, as "The registry" above says
  it should. `list` is `web: none`, written out rather than left absent: neither set draws it, and the web draws the
  default there. The default itself is never `none`.
- **`spec/icons/web/sources.json` no longer names glyphs.** It keeps what the registry does not hold: each set's title,
  version, address, license and license file (`sets`), and a glyph's provenance where its set's license asks for one,
  the ten of Lucide's that derive from Feather (`notes`, by the registry's name). A second, hand-written copy of the
  map could drift from the first; a generated one would mix hand-written and generated parts in one file.
- **`tools/westron icons check` holds them together**: every icon that names a web glyph has its SVG,
  `spec/icons/web/<name>.svg`, and no other icon has one; every SVG is a registry icon's; each glyph's set is one of
  `sources.json`'s, with its license text beside it, and every set draws an icon; every note is on an icon with a web
  glyph; and `sources.json` has no other keys. `tools/westron generate` runs the same checks before it writes
  `icons.css`, whose notice it now builds from the registry and `sources.json` with the same text as before.
- The generated icon tables show the web glyph beside the SF Symbol: the agent context's `icons.md`, the
  documentation site's icons page built from it, and the Design System artifact's `icons.md`.

## Note of 2026-12-07: westron's own glyphs are deferred

"Consequences" above expected the first platform phase, phase 6 (web), to draw the domain icons on westron's grid.
Phase 6 closed on 2026-12-07 without westron's own glyphs, and the owner decided that day to defer them, together with
the patterns' web sections (#306), to no phase yet; issue #307 holds them. Until then the web draws Lucide's and
Tabler's glyphs, and `list`, which neither set draws, the registry's default (the notes of 2026-12-06 and 2026-12-07
above). The body above is unchanged.
