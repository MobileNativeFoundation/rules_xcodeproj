import ArgumentParser
import Foundation
import PBXProj
import ToolCommon

extension Generator {
    struct Arguments: ParsableArguments {
        @Argument(
            help: """
Path to where the 'pbxproj_prefix' 'PBXProj' partial should be written.
""",
            transform: { URL(fileURLWithPath: $0, isDirectory: false) }
        )
        var outputPath: URL

        @Argument(help: "Name of the bazelrc config.")
        var config: String

        @Argument(help: "Absolute path to the Bazel workspace.")
        var workspace: String

        @Argument(
            help: """
Path to a file that contains the absolute path to the Bazel execution root.
""",
            transform: { URL(fileURLWithPath: $0, isDirectory: false) }
        )
        var executionRootFile: URL

        @Argument(help: "Path to the target IDs list file.")
        var targetIdsFile: String

        @Argument(help: "Path to the legacy index_import executable.")
        var legacyIndexImport: String

        @Argument(help: "Path to the index_import executable.")
        var indexImport: String

        @Argument(
            help: "Whether to use a separate output base for index builds from other builds.",
            transform: { $0 == "1" }
        )
        var separateIndexBuildOutputBase: Bool

        @Argument(
            help: "Whether to suppress coverage builds even when CLANG_COVERAGE_MAPPING is set.",
            transform: { $0 == "1" }
        )
        var suppressCoverageBuild: Bool

        @Argument(
            help: """
Path to a file that contains a string for the `RESOLVED_REPOSITORIES` build \
setting.
""",
            transform: { URL(fileURLWithPath: $0, isDirectory: false) }
        )
        var resolvedRepositoriesFile: URL

        @Argument(
            help: """
Path to the `PBXProject.attributes.TargetAttributes` `PBXProj` partial.
""",
            transform: { URL(fileURLWithPath: $0, isDirectory: false) }
        )
        var targetAttributesFile: URL

        @Argument(
            help: "Path to the `PBXProject.knownRegions` `PBXProj` partial.",
            transform: { URL(fileURLWithPath: $0, isDirectory: false) }
        )
        var knownRegionsFile: URL

        @Argument(
            help: "Path to the `PBXProject.targets` `PBXProj` partial.",
            transform: { URL(fileURLWithPath: $0, isDirectory: false) }
        )
        var targetsFile: URL

        @Argument(help: """
Minimum Xcode version that the generated project supports.
""")
        var minimumXcodeVersion: SemanticVersion

        @Argument(
            help: "Whether to import index build indexstores.",
            transform: { $0 == "1" }
        )
        var importIndexBuildIndexstores: Bool

        @Argument(help: "Name of the default Xcode configuration.")
        var defaultXcodeConfiguration: String

        @Argument(help: "Development region for the project.")
        var developmentRegion: String

        @Flag(help: """
Whether the project has `PBXFileSystemSynchronizedRootGroup`s.
""")
        var usesSynchronizedFolders = false

        @Option(help: """
Populates the `ORGANIZATIONNAME` attribute for the project.
""")
        var organizationName: String?

        @Option(help: """
Name of the project (the `.xcodeproj` basename without its extension). Used \
in object comments, to match how Xcode writes them.
""")
        var projectName: String

        @Option(
            parsing: .upToNextOption,
            help: "Names of the platforms the project is using."
        )
        var platforms: [Platform]

        @Option(
            parsing: .upToNextOption,
            help: "Names of the Xcode configurations the project is using."
        )
        var xcodeConfigurations: [String]

        @Option(
            help: "Path to a file containing a pre-build script.",
            transform: { URL(fileURLWithPath: $0, isDirectory: false) }
        )
        var preBuildScript: URL?

        @Option(
            help: "Path to a file containing a post-build script.",
            transform: { URL(fileURLWithPath: $0, isDirectory: false) }
        )
        var postBuildScript: URL?
    }
}
