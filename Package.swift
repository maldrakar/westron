// swift-tools-version: 6.2
import PackageDescription

// The manifest lives at the root because SwiftPM takes a remote package only from the repository root,
// and its versions from the repository tags. The sources are in platforms/apple/ (decisions/0005, 0008).
let package = Package(
    name: "Westron",
    // The language of the strings westron writes, such as a button's "Loading" (WestronUI/Localizable.xcstrings).
    // Which other languages westron ships is the owner's decision.
    defaultLocalization: "en",
    // The minimum matches the todo-app pilot (decisions/0006, 0008).
    platforms: [.iOS(.v17), .macOS(.v14), .watchOS(.v10)],
    products: [
        // westron's token values as plain Swift, with no SwiftUI and no Foundation: for a product's shared code,
        // which may build for WebAssembly and Linux (decisions/0006, 0010).
        .library(name: "WestronTokens", targets: ["WestronTokens"]),
        // The contracts' vocabulary: the option enums the component contracts give (ButtonVariant, ButtonSize, …), as
        // plain Swift with no imports at all, for a product's shared code, whose models name westron's options and
        // cannot import SwiftUI (decisions/0017). WestronUI re-exports it.
        .library(name: "WestronContract", targets: ["WestronContract"]),
        // westron styles and components, and the SwiftUI accessors of the tokens. Products depend on it; it re-exports
        // WestronTokens and WestronContract.
        .library(name: "WestronUI", targets: ["WestronUI"]),
        // Catalog entries, their host and snapshots. Only the catalog app depends on it,
        // in platforms/apple/Catalog; the product exists because an Xcode project sees a package only through
        // its products.
        .library(name: "WestronCatalog", targets: ["WestronCatalog"]),
        // The raw-values lint's core, for westron's own tools (tools/ depends on it by path, for `tools/westron lint
        // raw-values` and the lint's tests), not for a product's code: a product runs the lint through the plugin.
        .library(name: "WestronLint", targets: ["WestronLint"]),
        // `swift package westron-lint` in a package that depends on westron directly: the raw-values lint of the
        // revision it pins, over the paths its westron-lint.json lists (decisions/0019). SwiftPM builds its executable
        // only when the command runs; the plugin's one source file it compiles on every build of a dependent package.
        .plugin(name: "WestronLintPlugin", targets: ["WestronLintPlugin"]),
    ],
    targets: [
        // Generated/ is written by `tools/westron generate` from tokens/westron.resolver.json.
        .target(
            name: "WestronTokens",
            path: "platforms/apple/Sources/WestronTokens"
        ),
        // Generated/ is written by `tools/westron generate` from spec/components/; nothing else is declared there
        // (`tools/westron lint api-parity`).
        .target(
            name: "WestronContract",
            path: "platforms/apple/Sources/WestronContract"
        ),
        // Generated/ and Tokens.xcassets are written by `tools/westron generate`. Fonts/ holds the fonts westron
        // ships, each with its license (decisions/0011). Localizable.xcstrings holds the strings westron's components
        // show or announce.
        .target(
            name: "WestronUI",
            dependencies: ["WestronTokens", "WestronContract"],
            path: "platforms/apple/Sources/WestronUI",
            resources: [.process("Tokens.xcassets"), .copy("Fonts"), .process("Localizable.xcstrings")]
        ),
        .target(
            name: "WestronCatalog",
            dependencies: ["WestronUI"],
            path: "platforms/apple/Sources/WestronCatalog"
        ),
        // The raw-values lint: its rules, picked by file extension, the file walk and westron-lint.json. Foundation
        // only, so it builds wherever Swift does; its tests are in tools/, which run on Linux too.
        .target(
            name: "WestronLint",
            path: "platforms/apple/Sources/WestronLint"
        ),
        .executableTarget(
            name: "westron-lint",
            dependencies: ["WestronLint"],
            path: "platforms/apple/Sources/westron-lint"
        ),
        .plugin(
            name: "WestronLintPlugin",
            capability: .command(
                intent: .custom(
                    verb: "westron-lint",
                    description: "No raw values in UI code: checks the paths westron-lint.json lists"
                )
            ),
            dependencies: ["westron-lint"],
            path: "platforms/apple/Plugins/WestronLintPlugin"
        ),
        .testTarget(
            name: "WestronUITests",
            dependencies: ["WestronUI"],
            path: "platforms/apple/Tests/WestronUITests"
        ),
        .testTarget(
            name: "WestronCatalogTests",
            dependencies: ["WestronCatalog"],
            path: "platforms/apple/Tests/WestronCatalogTests"
        ),
        // The snapshot matrix rendered in-process on macOS (#92); skipped unless WESTRON_SNAPSHOTS is set, which
        // tools/apple/snapshot-matrix.sh does. The catalog's CatalogSnapshotTests compiles the same folder for iOS,
        // hosted by the catalog app.
        .testTarget(
            name: "WestronSnapshotTests",
            dependencies: ["WestronCatalog", "WestronUI"],
            path: "platforms/apple/Tests/WestronSnapshotTests"
        ),
    ],
    swiftLanguageModes: [.v6]
)
