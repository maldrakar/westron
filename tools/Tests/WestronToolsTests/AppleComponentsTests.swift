import Foundation
import Testing
import WestronTools

/// A contract with the parts the API generator reads; each test replaces some of them.
private func contractYAML(
    id: String = "button",
    status: String = "approved",
    options: String = """
      variant: { type: enum, values: [primary, secondary], description: Every use names its variant. }
      size: { type: enum, values: [s, m, l], default: m }
      role: { type: enum, values: [default, destructive], default: default }
      iconOnly: { type: bool, default: false, description: Only the icon. The label stays accessible. }
    """,
    states: String = "[hover, pressed, loading]",
    apple: String = """
        strategy: style-on-system-control
        base: SwiftUI.Button
        systemOptions: { role: SwiftUI.ButtonRole }
        watchos:
          options: { size: [m] }
          fallback: { size: m }
          states: [pressed, loading]
    """
) -> String {
    """
    id: \(id)
    status: \(status)
    consumers: [todo-app/list-screen]
    options:
    \(options)
    states: \(states)
    accessibility: { role: button }
    platforms:
      apple:
    \(apple)
      web: { status: planned }
      linux: { status: planned }
      android: { status: planned }

    """
}

private let source = "spec/components/button/button.spec.yaml"

/// An Apple entry with no system options and no restrictions.
private let plainApple = """
            strategy: style-on-system-control
            base: SwiftUI.Button
    """

/// The generated file for a contract, or nil when the generator skips it.
private func generated(_ yaml: String) throws -> GeneratedFile? {
    try AppleComponents.file(for: ComponentContract(yaml: yaml, source: source), source: source)
}

/// Both generated files for a contract, joined: its vocabulary in WestronContract and its SwiftUI side in WestronUI.
private func swift(_ yaml: String) throws -> String {
    try generatedText(ComponentContract(yaml: yaml, source: source), source: source)
}

/// The generator over contracts by id, each in `<directory>/<id>/<id>.spec.yaml` of a fresh directory, which is
/// removed after `body`.
private func withGenerator<T>(_ contracts: [String: String], _ body: (AppleComponents) throws -> T) throws -> T {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(
        "westron-components-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    for (id, yaml) in contracts {
        let folder = directory.appendingPathComponent(id)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try yaml.write(to: folder.appendingPathComponent("\(id).spec.yaml"), atomically: true, encoding: .utf8)
    }
    return try body(
        AppleComponents(
            directory: directory.path,
            schemaFile: repositoryRoot.appendingPathComponent(ContractSchema.defaultFile).path,
            resolverFile: repositoryRoot.appendingPathComponent(TokenCheck.defaultResolver).path))
}

/// What the generator writes for contracts by id.
private func generate(_ contracts: [String: String]) throws -> [GeneratedFile] {
    try withGenerator(contracts) { try $0.run() }
}

/// The problems generation throws for contracts by id, or nil when it generates.
private func generationProblems(_ contracts: [String: String]) throws -> [ContractProblem]? {
    do {
        _ = try generate(contracts)
        return nil
    } catch let error as AppleComponents.Problems {
        return error.problems
    }
}

/// The message of the problem generation throws.
private func failure(_ yaml: String) -> String? {
    do {
        _ = try generated(yaml)
        return nil
    } catch {
        return "\(error)"
    }
}

@Suite("Apple component API generator")
struct AppleComponentsTests {
    @Test("a Button-shaped contract generates its enums, the overload, the controlSize mapping, fallbacks and states")
    func wholeFile() throws {
        let file = try #require(try generated(contractYAML()))
        #expect(file.path == "platforms/apple/Sources/WestronUI/Generated/Button+Contract.swift")
        #expect(file.contents == Self.button)
        let vocabulary = try #require(
            try AppleComponents.contractFile(
                for: ComponentContract(yaml: contractYAML(), source: source), source: source))
        #expect(vocabulary.path == "platforms/apple/Sources/WestronContract/Generated/Button+Contract.swift")
        #expect(vocabulary.contents == Self.buttonVocabulary)
    }

    @Test("WestronContract's file imports nothing, not even Foundation, and declares nothing but the enums")
    func vocabularyImportsNothing() throws {
        let contracts = try ContractCheck.files(in: repositoryRoot.appendingPathComponent("spec/components").path)
        var checked = 0
        for file in contracts {
            let relative = "spec/components/" + file.split(separator: "/").suffix(2).joined(separator: "/")
            let contract = try ComponentContract(yaml: String(contentsOfFile: file, encoding: .utf8), source: relative)
            guard let vocabulary = try AppleComponents.contractFile(for: contract, source: relative) else { continue }
            checked += 1
            let lines = vocabulary.contents.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            #expect(!lines.contains { $0.hasPrefix("import ") || $0.hasPrefix("@_exported") }, "\(relative)")
            let declarations = lines.filter { !$0.hasPrefix("//") && !$0.hasPrefix("#") && $0 != "}" }
                .filter { !$0.isEmpty && !$0.hasPrefix("case ") }
            #expect(
                declarations.allSatisfy {
                    $0.hasPrefix("public enum ") && $0.hasSuffix(": String, CaseIterable, Sendable {")
                },
                "\(relative): \(declarations)")
        }
        #expect(checked == 8, "Button, Checkbox, Chip, Disclosure, ListRow, Rule, Surface and TextField have enums")
    }

    @Test("names: <Component><Option> in UpperCamelCase, cases the values as written, a keyword in backticks")
    func names() throws {
        let contents = try swift(
            contractYAML(
                id: "list-row",
                options: """
                      emphasisLevel: { type: enum, values: [default, strongerStill], default: default }
                    """,
                states: "[]", apple: plainApple))
        #expect(contents.contains("public enum ListRowEmphasisLevel: String, CaseIterable, Sendable {"))
        #expect(contents.contains("    case `default`\n    case strongerStill\n"))
        #expect(contents.contains("Applies westron's ListRow style"))
        #expect(contents.contains("listRowStyle") == false, "the modifier comes from the base control")
        #expect(
            contents.contains(
                "    public func buttonStyle(emphasisLevel: ListRowEmphasisLevel = .default) -> some View {\n"
                    + "        buttonStyle(ListRowVariantStyle(emphasisLevel: emphasisLevel))\n"))
        #expect(!contents.contains("enum ListRowState"), "no states, no state enum")
    }

    @Test("the variant has no default, so it is a required unlabeled argument; other options are labeled")
    func optionsWithoutDefault() throws {
        let contents = try swift(
            contractYAML(
                options: """
                      tone: { type: enum, values: [calm, loud] }
                      variant: { type: enum, values: [primary, secondary], default: secondary }
                      density: { type: enum, values: [tight, loose], default: loose }
                    """, apple: plainApple))
        #expect(
            contents.contains(
                """
                    public func buttonStyle(
                        _ variant: ButtonVariant = .secondary, tone: ButtonTone, density: ButtonDensity = .loose
                    ) -> some View {

                """), "a signature longer than a line puts its parameters on a line of their own")
        #expect(
            contents.contains(
                """
                        let style = ButtonVariantStyle(tone: tone, variant: variant, density: density)
                        #if os(watchOS)
                            return buttonStyle(style)
                        #else
                            return buttonStyle(style).menuStyle(ButtonMenuVariantStyle(style))
                        #endif
                """))
        #expect(try swift(contractYAML()).contains("buttonStyle(_ variant: ButtonVariant, size: ButtonSize? = nil"))
    }

    @Test("a bool option is a labeled Bool with the contract's default")
    func boolOption() throws {
        #expect(try swift(contractYAML()).contains("iconOnly: Bool = false) -> some View {"))
        let yaml = contractYAML().replacingOccurrences(
            of: "iconOnly: { type: bool, default: false", with: "iconOnly: { type: bool, default: true")
        #expect(try swift(yaml).contains("iconOnly: Bool = true) -> some View {"))
    }

    @Test(
        "an option in systemOptions gets no enum and no argument; without the field, ButtonRole would shadow SwiftUI's")
    func systemOptions() throws {
        let contents = try swift(contractYAML())
        #expect(!contents.contains("ButtonRole:"))
        #expect(!contents.contains("role:"))
        #expect(contents.contains("The option `role` is the system's own `SwiftUI.ButtonRole`"))
        let without = contractYAML().replacingOccurrences(
            of: "systemOptions: { role: SwiftUI.ButtonRole }", with: "")
        #expect(
            failure(without)
                == "spec/components/button/button.spec.yaml: options.role: ButtonRole would shadow SwiftUI's ButtonRole: "
                + "if the option is the system's own API on Apple, name it in platforms.apple.systemOptions "
                + "(spec/conventions.md); otherwise rename the option")
        // The field, not the name, decides: another option given to the system disappears too.
        let iconOnly = contractYAML().replacingOccurrences(
            of: "{ role: SwiftUI.ButtonRole }", with: "{ role: SwiftUI.ButtonRole, iconOnly: SwiftUI.LabelStyle }")
        #expect(!(try swift(iconOnly)).contains("iconOnly: Bool"))
        let unknown = contractYAML().replacingOccurrences(of: "{ role: SwiftUI.ButtonRole }", with: "{ kind: X }")
        #expect(failure(unknown)?.contains("platforms.apple.systemOptions.kind: no option kind") == true)
    }

    @Test("a value an OS drops draws its fallback there; Apple's fallback first, then the OS's")
    func fallbacks() throws {
        #expect(
            try swift(contractYAML()).contains(
                """
                    var offered: ButtonSize {
                        #if os(watchOS)
                            switch self {
                            case .s: return .m
                            case .m: return .m
                            case .l: return .m
                            }
                        #else
                            return self
                        #endif
                    }
                """))
        let chained = contractYAML(
            apple: """
                    strategy: style-on-system-control
                    base: SwiftUI.Button
                    systemOptions: { role: SwiftUI.ButtonRole }
                    options: { size: [s, m] }
                    fallback: { size: m }
                    macos:
                      options: { size: [s] }
                      fallback: { size: { m: s } }
                """)
        let contents = try swift(chained)
        #expect(contents.contains("on macOS, m → s, l → s; on watchOS, l → m"))
        #expect(contents.contains("on iOS, l → m; on macOS, m → s, l → s; on watchOS, l → m"))
        #expect(contents.contains("        #if os(iOS)\n"))
        #expect(contents.contains("        #elseif os(macOS)\n"))
        #expect(contents.contains("        #elseif os(watchOS)\n"))
        #expect(contents.contains("            case .l: return .s\n"))
        // The chain spec check enforces: Apple turns s into l, and watchOS l into m, so s draws m on watchOS.
        let throughApple = contractYAML(
            apple: """
                    strategy: style-on-system-control
                    base: SwiftUI.Button
                    systemOptions: { role: SwiftUI.ButtonRole }
                    options: { size: [m, l] }
                    fallback: { size: l }
                    watchos:
                      options: { size: [m] }
                      fallback: { size: { l: m } }
                """)
        #expect(try swift(throughApple).contains("on iOS, s → l; on macOS, s → l; on watchOS, s → m, l → m."))
        let missing = contractYAML().replacingOccurrences(of: "fallback: { size: m }", with: "")
        #expect(failure(missing)?.contains("platforms.apple.watchos.options.size: drops s with no fallback") == true)
    }

    @Test("controlSize maps mini and small to s, regular to the default, large and extraLarge to l")
    func controlSize() throws {
        #expect(
            try swift(contractYAML()).contains(
                """
                        case .mini: self = .s
                        case .small: self = .s
                        case .regular: self = .m
                        case .large: self = .l
                        case .extraLarge: self = .l
                        @unknown default: self = .m
                """))
        // A size the contract lacks takes the default, so removing a size reaches the hand-written switch.
        let noLarge = contractYAML().replacingOccurrences(
            of: "values: [s, m, l], default: m", with: "values: [s, m], default: m"
        )
        .replacingOccurrences(of: "options: { size: [m] }", with: "")
        .replacingOccurrences(of: "fallback: { size: m }", with: "")
        #expect(!noLarge.contains("size: [m]"))
        #expect(try swift(noLarge).contains("        case .large: self = .m\n        case .extraLarge: self = .m\n"))
        let noDefault = contractYAML().replacingOccurrences(
            of: "values: [s, m, l], default: m", with: "values: [s, m, l]")
        #expect(failure(noDefault)?.contains("options.size: the size needs a default") == true)
    }

    @Test("the declared states, with the ones an OS does not enter")
    func states() throws {
        let contents = try swift(contractYAML())
        #expect(contents.contains("enum ButtonState: String, CaseIterable, Sendable {\n    case hover\n"))
        #expect(contents.contains("            case .hover: return false\n            case .pressed: return true\n"))
        #expect(contents.contains("Not entered: on watchOS, hover"))
    }

    @Test("drafts, own components and a planned Apple are skipped")
    func skipped() throws {
        #expect(try generated(contractYAML(status: "draft")) == nil)
        #expect(try generated(contractYAML(status: "stable")) != nil)
        #expect(try generated(contractYAML(apple: "        strategy: own-component")) == nil)
        #expect(try generated(contractYAML(apple: "        status: planned")) == nil)
    }

    @Test("the same contracts give the same bytes; files come in the contracts' sorted order")
    func deterministic() throws {
        let toggle = contractYAML(id: "toggle").replacingOccurrences(
            of: "values: [primary, secondary]", with: "values: [filled, outlined]")
        let contracts = [
            "toggle": toggle, "button": contractYAML(), "chip": contractYAML(id: "chip", status: "draft"),
        ]
        try withGenerator(contracts) { generator in
            let first = try generator.run()
            #expect(
                first.map(\.path)
                    == ["Button", "Toggle"].flatMap { name in
                        [AppleComponents.contractDirectory, AppleComponents.outputDirectory].map {
                            "\($0)/\(name)+Contract.swift"
                        }
                    })
            #expect(try generator.run() == first)
            #expect(
                generator.ownedDirectories == [
                    "platforms/apple/Sources/WestronUI/Generated", "platforms/apple/Sources/WestronContract/Generated",
                ])
        }
    }

    @Test("a contract that fails the schema fails generation")
    func invalidContract() throws {
        #expect(throws: AppleComponents.Problems.self) { try generate(["button": contractYAML(status: "ready")]) }
    }

    @Test("a contract that passes the schema but breaks spec check's rules fails generation with the same problems")
    func rulesBeforeGeneration() throws {
        // A binding by value that leaves l without a token, and a token that does not exist.
        let yaml = contractYAML().replacingOccurrences(
            of: "accessibility:",
            with: "tokens:\n  container.radius: { s: radius.control, m: radius.nothing }\naccessibility:")
        let problems = try #require(try generationProblems(["button": yaml]))
        #expect(problems.contains { $0.place == "tokens.container.radius" && $0.message.hasPrefix("no token for l") })
        #expect(
            problems.contains {
                $0.place == "tokens.container.radius.m" && $0.message == "no token radius.nothing in tokens/"
            })
        // The base spec check rejects: a control whose system styles are unknown is not generated either.
        let slider = contractYAML().replacingOccurrences(of: "base: SwiftUI.Button", with: "base: SwiftUI.Slider")
        #expect(
            try #require(try generationProblems(["button": slider])).contains {
                $0.place == "platforms.apple.base" && $0.message.contains("SwiftUI.Slider")
            })
    }

    @Test("a generated name that is any public SwiftUI type fails generation, not only the base control's")
    func swiftUIShadowing() throws {
        let order = contractYAML(
            id: "menu",
            options: """
                  variant: { type: enum, values: [primary, secondary] }
                  order: { type: enum, values: [fixed, priority], default: fixed }
                """, apple: plainApple)
        #expect(
            failure(order)
                == "spec/components/button/button.spec.yaml: options.order: MenuOrder would shadow SwiftUI's MenuOrder: "
                + "if the option is the system's own API on Apple, name it in platforms.apple.systemOptions "
                + "(spec/conventions.md); otherwise rename the option")
        let toggleStyle = contractYAML(
            options: """
                  variant: { type: enum, values: [primary, secondary] }
                  toggleStyle: { type: enum, values: [switch, check], default: switch }
                """, apple: plainApple)
        #expect(failure(toggleStyle)?.contains("ButtonToggleStyle would shadow SwiftUI's ButtonToggleStyle") == true)
    }

    @Test("a value or state Swift cannot use as a case fails generation")
    func unusableCases() throws {
        let initValue = contractYAML(
            options: "  variant: { type: enum, values: [primary, secondary, init] }", apple: plainApple)
        #expect(failure(initValue)?.contains("options.variant.values: init cannot be a value") == true)
        #expect(
            failure(contractYAML(states: "[hover, self]"))?.contains("states: self cannot be a state") == true)
    }

    @Test("a base control without a style modifier fails generation instead of calling a modifier that does not exist")
    func noStyleModifier() throws {
        for base in ["SwiftUI.Slider", "SwiftUI.Stepper", "SwiftUI.SecureField"] {
            let yaml = contractYAML().replacingOccurrences(of: "base: SwiftUI.Button", with: "base: \(base)")
            #expect(
                failure(yaml)
                    == "spec/components/button/button.spec.yaml: platforms.apple.base: no style modifier is known for "
                    + "\(base) (SystemStyles.byBase), so there is no overload to generate")
        }
    }

    @Test("two contracts that generate one type name fail generation, as does an option named like the style")
    func nameCollisions() throws {
        let button = contractYAML(
            options: """
                  variant: { type: enum, values: [primary, secondary] }
                  groupSize: { type: enum, values: [s, m], default: m }
                """, apple: plainApple)
        let group = contractYAML(
            id: "button-group",
            options: """
                  variant: { type: enum, values: [joined, spaced] }
                  size: { type: enum, values: [s, m], default: m }
                """, states: "[]", apple: plainApple)
        let problems = try #require(try generationProblems(["button": button, "button-group": group]))
        #expect(
            problems.contains {
                $0.place == "options.size"
                    && $0.message.hasPrefix(
                        "ButtonGroupSize, for ButtonGroup's option size, is already the type of Button's option groupSize"
                    )
            })
        let style = contractYAML(
            options: """
                  variant: { type: enum, values: [primary, secondary] }
                  variantStyle: { type: enum, values: [flat, raised], default: flat }
                """, apple: plainApple)
        let own = try #require(try generationProblems(["button": style]))
        #expect(
            own.map(\.message) == [
                "ButtonVariantStyle, for Button's hand-written style, is already the type of Button's option "
                    + "variantStyle: two types of one name do not compile; rename the option or the component"
            ])
    }

    @Test("two contracts on one base control need variants without a default and with no value in common")
    func sharedBase() throws {
        let chip = contractYAML(id: "chip", states: "[]", apple: plainApple)
        let problems = try #require(try generationProblems(["button": contractYAML(), "chip": chip]))
        #expect(
            problems.map(\.message).contains {
                $0.hasPrefix("Chip and Button")
                    && $0.contains("share the variant primary, secondary, so .buttonStyle(.primary) would be ambiguous")
            })
        let distinct = chip.replacingOccurrences(of: "values: [primary, secondary]", with: "values: [filled, outlined]")
        #expect(try generate(["button": contractYAML(), "chip": distinct]).count == 4, "each a vocabulary and a style")
        // A required variant next to one with a default: .buttonStyle() can only be the chip's (probed, Xcode 27.1).
        let defaulted = distinct.replacingOccurrences(of: "outlined],", with: "outlined], default: filled,")
        #expect(try generate(["button": contractYAML(), "chip": defaulted]).count == 4)
        // Two overloads a call without a variant fits: two variants with a default, or one with a default and one
        // component without a variant, where Swift would silently take the one without.
        let tag = contractYAML(
            id: "tag", options: "  variant: { type: enum, values: [solid, hollow], default: solid }", states: "[]",
            apple: plainApple)
        let badge = contractYAML(
            id: "badge", options: "  tone: { type: enum, values: [calm, loud], default: calm }", states: "[]",
            apple: plainApple)
        for (id, other) in [("tag", tag), ("badge", badge)] {
            let problems = try #require(try generationProblems(["chip": defaulted, id: other]))
            #expect(
                problems.map(\.message).contains {
                    $0.contains(
                        "that a call without a variant fits, so .buttonStyle() would be ambiguous or silently "
                            + "take one of them")
                }, "\(id): \(problems)")
        }
    }

    @Test("westron's Button contract generates ButtonVariant and ButtonSize, and no ButtonRole")
    func realContract() throws {
        let file = repositoryRoot.appendingPathComponent(source).path
        let contract = try ComponentContract(yaml: String(contentsOfFile: file, encoding: .utf8), source: source)
        let contents = try generatedText(contract, source: source)
        #expect(contents.contains("public enum ButtonVariant: String, CaseIterable, Sendable {\n    case primary\n"))
        #expect(contents.contains("public enum ButtonSize: String, CaseIterable, Sendable {\n    case s\n"))
        #expect(!contents.contains("enum ButtonRole"))
        #expect(
            contents.contains(
                "public func buttonStyle(\n        _ variant: ButtonVariant, size: ButtonSize? = nil, iconOnly: Bool = false, "
                    + "floating: Bool = false\n    ) -> some View {"))
    }

    static let buttonVocabulary = """
        // Generated from spec/components/button/button.spec.yaml by `tools/westron generate`. Do not edit: change the contract
        // and generate again (spec/conventions.md).
        //
        // Button's vocabulary from its contract: the enums of its options. WestronContract imports nothing, so that a product's
        // shared code names them without SwiftUI; WestronUI re-exports it and adds the SwiftUI side (decisions/0017).

        /// Button's option `variant`, from its contract.
        ///
        /// Every use names its variant.
        public enum ButtonVariant: String, CaseIterable, Sendable {
            case primary
            case secondary
        }

        /// Button's option `size`, from its contract.
        ///
        /// A call without `size:` takes the size from `controlSize`: mini and small → s, regular → m, large and extraLarge → l.
        /// An explicit `size:` wins.
        public enum ButtonSize: String, CaseIterable, Sendable {
            case s
            case m
            case l
        }

        """

    static let button = """
        // Generated from spec/components/button/button.spec.yaml by `tools/westron generate`. Do not edit: change the contract
        // and generate again (spec/conventions.md).
        //
        // Button's API from its contract: the overload of `buttonStyle` that products call, which applies the hand-written
        // `ButtonVariantStyle` (decisions/0001), and the tables that style reads. The enums of its options are in
        // WestronContract/Generated/Button+Contract.swift (decisions/0017).

        import SwiftUI
        import WestronContract

        extension View {
            /// Applies westron's Button style, from its contract, to the system's `Button` in this view:
            /// `.buttonStyle(.primary, size: .m)`.
            ///
            /// The option `role` is the system's own `SwiftUI.ButtonRole`, which the style reads from the control.
            ///
            /// - Parameters:
            ///   - variant: See `ButtonVariant`. Every call names one.
            ///   - size: The size; without it, the size comes from `controlSize` (`ButtonSize.init(_:)`).
            ///   - iconOnly: Only the icon. By default `false`.
            public func buttonStyle(_ variant: ButtonVariant, size: ButtonSize? = nil, iconOnly: Bool = false) -> some View {
                let style = ButtonVariantStyle(variant: variant, size: size, iconOnly: iconOnly)
                #if os(watchOS)
                    return buttonStyle(style)
                #else
                    return buttonStyle(style).menuStyle(ButtonMenuVariantStyle(style))
                #endif
            }
        }

        extension ButtonSize {
            /// The size of a call without `size:`, from the environment's `controlSize`: mini and small → s, regular → m, large
            /// and extraLarge → l (spec/conventions.md). SwiftUI cannot tell an unset `controlSize` from `regular`, so a call
            /// with neither takes the contract's default.
            init(_ controlSize: ControlSize) {
                switch controlSize {
                case .mini: self = .s
                case .small: self = .s
                case .regular: self = .m
                case .large: self = .l
                case .extraLarge: self = .l
                @unknown default: self = .m
                }
            }
        }

        extension ButtonVariant {
            /// The variant the current OS draws for this one (the contract's `platforms` block). Every Apple OS offers every
            /// variant, so it is the value itself.
            var offered: ButtonVariant {
                self
            }
        }

        extension ButtonSize {
            /// The size the current OS draws for this one (the contract's `platforms` block). Where an OS does not offer a
            /// value, the fallback the contract names: on watchOS, s → m, l → m.
            var offered: ButtonSize {
                #if os(watchOS)
                    switch self {
                    case .s: return .m
                    case .m: return .m
                    case .l: return .m
                    }
                #else
                    return self
                #endif
            }
        }

        /// The states of a Button in its contract, in its order. The system control has some of them; the others are set
        /// through the environment (spec/conventions.md).
        ///
        /// Not entered: on watchOS, hover (the contract's `platforms` block).
        enum ButtonState: String, CaseIterable, Sendable {
            case hover
            case pressed
            case loading

            /// Whether the current OS ever enters the state.
            var isEntered: Bool {
                #if os(watchOS)
                    switch self {
                    case .hover: return false
                    case .pressed: return true
                    case .loading: return true
                    }
                #else
                    return true
                #endif
            }
        }

        """
}
