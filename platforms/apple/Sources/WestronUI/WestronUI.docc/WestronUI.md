# ``WestronUI``

<!-- Generated from spec/components, tokens/westron.resolver.json, platforms/apple/Sources/WestronUI/TokenAdapters.swift
and platforms/apple/Sources/WestronTokens by `tools/westron generate`. Do not edit: change the source and generate again
(decisions/0021). -->

westron's SwiftUI library: its styles on the system's controls, its own views where the system has none, and the SwiftUI
accessors of its tokens.

`import WestronUI` also gives the option enums of `WestronContract` and the token values of `WestronTokens`, which it
re-exports, so a view needs no other import. Under Topics, each component has an article, from its contract, with the
symbols of its call; below, the SwiftUI accessors of the tokens by kind, and the icons. Why westron looks and behaves as
it does, what each token is for, and the web library are on [westron's site](https://maldrakar.github.io/westron/).

## Token accessors

### Colors in SwiftUI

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

### Text roles in SwiftUI

- ``SwiftUICore/Font/init(_:)``
- ``SwiftUICore/View/textRole(_:)``
- ``SwiftUICore/Text/textRole(_:)``

### Lengths in SwiftUI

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

### Numbers in SwiftUI

- ``Swift/Double/opacity``
- ``Swift/Double/init(_:)``

### Motion in SwiftUI

- ``SwiftUICore/Animation/fade``
- ``SwiftUICore/Animation/press``
- ``SwiftUICore/Animation/toggle``
- ``SwiftUICore/Animation/check``
- ``SwiftUICore/Animation/move``
- ``SwiftUICore/Animation/enter``
- ``SwiftUICore/Animation/leave``
- ``SwiftUICore/Animation/reveal``
- ``SwiftUICore/Animation/init(_:)``

### Shadows in SwiftUI

- ``SwiftUICore/View/shadow(_:)``

### Themes in SwiftUI

- ``Westron/Theme/init(colorScheme:contrast:)``

### Icons in SwiftUI

- ``SwiftUICore/Image/init(_:)``
- ``SwiftUI/Label/init(_:icon:)-(LocalizedStringKey,Westron.Icon)``
- ``SwiftUI/Label/init(_:icon:)-(S,Westron.Icon)``
- ``Westron/Icon/systemName``

## Topics

### Essentials

- <doc:GettingStarted>

### Button

- <doc:Button-Component>
- ``ButtonVariant``
- ``ButtonSize``

### Checkbox

- <doc:Checkbox-Component>
- ``CheckboxVariant``
- ``Westron/Category``

### Chip

- <doc:Chip-Component>
- ``ChipVariant``
- ``Westron/Category``

### Disclosure

- <doc:Disclosure-Component>
- ``DisclosureVariant``

### Icon

- <doc:Icon-Component>
- ``Icon``
- ``Westron/Icon``

### IconTile

- <doc:IconTile-Component>
- ``IconTile``
- ``Westron/Icon``
- ``Westron/Category``

### ListRow

- <doc:ListRow-Component>
- ``ListRow``
- ``ListRowInsertionEdge``

### Rule

- <doc:Rule-Component>
- ``Rule``
- ``RuleAxis``
- ``RulePurpose``

### Surface

- <doc:Surface-Component>
- ``SurfaceVariant``

### Text

- <doc:Text-Component>
- ``Westron/TextRole``

### TextField

- <doc:TextField-Component>
- ``TextFieldVariant``
- ``TextFieldSize``
- ``Westron/Icon``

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
