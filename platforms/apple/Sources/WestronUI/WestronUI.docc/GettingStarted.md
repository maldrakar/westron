# Adding the package

<!-- Generated from platforms/apple/README.md by `tools/westron generate`. Do not edit: change the source and generate
again (decisions/0021). -->

How a product adds westron's Swift package, and which of its three libraries each part of the product imports.

```swift
.package(url: "https://github.com/maldrakar/westron", from: "0.1.0")
// …
.product(name: "WestronUI", package: "westron")         // views
.product(name: "WestronTokens", package: "westron")     // shared code that must not import SwiftUI: token values,
                                                        // Westron.Icon, Westron.Category
.product(name: "WestronContract", package: "westron")   // shared code too: the option enums (ButtonVariant, RuleAxis)
```

A product's model in shared code keeps westron's vocabulary, never raw values: the option enums of `WestronContract`
and the `Westron.Icon` and `Westron.Category` of `WestronTokens`, not a size, a color or a font. A view that imports
`WestronUI` passes them on as they are, since `WestronUI` re-exports both modules (decisions/0017):

```swift
import WestronContract   // shared code: no SwiftUI
import WestronTokens

struct ListStyle: Sendable {   // what the product's model keeps of a list's look
    var color: Westron.Category
    var icon: Westron.Icon
    var action: ButtonVariant
}
```
