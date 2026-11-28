import Foundation
import WestronLint

// The raw-values lint for a package that depends on westron (decisions/0019): run it as `swift package westron-lint`,
// whose plugin starts this executable in the package's directory. It reads `westron-lint.json` there and checks the
// paths it lists, or the files and directories given that the list covers.
//
// Exit codes: 0, nothing found; 1, raw values or a marker without a reason; 2, a usage or configuration error.

let usage = """
    usage: \(LintCommand.command) [FILE | DIRECTORY …]
    Checks the paths \(LintConfiguration.fileName) lists, or the files and directories given that its list covers;
    relative paths are relative to the package's directory. A deliberate exception: // \(RawValues.allowMarker) <reason>
    """

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments == ["--help"] || arguments == ["-h"] {
    print(usage)
    exit(0)
}
let outcome = LintCommand.run(
    arguments: arguments, directory: URL(fileURLWithPath: FileManager.default.currentDirectoryPath),
    prefix: LintCommand.verb)
for line in outcome.output { print(line) }
for line in outcome.errors { FileHandle.standardError.write(Data((line + "\n").utf8)) }
if outcome.exitCode == 2 { FileHandle.standardError.write(Data((usage + "\n").utf8)) }
exit(outcome.exitCode)
