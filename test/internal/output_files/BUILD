load("@bazel_skylib//:bzl_library.bzl", "bzl_library")
load(":output_files_tests.bzl", "output_files_test_suite")

output_files_test_suite(name = "output_files_test")

test_suite(name = "output_files")

bzl_library(
    name = "bzls",
    srcs = glob(["*.bzl"]),
    visibility = ["//test:__pkg__"],
)
