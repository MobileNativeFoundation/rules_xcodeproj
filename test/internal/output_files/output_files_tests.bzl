"""Tests for Swift modules in Xcode output groups."""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("@build_bazel_rules_swift//mixed_language:mixed_language_library.bzl", "mixed_language_library")
load("@build_bazel_rules_swift//swift:swift.bzl", "swift_library")
load("//xcodeproj:xcodeprojinfo.bzl", "XcodeProjInfo")

# buildifier: disable=bzl-visibility
load("//xcodeproj/internal:xcodeproj_factory.bzl", "xcodeproj_factory")

# buildifier: disable=bzl-visibility
load("//xcodeproj/internal/files:output_files.bzl", "output_groups")

_aspect = xcodeproj_factory.make_aspect(
    focused_labels = [],
    generator_name = "debug_modules_test",
    unfocused_labels = [],
)

def _debug_modules_test_impl(ctx):
    env = analysistest.begin(ctx)

    target_under_test = analysistest.target_under_test(env)
    info = target_under_test[XcodeProjInfo]
    groups = output_groups.to_output_groups_fields(
        target_output_groups = info.target_output_groups,
    )
    products = groups["bp " + info.xcode_target.id].to_list()
    indexing = groups["bi " + info.xcode_target.id].to_list()

    # Only the dependency emits its module separately from its objects.
    asserts.equals(
        env,
        ["Split.swiftmodule"],
        [f.basename for f in products if f.extension == "swiftmodule"],
    )
    asserts.false(env, any([f.extension == "swiftdoc" for f in products]))
    asserts.false(env, any([f.extension == "swiftmodule" for f in indexing]))

    return analysistest.end(env)

debug_modules_test = analysistest.make(
    _debug_modules_test_impl,
    extra_target_under_test_aspects = [_aspect],
)

def _test_debug_modules():
    mixed_language_library(
        name = "split",
        testonly = True,
        clang_srcs = ["Fixture.m"],
        features = ["swift.split_derived_files_generation"],
        module_name = "Split",
        swift_srcs = ["Fixture.swift"],
        tags = ["manual"],
    )

    swift_library(
        name = "combined",
        testonly = True,
        srcs = ["Fixture.swift"],
        features = ["-swift.split_derived_files_generation"],
        module_name = "Combined",
        tags = ["manual"],
        deps = [":split"],
    )

    debug_modules_test(
        name = "debug_modules_test",
        target_under_test = ":combined",
    )

def output_files_test_suite(name):
    _test_debug_modules()

    native.test_suite(
        name = name,
        tests = [
            ":debug_modules_test",
        ],
    )
