import Foundation
import Testing

@testable import WestronTools

/// A registry, its glyphs and their `sources.json` in a directory of their own; tests change one part of it.
private struct GlyphFixture {
    let directory: URL
    var registry = iconRegistryFixture
    var svgs = ["tray", "bullets", "newWindow"]
    var sets = ["lucide", "tabler"]
    var notes = ["tray": "derived from Feather, MIT"]
    var extraKeys = ""
    var licenses = ["lucide", "tabler"]

    init() {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("westron-web-glyphs-\(UUID())")
    }

    /// Writes the fixture and runs `WebIcons.load()` on it: its problems, or none.
    func problems() throws -> [String] {
        let fileManager = FileManager.default
        try? fileManager.removeItem(at: directory)
        let glyphs = directory.appendingPathComponent("web")
        try fileManager.createDirectory(at: glyphs, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: directory) }
        let registryFile = directory.appendingPathComponent("icons.yaml")
        try registry.write(to: registryFile, atomically: true, encoding: .utf8)
        let svg =
            #"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="currentColor"><path d="M0 0h1"/></svg>"#
        for name in svgs {
            try svg.write(to: glyphs.appendingPathComponent("\(name).svg"), atomically: true, encoding: .utf8)
        }
        for set in licenses {
            try "License.".write(
                to: glyphs.appendingPathComponent("LICENSE-\(set).txt"), atomically: true, encoding: .utf8)
        }
        let setEntries = sets.map {
            #""\#($0)": {"title": "\#($0)", "version": "1", "url": "https://example.org", "license": "MIT", "file": "LICENSE-\#($0).txt"}"#
        }
        let noteEntries = notes.keys.sorted().map { #""\#($0)": "\#(notes[$0]!)""# }
        let json =
            #"{"sets": {\#(setEntries.joined(separator: ", "))}, "notes": {\#(noteEntries.joined(separator: ", "))}\#(extraKeys)}"#
        try json.write(to: glyphs.appendingPathComponent(WebIcons.sourcesFile), atomically: true, encoding: .utf8)
        do {
            _ = try WebIcons(registryFile: registryFile.path, glyphDirectory: glyphs.path).load()
            return []
        } catch let failure as WebIcons.Failure {
            let prefix = directory.path + "/"
            return failure.problems.map { $0.replacingOccurrences(of: prefix, with: "") }
        }
    }
}

@Suite("Web glyphs held to the icon registry")
struct WebGlyphsTests {
    @Test("the fixture is valid")
    func valid() throws {
        #expect(try GlyphFixture().problems() == [])
    }

    @Test("a web glyph's set must be one of sources.json's sets, and every set draws an icon")
    func unknownSet() throws {
        var fixture = GlyphFixture()
        fixture.registry = fixture.registry.replacingOccurrences(of: "web: lucide/list", with: "web: feather/list")
        #expect(
            try fixture.problems() == [
                "icons.yaml: bullets: the set feather of feather/list is not one of web/sources.json's sets, lucide, "
                    + "tabler"
            ])
        fixture = GlyphFixture()
        fixture.sets.append("remix")
        fixture.licenses.append("remix")
        #expect(try fixture.problems() == ["web/sources.json: the set remix draws no icon of icons.yaml"])
    }

    @Test("an icon that names a web glyph has its SVG")
    func missingSVG() throws {
        var fixture = GlyphFixture()
        fixture.svgs = ["tray", "bullets"]
        #expect(
            try fixture.problems() == [
                "web/newWindow.svg is missing: icons.yaml gives newWindow the web glyph tabler/filled/app-window"
            ])
    }

    @Test("an SVG is the glyph of a registry icon that names one")
    func svgWithoutEntry() throws {
        var fixture = GlyphFixture()
        fixture.svgs.append("noSuchIcon")
        #expect(try fixture.problems() == ["web/noSuchIcon.svg: no icon of icons.yaml is named noSuchIcon"])
        fixture = GlyphFixture()
        fixture.registry = fixture.registry.replacingOccurrences(of: "web: lucide/inbox", with: "web: none")
        fixture.notes = [:]
        #expect(
            try fixture.problems() == [
                "web/tray.svg: icons.yaml gives tray web: none; name its glyph there, or remove the file"
            ])
        fixture.svgs = ["bullets", "newWindow"]
        #expect(try fixture.problems() == [])
    }

    @Test("sources.json names no glyph: a note is on an icon with a web glyph, and glyphs is no key of it")
    func sourcesDisagree() throws {
        var fixture = GlyphFixture()
        fixture.notes["noSuchIcon"] = "derived from Feather, MIT"
        #expect(try fixture.problems() == ["web/sources.json: the note on noSuchIcon is on no icon of icons.yaml"])
        fixture = GlyphFixture()
        fixture.registry = fixture.registry.replacingOccurrences(of: "web: lucide/inbox", with: "web: none")
        fixture.svgs = ["bullets", "newWindow"]
        #expect(try fixture.problems() == ["web/sources.json: the note on tray is on an icon with no web glyph"])
        fixture = GlyphFixture()
        fixture.extraKeys = #", "glyphs": {"tray": {"set": "lucide", "name": "inbox"}}"#
        #expect(
            try fixture.problems() == [
                "web/sources.json: unknown key \"glyphs\"; the keys are notes, sets, and the glyph a name draws is its "
                    + "web in icons.yaml"
            ])
    }

    @Test("a set in use has its license text beside the glyphs")
    func missingLicense() throws {
        var fixture = GlyphFixture()
        fixture.licenses = ["lucide"]
        #expect(try fixture.problems() == ["web/LICENSE-tabler.txt: the license of tabler is missing"])
    }

    @Test("every problem is reported at once")
    func allProblems() throws {
        var fixture = GlyphFixture()
        fixture.svgs = ["bullets", "noSuchIcon"]
        fixture.notes["noSuchIcon"] = "a note"
        #expect(try fixture.problems().count == 4)
    }
}
