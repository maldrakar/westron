# Motion

Ten motions, named by what moves. The page has no table for them, so `components/bundle.css` declares them, three
properties a motion: its duration, its delay and its timing function, a spring sampled into `linear()` where the motion
is a spring. A transition of a prototype's own takes all three,
`transition: opacity var(--westron-motion-fade-duration) var(--westron-motion-fade-timing-function) var(--westron-motion-fade-delay)`,
and drops what moves under `prefers-reduced-motion: reduce`, keeping a fade. westron's components animate by themselves.

## `westron-motion-fade`

A change of color or opacity: a hover tint, a selection, a fade in or out. It has no spring and no bounce.

- `--westron-motion-fade-duration`: `200ms`
- `--westron-motion-fade-delay`: `0ms`
- `--westron-motion-fade-timing-function`: `cubic-bezier(0.25, 0.1, 0.25, 1)`

## `westron-motion-press`

A control answering a press: its tint, and its scale down to 98 %.

- `--westron-motion-press-duration`: `221ms`
- `--westron-motion-press-delay`: `0ms`
- `--westron-motion-press-timing-function`: `linear(0, 0.023, 0.0792, 0.1538, 0.2369, 0.3218, 0.4042, 0.4815, 0.5523, 0.616, 0.6724, 0.722, 0.765, 0.8021, 0.8339, 0.8611, 0.8841, 0.9035, 0.9198, 0.9335, 0.945, 0.9546, 0.9625, 0.9692, 0.9746, 0.9792, 0.9829, 0.986, 0.9885, 0.9906, 0.9923, 0.9937, 0.9949, 0.9958, 0.9966, 0.9972, 0.9978, 0.9982, 0.9985, 0.9988, 1)`

## `westron-motion-toggle`

A small thing changing place: a switch's thumb, a segmented control's selection, a checkbox.

- `--westron-motion-toggle-duration`: `334ms`
- `--westron-motion-toggle-delay`: `0ms`
- `--westron-motion-toggle-timing-function`: `linear(0, 0.0194, 0.0686, 0.1363, 0.2143, 0.2964, 0.3785, 0.4574, 0.5313, 0.5991, 0.6602, 0.7146, 0.7622, 0.8036, 0.8391, 0.8693, 0.8948, 0.9161, 0.9338, 0.9483, 0.9602, 0.9698, 0.9774, 0.9835, 0.9883, 0.992, 0.9948, 0.9969, 0.9985, 0.9996, 1.0004, 1.001, 1.0013, 1.0015, 1.0015, 1.0015, 1.0014, 1.0014, 1.0012, 1.0011, 1)`

## `westron-motion-check`

A check popping into a done task. A tactile spring with a visible overshoot.

- `--westron-motion-check-duration`: `473ms`
- `--westron-motion-check-delay`: `0ms`
- `--westron-motion-check-timing-function`: `linear(0, 0.0201, 0.0717, 0.1438, 0.2277, 0.3169, 0.4064, 0.4927, 0.5734, 0.6472, 0.7131, 0.771, 0.8209, 0.8633, 0.8986, 0.9277, 0.9511, 0.9696, 0.984, 0.9948, 1.0028, 1.0083, 1.0119, 1.014, 1.015, 1.0151, 1.0146, 1.0137, 1.0126, 1.0113, 1.0099, 1.0086, 1.0073, 1.0061, 1.005, 1.004, 1.0032, 1.0025, 1.0019, 1.0014, 1)`

## `westron-motion-move`

Something moving to a new place: a reordered row, a dropped item.

- `--westron-motion-move-duration`: `488ms`
- `--westron-motion-move-delay`: `0ms`
- `--westron-motion-move-timing-function`: `linear(0, 0.0212, 0.0748, 0.1487, 0.2336, 0.3226, 0.411, 0.4954, 0.5737, 0.6447, 0.7078, 0.7629, 0.8103, 0.8506, 0.8843, 0.9121, 0.9348, 0.9531, 0.9675, 0.9788, 0.9874, 0.9938, 0.9985, 1.0018, 1.0039, 1.0053, 1.006, 1.0063, 1.0062, 1.0059, 1.0055, 1.0049, 1.0044, 1.0038, 1.0033, 1.0028, 1.0023, 1.0019, 1.0016, 1.0013, 1)`

## `westron-motion-unfold`

A branch or section unfolding: a tactile spring curtain with a short visible rebound.

- `--westron-motion-unfold-duration`: `574ms`
- `--westron-motion-unfold-delay`: `0ms`
- `--westron-motion-unfold-timing-function`: `linear(0, 0.0294, 0.1036, 0.2051, 0.3198, 0.4375, 0.5508, 0.6546, 0.7461, 0.824, 0.8881, 0.9389, 0.9778, 1.0061, 1.0255, 1.0376, 1.044, 1.046, 1.0448, 1.0415, 1.0369, 1.0317, 1.0263, 1.021, 1.0162, 1.012, 1.0083, 1.0054, 1.003, 1.0011, 0.9998, 0.9989, 0.9983, 0.998, 0.9979, 0.9979, 0.9981, 0.9983, 0.9985, 0.9988, 1)`

## `westron-motion-fold`

A branch or section folding shut: quicker than unfolding, on an ease curve with no spring and no bounce.

- `--westron-motion-fold-duration`: `200ms`
- `--westron-motion-fold-delay`: `0ms`
- `--westron-motion-fold-timing-function`: `cubic-bezier(0.25, 0.1, 0.25, 1)`

## `westron-motion-enter`

Something appearing: a popover, a menu, an inserted row.

- `--westron-motion-enter-duration`: `488ms`
- `--westron-motion-enter-delay`: `0ms`
- `--westron-motion-enter-timing-function`: `linear(0, 0.0212, 0.0748, 0.1487, 0.2336, 0.3226, 0.411, 0.4954, 0.5737, 0.6447, 0.7078, 0.7629, 0.8103, 0.8506, 0.8843, 0.9121, 0.9348, 0.9531, 0.9675, 0.9788, 0.9874, 0.9938, 0.9985, 1.0018, 1.0039, 1.0053, 1.006, 1.0063, 1.0062, 1.0059, 1.0055, 1.0049, 1.0044, 1.0038, 1.0033, 1.0028, 1.0023, 1.0019, 1.0016, 1.0013, 1)`

## `westron-motion-leave`

Something leaving: a deleted row, a closing popover. Leaving is quicker than entering and does not bounce.

- `--westron-motion-leave-duration`: `200ms`
- `--westron-motion-leave-delay`: `0ms`
- `--westron-motion-leave-timing-function`: `cubic-bezier(0.3, 0, 1, 1)`

## `westron-motion-reveal`

A large surface appearing: a sheet, a side panel, an opened card.

- `--westron-motion-reveal-duration`: `667ms`
- `--westron-motion-reveal-delay`: `0ms`
- `--westron-motion-reveal-timing-function`: `linear(0, 0.0194, 0.0684, 0.136, 0.2138, 0.2958, 0.3777, 0.4566, 0.5305, 0.5983, 0.6594, 0.7137, 0.7614, 0.8028, 0.8384, 0.8687, 0.8942, 0.9156, 0.9334, 0.948, 0.9599, 0.9695, 0.9772, 0.9833, 0.9881, 0.9919, 0.9947, 0.9969, 0.9985, 0.9996, 1.0004, 1.0009, 1.0013, 1.0014, 1.0015, 1.0015, 1.0015, 1.0014, 1.0012, 1.0011, 1)`

<!-- Generated from tokens/westron.resolver.json by `tools/westron generate`. Do not edit: change the source and generate again (platforms/web/design-system/README.md). -->
