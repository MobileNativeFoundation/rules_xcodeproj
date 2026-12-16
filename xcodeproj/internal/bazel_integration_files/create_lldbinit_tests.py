"""Tests for create_lldbinit.sh."""

from pathlib import Path
import shlex
import subprocess
import tempfile
import unittest
from unittest import mock


class create_lldbinit_test(unittest.TestCase):

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        root = Path(tmp.name)
        self.execroot = root / "execution root"
        srcroot = root / "workspace"
        self.external = root / "external"
        developer = root / "Developer"
        lldbinit = root / "lldbinit"
        self.paths = {
            "Sources": srcroot / "Sources",
            "external": self.external,
            "bazel-out": self.execroot / "bazel-out",
            "__bazel_developer_dir_16_0_0_16A242d": developer,
        }
        for path in self.paths.values():
            path.mkdir(parents=True)
        (self.execroot / "Sources").symlink_to(srcroot / "Sources")
        (self.execroot / "external").symlink_to(self.external)

        subprocess.run(
            [Path(__file__).with_name("create_lldbinit.sh")],
            check=True,
            env={
                "BAZEL_EXTERNAL": self.external,
                "BAZEL_LLDB_INIT": lldbinit,
                "BAZEL_OUT": self.execroot / "bazel-out",
                "CONFIGURATION": "Debug",
                "DEVELOPER_DIR": developer,
                "OBJROOT": root / "Derived Data",
                "PROJECT_DIR": self.execroot,
                "SRCROOT": srcroot,
                "XCODE_PRODUCT_BUILD_VERSION": "16A242d",
                "XCODE_VERSION_ACTUAL": "1600",
            },
        )
        self.commands = lldbinit.read_text().splitlines()

    def test_relative_paths_survive_execroot_link_removal(self):
        (self.execroot / "Sources").unlink()
        (self.execroot / "external").unlink()

        platform_settings = next(
            line for line in self.commands
            if line.startswith("platform settings -w ")
        )
        cwd = Path(shlex.split(platform_settings)[-1])
        for name, path in self.paths.items():
            self.assertEqual((cwd / name).resolve(), path.resolve())

    def _external_source_maps(self):
        commands = []
        lldb = mock.Mock()
        lldb.debugger.HandleCommand.side_effect = commands.append
        namespace = {"lldb": lldb}
        for line in self.commands:
            if line.startswith("script "):
                exec(line[len("script "):], namespace)
            else:
                commands.append(line)

        paths = []
        for command in commands:
            args = shlex.split(command)
            if args[:4] == ["settings", "append", "target.source-map", "./external/"]:
                paths.extend(Path(path) for path in args[4:])
        return paths

    def test_external_source_maps_check_execroot_at_lldb_startup(self):
        link = self.execroot / "external"
        self.assertEqual(self._external_source_maps(), [self.external, link])

        link.unlink()
        self.assertEqual(self._external_source_maps(), [self.external])


if __name__ == "__main__":
    unittest.main()
