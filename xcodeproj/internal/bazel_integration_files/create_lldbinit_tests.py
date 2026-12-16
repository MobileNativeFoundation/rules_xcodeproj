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

        self.env = {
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
        }
        self._create_lldbinit()

    def _create_lldbinit(self):
        subprocess.run(
            [Path(__file__).with_name("create_lldbinit.sh")],
            check=True,
            env=self.env,
        )
        self.commands = self.env["BAZEL_LLDB_INIT"].read_text().splitlines()
        platform_settings = next(
            line for line in self.commands
            if line.startswith("platform settings -w ")
        )
        self.cwd = Path(shlex.split(platform_settings)[-1])

    def test_relative_paths_survive_execroot_link_removal(self):
        (self.execroot / "Sources").unlink()
        (self.execroot / "external").unlink()

        for name, path in self.paths.items():
            self.assertEqual((self.cwd / name).resolve(), path.resolve())

    def test_prunes_stale_links_on_next_launch(self):
        original_cwd = self.cwd
        renamed = self.paths["Sources"].rename(self.env["SRCROOT"] / "New Sources")
        self.env["XCODE_VERSION_ACTUAL"] = "1610"
        self.env["XCODE_PRODUCT_BUILD_VERSION"] = "16B40"
        self._create_lldbinit()

        self.assertEqual(self.cwd, original_cwd)
        self.assertFalse((self.cwd / "Sources").is_symlink())
        self.assertFalse((self.cwd / "__bazel_developer_dir_16_0_0_16A242d").is_symlink())
        self.assertEqual((self.cwd / "New Sources").resolve(), renamed.resolve())
        developer = self.cwd / "__bazel_developer_dir_16_1_0_16B40"
        self.assertEqual(developer.resolve(), self.env["DEVELOPER_DIR"].resolve())

    def test_preserves_current_links_and_regular_files(self):
        before = {name: (self.cwd / name).lstat() for name in self.paths}
        marker = self.cwd / "unrelated"
        marker.touch()
        self._create_lldbinit()

        self.assertTrue(marker.is_file())
        for name, previous in before.items():
            self.assertEqual(
                (self.cwd / name).lstat().st_ino, previous.st_ino, msg=name,
            )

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
