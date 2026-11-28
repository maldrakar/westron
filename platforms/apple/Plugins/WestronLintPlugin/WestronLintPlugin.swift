import Foundation
import PackagePlugin

/// `swift package westron-lint [FILE | DIRECTORY …]`: runs the raw-values lint of the westron revision the package
/// pins, in the package's directory, over the paths its `westron-lint.json` lists (decisions/0019, point 2.1). The
/// executable's exit code is passed on: `swift package` exits non-zero when it is not 0, and the message names it
/// (1, raw values or a marker without a reason; 2, a usage or configuration error).
@main
struct WestronLintPlugin: CommandPlugin {
    func performCommand(context: PluginContext, arguments: [String]) async throws {
        let tool = try context.tool(named: "westron-lint")
        let process = Process()
        process.executableURL = tool.url
        process.arguments = arguments
        process.currentDirectoryURL = context.package.directoryURL
        try process.run()
        process.waitUntilExit()
        let status = process.terminationStatus
        if status != 0 {
            let meaning =
                switch status {
                case 1: "raw values or a marker without a reason"
                case 2: "a usage or configuration error"
                default: "the lint did not finish"
                }
            Diagnostics.error("westron-lint: exit \(status), \(meaning)")
        }
    }
}
