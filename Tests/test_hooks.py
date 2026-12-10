import json
import pathlib
import subprocess
import sys
import tempfile
import unittest

SCRIPT = pathlib.Path(__file__).parent.parent / "scripts" / "hooks.py"
MARK = "# soft-gaze"
EXISTING = {
    "model": "opus",
    "hooks": {
        "Stop": [{"hooks": [{"type": "command", "command": "echo stop"}]}],
        "PreToolUse": [{"matcher": "Bash", "hooks": [{"type": "command", "command": "echo bash"}]}],
        "Notification": [{"hooks": [{"type": "command", "command": "echo note"}]}],
    },
}


class HooksTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.folder = pathlib.Path(folder.name)
        self.settings = self.folder / "settings.json"

    def write(self, data):
        self.settings.write_text(json.dumps(data, indent=2))

    def read(self):
        return json.loads(self.settings.read_text())

    def run_script(self, *arguments):
        return subprocess.run(
            [sys.executable, SCRIPT, *arguments, "--settings", self.settings], capture_output=True, text=True)

    def ours(self):
        return [(event, group.get("matcher"), hook["command"])
                for event, groups in self.read()["hooks"].items()
                for group in groups for hook in group["hooks"] if hook["command"].endswith(MARK)]

    def test_install_keeps_existing(self):
        self.write(EXISTING)
        self.assertEqual(self.run_script("install").returncode, 0)
        after = self.read()
        self.assertEqual(after["model"], "opus")
        for event, groups in EXISTING["hooks"].items():
            self.assertEqual(after["hooks"][event][:len(groups)], groups)
        self.assertEqual(
            {(event, matcher) for event, matcher, _ in self.ours()},
            {("Stop", None), ("StopFailure", None), ("PermissionRequest", None),
             ("PreToolUse", "AskUserQuestion")})
        self.assertEqual(
            {command for _, _, command in self.ours()},
            {'touch "$HOME/Library/Application Support/SoftGaze/nudge" 2>/dev/null || true # soft-gaze'})

    def test_remote_command(self):
        self.write({})
        self.run_script("install", "--remote")
        self.assertEqual(
            {command for _, _, command in self.ours()}, {"echo nudge >> ~/.soft-gaze-nudge # soft-gaze"})

    def test_install_twice_is_same(self):
        self.write(EXISTING)
        self.run_script("install")
        once = self.settings.read_bytes()
        self.run_script("install")
        self.assertEqual(self.settings.read_bytes(), once)

    def test_remove_restores(self):
        self.write(EXISTING)
        self.run_script("install")
        self.assertEqual(self.run_script("remove").returncode, 0)
        self.assertEqual(self.read(), EXISTING)

    def test_remove_keeps_his_hook_in_a_shared_group(self):
        self.write({"hooks": {"Stop": [{"hooks": [
            {"type": "command", "command": "echo mine"},
            {"type": "command", "command": "touch nudge # soft-gaze"}]}]}})
        self.run_script("remove")
        self.assertEqual(
            self.read(), {"hooks": {"Stop": [{"hooks": [{"type": "command", "command": "echo mine"}]}]}})

    def test_backup_written(self):
        self.write(EXISTING)
        original = self.settings.read_bytes()
        self.run_script("install")
        backups = list(self.folder.glob("settings.json.bak-*"))
        self.assertEqual([backup.read_bytes() for backup in backups], [original])

    def test_bad_json_untouched(self):
        self.settings.write_text("{oops")
        self.assertNotEqual(self.run_script("install").returncode, 0)
        self.assertEqual(self.settings.read_text(), "{oops")

    def test_missing_file_created(self):
        self.assertEqual(self.run_script("install").returncode, 0)
        self.assertEqual(len(self.ours()), 4)

    def test_symlink_is_kept(self):
        real = self.folder / "real.json"
        real.write_text(json.dumps(EXISTING))
        self.settings.symlink_to(real)
        self.run_script("install")
        self.assertTrue(self.settings.is_symlink())
        self.assertEqual(len(self.ours()), 4)

    def test_permissions_are_kept(self):
        self.write(EXISTING)
        self.settings.chmod(0o600)
        self.run_script("install")
        self.assertEqual(self.settings.stat().st_mode & 0o777, 0o600)
        self.assertEqual(len(self.ours()), 4)


if __name__ == "__main__":
    unittest.main()
