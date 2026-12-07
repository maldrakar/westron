import Foundation
import Testing
import WestronTools

/// A small valid registry; tests replace parts of it.
let iconRegistryFixture = """
    # A comment.
    default: bullets

    icons:
      - name: tray
        description: An open tray.
        apple: tray
        web: lucide/inbox
      - name: bullets
        description: Lines of text, each with a dot before it.
        apple: list.bullet
        web: lucide/list
      - name: newWindow
        description: A window with a plus badge.
        apple: macwindow.badge.plus
        web: tabler/filled/app-window
    """

/// The problems of reading a registry written inline, as `line: message`.
private func problems(_ yaml: String, sourceLocation: SourceLocation = #_sourceLocation) -> [String] {
    do {
        _ = try IconRegistry(yaml: yaml, source: "icons.yaml")
        Issue.record("the registry was read without problems", sourceLocation: sourceLocation)
        return []
    } catch let problems as IconRegistry.Problems {
        return problems.problems.map { "\($0.line.map(String.init) ?? "-"): \($0.message)" }
    } catch {
        Issue.record("unexpected error: \(error)", sourceLocation: sourceLocation)
        return []
    }
}

/// The fixture with one text replaced, which must occur in it.
private func replacing(_ old: String, with new: String) -> String {
    precondition(iconRegistryFixture.contains(old), old)
    return iconRegistryFixture.replacingOccurrences(of: old, with: new)
}

@Suite("Icon registry")
struct IconRegistryTests {
    @Test("reads the icons in order, with the default")
    func valid() throws {
        let registry = try IconRegistry(yaml: iconRegistryFixture, source: "icons.yaml")
        #expect(
            registry
                == IconRegistry(
                    icons: [
                        .init(
                            name: "tray", description: "An open tray.", apple: "tray",
                            web: .init(set: "lucide", name: "inbox")),
                        .init(
                            name: "bullets", description: "Lines of text, each with a dot before it.",
                            apple: "list.bullet", web: .init(set: "lucide", name: "list")),
                        .init(
                            name: "newWindow", description: "A window with a plus badge.",
                            apple: "macwindow.badge.plus",
                            web: .init(set: "tabler", name: "filled/app-window")),
                    ],
                    fallback: "bullets"))
    }

    @Test("westron's registry: the pilot's 32 names, then the four statuses, with bullets for an unknown name")
    func realRegistry() throws {
        let file = repositoryRoot.appendingPathComponent(IconRegistry.defaultFile).path
        let registry = try IconRegistry.load(file: file)
        #expect(registry.icons.count == 36)
        #expect(registry.fallback == "bullets")
        #expect(
            registry.icons.map(\.name) == [
                "tray", "sun", "calendar", "week", "logbook", "trash", "briefcase", "house", "hourglass", "pen", "bag",
                "wrench", "book", "folder", "list", "bullets", "ellipsis", "plus", "check", "chevron", "grip",
                "magnifier", "microphone", "newWindow", "checkCircle", "divider", "flag", "hash", "note", "expand",
                "columns", "chevronLeft", "checkCircleFill", "xmarkCircleFill", "exclamationTriangleFill",
                "infoCircleFill",
            ])
        #expect(
            registry.icons.map(\.apple) == [
                "tray", "sun.max", "calendar", "calendar.badge.clock", "text.book.closed", "trash", "briefcase",
                "house",
                "hourglass", "pencil", "bag", "wrench", "book", "folder", "checklist", "list.bullet", "ellipsis",
                "plus",
                "checkmark", "chevron.down", "line.3.horizontal", "magnifyingglass", "mic", "macwindow.badge.plus",
                "checkmark.circle", "rectangle.split.1x2", "flag", "number", "note.text",
                "arrow.up.left.and.arrow.down.right", "rectangle.split.3x1", "chevron.left", "checkmark.circle.fill",
                "xmark.circle.fill", "exclamationmark.triangle.fill", "info.circle.fill",
            ])
        // Every icon's web glyph but `list`'s, which neither set draws (decisions/0011, notes of 2026-12-06 and
        // 2026-12-07).
        #expect(
            registry.icons.map { $0.web?.description ?? "none" } == [
                "lucide/inbox", "lucide/sun", "lucide/calendar", "lucide/calendar-clock", "lucide/book-text",
                "lucide/trash", "lucide/briefcase", "lucide/house", "lucide/hourglass", "lucide/pencil",
                "lucide/shopping-bag", "lucide/wrench", "lucide/book-open", "lucide/folder", "none", "lucide/list",
                "lucide/ellipsis", "lucide/plus", "lucide/check", "lucide/chevron-down", "lucide/menu", "lucide/search",
                "lucide/mic", "lucide/app-window-plus", "lucide/circle-check", "lucide/rows-2", "lucide/flag",
                "lucide/hash", "lucide/notepad-text", "lucide/maximize-2", "lucide/columns-3", "lucide/chevron-left",
                "tabler/filled/circle-check", "tabler/filled/circle-x", "tabler/filled/alert-triangle",
                "tabler/filled/info-circle",
            ])
    }

    @Test("a file that cannot be read is a problem")
    func unreadable() {
        #expect(throws: IconRegistry.Problems.self) { try IconRegistry.load(file: "no/such/icons.yaml") }
    }

    @Test("invalid YAML is a problem with its line")
    func syntax() {
        #expect(
            problems(replacing("  - name: tray", with: "  - name: [tray")).first?.hasPrefix("6: invalid YAML") == true)
    }

    @Test("a repeated key is a problem")
    func duplicateKey() {
        #expect(
            problems(replacing("apple: tray", with: "apple: tray\n    apple: tray")).map { $0.contains("\"apple\"") }
                == [true])
    }

    @Test("the registry must be a mapping with default and icons, and nothing else")
    func topLevel() {
        #expect(problems("- tray") == ["1: the registry must be a mapping with the keys default, icons"])
        #expect(problems("") == ["-: the registry must be a mapping with the keys default, icons"])
        #expect(
            problems(replacing("default: bullets", with: "default: bullets\nversion: 1")) == [
                "3: the registry: unknown key \"version\"; the keys are default, icons"
            ])
        #expect(problems(replacing("default: bullets", with: "")) == ["4: the registry: default is missing"])
        #expect(problems("default: bullets") == ["1: the registry: icons is missing"])
        #expect(problems("default: bullets\nicons: []") == ["2: icons must be a non-empty list"])
        #expect(problems("default: bullets\nicons: tray") == ["2: icons must be a non-empty list"])
    }

    @Test("default must name an icon of the registry")
    func defaultIcon() {
        #expect(
            problems(replacing("default: bullets", with: "default: dots")) == [
                "2: default names \"dots\", which is no icon of the registry"
            ])
        #expect(
            problems(replacing("default: bullets", with: "default: [bullets]")) == [
                "2: default must be a string; quote it if YAML reads it as another type"
            ])
    }

    @Test("an icon is a mapping of name, description, apple and web, and nothing else")
    func iconKeys() {
        #expect(
            problems(replacing("  - name: tray\n", with: "  - tray\n  - name: tray\n")) == [
                "5: icon 1: must be a mapping with the keys name, description, apple, web"
            ])
        #expect(
            problems(replacing("apple: tray", with: "apple: tray\n    gnome: mail-inbox")) == [
                "8: icon \"tray\": unknown key \"gnome\"; the keys are name, description, apple, web"
            ])
        #expect(problems(replacing("    web: lucide/inbox\n", with: "")) == ["5: icon \"tray\": web is missing"])
        #expect(
            problems(replacing("    description: An open tray.\n", with: "")) == [
                "5: icon \"tray\": description is missing"
            ])
        #expect(problems(replacing("    apple: tray\n", with: "")) == ["5: icon \"tray\": apple is missing"])
        #expect(
            problems(replacing("  - name: tray\n    description", with: "  - description")) == [
                "5: icon 1: name is missing"
            ])
    }

    @Test("every value is a non-empty string, one line for a description")
    func values() {
        #expect(
            problems(replacing("description: An open tray.", with: "description:")) == [
                "6: icon \"tray\": description must be a string; quote it if YAML reads it as another type"
            ])
        #expect(
            problems(replacing("description: An open tray.", with: "description: \" \"")) == [
                "6: icon \"tray\": description is empty"
            ])
        #expect(
            problems(replacing("description: An open tray.", with: "description: |\n      An open\n      tray.")) == [
                "6: icon \"tray\": the description must be one line"
            ])
        #expect(
            problems(replacing("name: tray", with: "name: true")) == [
                "5: icon \"true\": name must be a string; quote it if YAML reads it as another type"
            ])
    }

    @Test("a name is a lowerCamelCase Swift identifier, no keyword or member of Westron.Icon, and unique")
    func names() {
        let identifier =
            "the name must be a lowerCamelCase Swift identifier (ASCII letters and digits, a lowercase letter first)"
        for name in ["new-window", "NewWindow", "new_window", "1up", "\"\u{00E9}t\u{00E9}\""] {
            let label = name.hasPrefix("\"") ? "\u{00E9}t\u{00E9}" : name
            #expect(
                problems(replacing("name: newWindow", with: "name: \(name)")) == [
                    "13: icon \"\(label)\": \(identifier)"
                ])
        }
        for name in ["default", "fallback", "rawValue", "systemName"] {
            #expect(
                problems(replacing("name: newWindow", with: "name: \(name)")) == [
                    "13: icon \"\(name)\": the name is a Swift keyword or a member of Westron.Icon"
                ])
        }
        #expect(
            problems(replacing("name: newWindow", with: "name: tray")) == ["13: icon \"tray\": the name repeats icon 1"]
        )
    }

    @Test("a symbol has the form of an SF Symbol name and is drawn by one icon only")
    func symbols() {
        for symbol in ["List.Bullet", "list bullet", "list..bullet", ".list", "list-bullet"] {
            #expect(
                problems(replacing("apple: list.bullet", with: "apple: \"\(symbol)\"")) == [
                    "11: icon \"bullets\": \"\(symbol)\" is not an SF Symbol name (lowercase words and digits joined by "
                        + "dots)"
                ])
        }
        #expect(
            problems(replacing("apple: list.bullet", with: "apple: tray")) == [
                "11: icon \"bullets\": the symbol tray is already drawn by icon \"tray\""
            ])
    }

    @Test("a web glyph is a set and its name there, or none, and is drawn by one icon only")
    func webGlyphs() throws {
        let registry = try IconRegistry(
            yaml: replacing("web: lucide/inbox", with: "web: none"), source: "icons.yaml")
        #expect(
            registry.icons.map(\.web) == [
                nil, .init(set: "lucide", name: "list"), .init(set: "tabler", name: "filled/app-window"),
            ])
        for glyph in [
            "inbox", "Lucide/inbox", "lucide/Inbox", "lucide/", "/inbox", "lucide/inbox/", "lucide//inbox",
            "lucide/inbox_1", "lucide/in--box", "tabler/filled/app/window", "lucide-2/inbox", "None",
        ] {
            #expect(
                problems(replacing("web: lucide/inbox", with: "web: \"\(glyph)\"")) == [
                    "8: icon \"tray\": web \"\(glyph)\" is neither a set and a glyph, \"<set>/<name>\" as "
                        + "lucide/shopping-bag, nor none"
                ])
        }
        #expect(
            problems(replacing("web: lucide/list", with: "web: lucide/inbox")) == [
                "12: icon \"bullets\": the web glyph lucide/inbox is already drawn by icon \"tray\""
            ])
        #expect(
            problems(replacing("web: lucide/list", with: "web: none")) == [
                "2: default names \"bullets\", whose web glyph is none: the default draws on every platform"
            ])
        #expect(
            problems(replacing("web: lucide/list", with: "web:")).contains(
                "12: icon \"bullets\": web must be a string; quote it if YAML reads it as another type"))
    }

    @Test("a web glyph's title is its name in its set, a style's folder after the name")
    func webGlyphTitle() throws {
        #expect(try #require(IconRegistry.WebGlyph("lucide/shopping-bag")).title == "shopping-bag")
        #expect(try #require(IconRegistry.WebGlyph("tabler/filled/circle-check")).title == "circle-check, filled")
        #expect(try #require(IconRegistry.WebGlyph("lucide/columns-3")).description == "lucide/columns-3")
    }

    @Test("every problem is reported, in the order of the file")
    func allProblems() {
        let yaml = replacing("name: tray", with: "name: Tray")
            .replacingOccurrences(of: "apple: macwindow.badge.plus", with: "apple: Mac")
            .replacingOccurrences(of: "default: bullets", with: "default: dots")
        #expect(problems(yaml).map { String($0.prefix(while: { $0 != ":" })) } == ["2", "5", "15"])
    }
}
