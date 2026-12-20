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

- ``SwiftUICore/Color/init(_:)-(Westron.Color)``, of `Color`, taking `Westron.Color`
- ``SwiftUICore/Color/init(_:)-(Westron.RGB)``, of `Color`, taking `Westron.RGB`
- ``SwiftUICore/View/foregroundStyle(_:)``, on `View`
- ``SwiftUICore/View/background(_:ignoresSafeAreaEdges:)``, on `View`
- ``SwiftUICore/View/background(_:in:fillStyle:)``, on `View`
- ``SwiftUICore/View/tint(_:)``, on `View`
- ``SwiftUICore/Text/foregroundStyle(_:)``, on `Text`
- ``SwiftUICore/Shape/fill(_:style:)``, on `Shape`
- ``SwiftUICore/Shape/stroke(_:lineWidth:)``, on `Shape`
- ``SwiftUICore/Shape/stroke(_:style:)``, on `Shape`
- ``SwiftUICore/InsettableShape/strokeBorder(_:lineWidth:)``, on `InsettableShape`
- ``SwiftUICore/InsettableShape/strokeBorder(_:style:)``, on `InsettableShape`

### Text roles in SwiftUI

- ``SwiftUICore/Font/init(_:)``, of `Font`
- ``SwiftUICore/View/textRole(_:)``, on `View`
- ``SwiftUICore/Text/textRole(_:)``, on `Text`

### Lengths in SwiftUI

- ``CoreFoundation/CGFloat/radius25``, on `CGFloat`
- ``CoreFoundation/CGFloat/radius50``, on `CGFloat`
- ``CoreFoundation/CGFloat/radius75``, on `CGFloat`
- ``CoreFoundation/CGFloat/radius100``, on `CGFloat`
- ``CoreFoundation/CGFloat/radius150``, on `CGFloat`
- ``CoreFoundation/CGFloat/radius200``, on `CGFloat`
- ``CoreFoundation/CGFloat/radius300``, on `CGFloat`
- ``CoreFoundation/CGFloat/radius400``, on `CGFloat`
- ``CoreFoundation/CGFloat/radius``, on `CGFloat`
- ``CoreFoundation/CGFloat/space25``, on `CGFloat`
- ``CoreFoundation/CGFloat/space50``, on `CGFloat`
- ``CoreFoundation/CGFloat/space75``, on `CGFloat`
- ``CoreFoundation/CGFloat/space100``, on `CGFloat`
- ``CoreFoundation/CGFloat/space125``, on `CGFloat`
- ``CoreFoundation/CGFloat/space150``, on `CGFloat`
- ``CoreFoundation/CGFloat/space200``, on `CGFloat`
- ``CoreFoundation/CGFloat/space250``, on `CGFloat`
- ``CoreFoundation/CGFloat/space300``, on `CGFloat`
- ``CoreFoundation/CGFloat/space400``, on `CGFloat`
- ``CoreFoundation/CGFloat/space500``, on `CGFloat`
- ``CoreFoundation/CGFloat/space600``, on `CGFloat`
- ``CoreFoundation/CGFloat/space800``, on `CGFloat`
- ``CoreFoundation/CGFloat/space``, on `CGFloat`
- ``CoreFoundation/CGFloat/stroke``, on `CGFloat`
- ``CoreFoundation/CGFloat/size``, on `CGFloat`
- ``CoreFoundation/CGFloat/init(_:)``, of `CGFloat`

### Numbers in SwiftUI

- ``Swift/Double/opacity``, on `Double`
- ``Swift/Double/init(_:)``, of `Double`

### Motion in SwiftUI

- ``SwiftUICore/Animation/fade``, on `Animation`
- ``SwiftUICore/Animation/press``, on `Animation`
- ``SwiftUICore/Animation/toggle``, on `Animation`
- ``SwiftUICore/Animation/check``, on `Animation`
- ``SwiftUICore/Animation/move``, on `Animation`
- ``SwiftUICore/Animation/unfold``, on `Animation`
- ``SwiftUICore/Animation/fold``, on `Animation`
- ``SwiftUICore/Animation/enter``, on `Animation`
- ``SwiftUICore/Animation/leave``, on `Animation`
- ``SwiftUICore/Animation/reveal``, on `Animation`
- ``SwiftUICore/Animation/init(_:)``, of `Animation`

### Shadows in SwiftUI

- ``SwiftUICore/View/shadow(_:)``, on `View`

### Themes in SwiftUI

- ``Westron/Theme/init(colorScheme:contrast:)``, of `Westron.Theme`

### Icons in SwiftUI

- ``SwiftUICore/Image/init(_:)``, of `Image`
- ``SwiftUI/Label/init(_:icon:)-(LocalizedStringKey,Westron.Icon)``, of `Label`, taking
  `LocalizedStringKey, Westron.Icon`
- ``SwiftUI/Label/init(_:icon:)-(S,Westron.Icon)``, of `Label`, taking `S, Westron.Icon`
- ``Westron/Icon/systemName``, on `Westron.Icon`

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
