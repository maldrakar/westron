# ``WestronTokens``

<!-- Generated from tokens/westron.resolver.json and platforms/apple/Sources/WestronTokens by `tools/westron generate`.
Do not edit: change the source and generate again (decisions/0021). -->

westron's token values and icon names as plain Swift, with no imports, for a product's shared code and its WebAssembly
build.

It imports nothing, not even Foundation, so it builds wherever a product's shared code does, for WebAssembly and Linux
too. `WestronUI` re-exports it and adds the SwiftUI side: the colors and text roles as SwiftUI takes them, the lengths,
numbers and motions as `CGFloat`, `Double` and `Animation` statics.

## Topics

### Colors

- ``Westron/Color``
- ``Westron/RGB``

### List colors

- ``Westron/Category``

### Text roles

- ``Westron/TextRole``

### Lengths

- ``Westron/Dimension``

### Numbers

- ``Westron/Number``

### Motion

- ``Westron/Transition``

### Shadows

- ``Westron/Shadow``

### Themes

- ``Westron/Theme``

### Icons

- ``Westron/Icon``
