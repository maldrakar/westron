# ``WestronUI``

<!-- Generated from spec/components, tokens/westron.resolver.json, platforms/apple/Sources/WestronUI/TokenAdapters.swift
and platforms/apple/Sources/WestronTokens by `tools/westron generate`. Do not edit: change the source and generate again
(decisions/0021). -->

westron's SwiftUI library: its styles on the system's controls, its own views where the system has none, and the SwiftUI
accessors of its tokens.

`import WestronUI` also gives the option enums of `WestronContract` and the token values of `WestronTokens`, which it
re-exports, so a view needs no other import. Below, each component has an article, from its contract, and the symbols of
its call; then come the token accessors by kind, and the icons. Why westron looks and behaves as it does, what each
token is for, and the web library are on [westron's site](https://maldrakar.github.io/westron/).

## Topics

### Essentials

- <doc:GettingStarted>

### Button

- <doc:Button-Component>
- ``SwiftUICore/View/buttonStyle(_:size:iconOnly:floating:)``
- ``SwiftUICore/View/loading(_:)``
- ``ButtonVariant``
- ``ButtonSize``

### Checkbox

- <doc:Checkbox-Component>
- ``SwiftUICore/View/toggleStyle(_:)-(CheckboxVariant)``
- ``SwiftUICore/View/category(_:)``
- ``SwiftUI/Toggle/init(isOn:accessibilityLabel:)-(Binding<Bool>,LocalizedStringKey)``
- ``SwiftUI/Toggle/init(isOn:accessibilityLabel:)-(Binding<Bool>,S)``
- ``CheckboxVariant``
- ``Westron/Category``

### Chip

- <doc:Chip-Component>
- ``SwiftUICore/View/toggleStyle(_:)-(ChipVariant)``
- ``SwiftUICore/View/buttonStyle(_:)``
- ``SwiftUICore/View/labelStyle(_:)``
- ``SwiftUICore/View/category(_:)``
- ``ChipVariant``
- ``Westron/Category``

### Disclosure

- <doc:Disclosure-Component>
- ``SwiftUICore/View/disclosureAlignsLeaves(_:)``
- ``SwiftUICore/View/disclosureGroupStyle(_:)``
- ``DisclosureVariant``

### Icon

- <doc:Icon-Component>
- ``Icon``
- ``Icon/init(_:)``
- ``Icon/init(_:label:)-(Westron.Icon,LocalizedStringKey)``
- ``Icon/init(_:label:)-(Westron.Icon,S)``
- ``Westron/Icon``

### IconTile

- <doc:IconTile-Component>
- ``IconTile``
- ``IconTile/init(_:)``
- ``IconTile/init(_:label:)-(Westron.Icon,LocalizedStringKey)``
- ``IconTile/init(_:label:)-(Westron.Icon,S)``
- ``SwiftUICore/View/category(_:)``
- ``Westron/Icon``
- ``Westron/Category``

### ListRow

- <doc:ListRow-Component>
- ``ListRow``
- ``ListRow/init(level:guides:action:title:subtitle:leading:trailing:)``
- ``ListRow/init(level:guides:title:subtitle:leading:trailing:)``
- ``SwiftUICore/View/insertionMark(_:level:)``
- ``SwiftUICore/View/selected(_:)``
- ``SwiftUICore/View/chosen(_:)``
- ``SwiftUICore/View/dropTarget(_:)``
- ``ListRowInsertionEdge``

### Rule

- <doc:Rule-Component>
- ``Rule``
- ``Rule/init(axis:purpose:)``
- ``Rule/init(_:)-(LocalizedStringKey)``
- ``Rule/init(_:)-(S)``
- ``RuleAxis``
- ``RulePurpose``

### Surface

- <doc:Surface-Component>
- ``SwiftUICore/View/surface(_:outlined:)``
- ``SurfaceVariant``

### Text

- <doc:Text-Component>
- ``SwiftUICore/View/textRole(_:)``
- ``SwiftUICore/Text/textRole(_:)``
- ``Westron/TextRole``

### TextField

- <doc:TextField-Component>
- ``SwiftUICore/View/textFieldStyle(_:size:leadingIcon:trailingIcon:)``
- ``TextFieldVariant``
- ``TextFieldSize``
- ``Westron/Icon``

### Colors

- ``Westron/Color``
- ``Westron/RGB``
- ``SwiftUICore/Color/init(_:)-(Westron.Color)``
- ``SwiftUICore/Color/init(_:)-(Westron.RGB)``
- ``SwiftUICore/View/foregroundStyle(_:)``
- ``SwiftUICore/View/background(_:ignoresSafeAreaEdges:)``
- ``SwiftUICore/View/background(_:in:fillStyle:)``
- ``SwiftUICore/View/tint(_:)``
- ``SwiftUICore/Text/foregroundStyle(_:)``
- ``SwiftUICore/Shape/fill(_:style:)``
- ``SwiftUICore/Shape/stroke(_:lineWidth:)``
- ``SwiftUICore/Shape/stroke(_:style:)``
- ``SwiftUICore/InsettableShape/strokeBorder(_:lineWidth:)``
- ``SwiftUICore/InsettableShape/strokeBorder(_:style:)``

### List colors

- ``Westron/Category``

### Text roles

- ``Westron/TextRole``
- ``SwiftUICore/Font/init(_:)``
- ``SwiftUICore/View/textRole(_:)``
- ``SwiftUICore/Text/textRole(_:)``

### Lengths

- ``Westron/Dimension``
- ``CoreFoundation/CGFloat/radius25``
- ``CoreFoundation/CGFloat/radius50``
- ``CoreFoundation/CGFloat/radius75``
- ``CoreFoundation/CGFloat/radius100``
- ``CoreFoundation/CGFloat/radius150``
- ``CoreFoundation/CGFloat/radius200``
- ``CoreFoundation/CGFloat/radius300``
- ``CoreFoundation/CGFloat/radius400``
- ``CoreFoundation/CGFloat/radius``
- ``CoreFoundation/CGFloat/space25``
- ``CoreFoundation/CGFloat/space50``
- ``CoreFoundation/CGFloat/space75``
- ``CoreFoundation/CGFloat/space100``
- ``CoreFoundation/CGFloat/space125``
- ``CoreFoundation/CGFloat/space150``
- ``CoreFoundation/CGFloat/space200``
- ``CoreFoundation/CGFloat/space250``
- ``CoreFoundation/CGFloat/space300``
- ``CoreFoundation/CGFloat/space400``
- ``CoreFoundation/CGFloat/space500``
- ``CoreFoundation/CGFloat/space600``
- ``CoreFoundation/CGFloat/space800``
- ``CoreFoundation/CGFloat/space``
- ``CoreFoundation/CGFloat/stroke``
- ``CoreFoundation/CGFloat/size``
- ``CoreFoundation/CGFloat/init(_:)``

### Numbers

- ``Westron/Number``
- ``Swift/Double/opacity``
- ``Swift/Double/init(_:)``

### Motion

- ``Westron/Transition``
- ``SwiftUICore/Animation/fade``
- ``SwiftUICore/Animation/press``
- ``SwiftUICore/Animation/toggle``
- ``SwiftUICore/Animation/check``
- ``SwiftUICore/Animation/move``
- ``SwiftUICore/Animation/enter``
- ``SwiftUICore/Animation/leave``
- ``SwiftUICore/Animation/reveal``
- ``SwiftUICore/Animation/init(_:)``

### Shadows

- ``Westron/Shadow``
- ``SwiftUICore/View/shadow(_:)``

### Themes

- ``Westron/Theme``
- ``Westron/Theme/init(colorScheme:contrast:)``

### Icons

- ``Westron/Icon``
- ``SwiftUICore/Image/init(_:)``
- ``SwiftUI/Label/init(_:icon:)-(LocalizedStringKey,Westron.Icon)``
- ``SwiftUI/Label/init(_:icon:)-(S,Westron.Icon)``
- ``Westron/Icon/systemName``
