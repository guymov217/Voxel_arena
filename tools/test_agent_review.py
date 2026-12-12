"""Run with python3 tools/test_agent_review.py. No Godot installation needed."""
import contextlib
import io
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest import mock

if __package__:
    from . import agent_review as review
else:
    import agent_review as review


class RoleDefinitions(unittest.TestCase):
    def test_all_roles_and_their_suites_exist(self):
        roles = review.verify_roles()
        cards = (review.ROOT / ".codex/agents").glob("*.toml")
        self.assertEqual(set(roles), {path.stem for path in cards})
        self.assertEqual(len(roles), 12)
        self.assertIn("map_warmup", review.CHECKS["optimizer"])
        self.assertIn("monster_staging", review.CHECKS["optimizer"])
        self.assertTrue(all(review.CHECKS.values()))


class ReviewEvidence(unittest.TestCase):
    first = "ok   test_room.test_enter (2 ms)\n"
    second = "ok   test_room.test_exit (0 ms)\n"
    total = "2 passed, 0 failed\n"
    success = first + second + total

    def setUp(self):
        tmp = Path(self.enterContext(tempfile.TemporaryDirectory())).resolve()
        (tmp / ".git").mkdir()
        self.root = tmp / "extracted"
        self.enterContext(mock.patch.object(review, "ROOT", self.root))
        (self.root / "tests").mkdir(parents=True)
        (self.root / "tests/test_room.gd").write_text(
            "func test_enter() -> void:\n\tpass\nfunc test_exit():\n\tpass\n")

    def summarize(self, log):
        return review.summarize(log, ["test_room"])

    def test_only_complete_runner_output_passes(self):
        self.assertTrue(self.summarize(self.success)["complete"])
        for log in ("", "0 passed, 0 failed\n", self.first + self.second,
                    self.first + self.second + "1 passed, 0 failed\n",
                    self.success + self.total, self.total + self.first + self.second,
                    self.success.replace("ok   ", "ok\n"), self.success + "FAIL test_room.test_exit\n"):
            with self.subTest(log=log):
                self.assertFalse(self.summarize(log)["complete"])

    def test_fake_results_cannot_replace_a_missing_method(self):
        for log, key, expected in (
            (self.first + "1 passed, 0 failed\n", "missing_tests", "test_room.test_exit"),
            (self.first + self.first + self.total, "duplicate_tests", "test_room.test_enter"),
            (self.success.replace("test_exit", "test_fake"), "unexpected_tests", "test_room.test_fake"),
        ):
            with self.subTest(log=log):
                result = self.summarize(log)
                self.assertFalse(result["complete"])
                self.assertEqual(result[key], [expected])

    def test_broken_scripts_override_a_clean_total(self):
        for error in ("SCRIPT ERROR: Parse Error", "SHADER ERROR: unknown identifier",
                      "ERROR: Failed to load script res://room.gd"):
            with self.subTest(error=error):
                result = self.summarize(error + "\n" + self.success)
                self.assertFalse(result["complete"])
                self.assertEqual(result["diagnostics"], [error])

    def test_failed_method_is_reported_separately_from_skipped_methods(self):
        result = self.summarize(self.first + "FAIL test_room.test_exit (1 ms)\n1 passed, 2 failed\n")
        self.assertFalse(result["complete"])
        self.assertEqual(result["failed"], ["test_room.test_exit"])
        self.assertEqual(result["missing_tests"], [])

    def test_archive_does_not_inherit_surrounding_git_revision(self):
        with mock.patch.object(subprocess, "run") as run:
            self.assertEqual(review.source_revision(), ("source archive", []))
            run.assert_not_called()

    def test_engine_failure_overrides_success_and_earlier_evidence_is_preserved(self):
        (self.root / ".godot").mkdir()
        (self.root / ".godot/global_script_class_cache.cfg").touch()
        output = self.root / "out"
        argv = ["agent_review.py", "--role", "lead", "--role", "lead", "--output", str(output)]

        def simulate(command, **kwargs):
            self.assertEqual(command[-1], "test_room.gd")
            kwargs["stdout"].write(self.success)
            return subprocess.CompletedProcess(command, 7)

        self.enterContext(mock.patch.object(review, "CHECKS", {"lead": ("room",)}))
        self.enterContext(mock.patch.object(review, "verify_roles", return_value={}))
        self.enterContext(mock.patch("sys.argv", argv))
        console = self.enterContext(contextlib.redirect_stdout(io.StringIO()))
        self.enterContext(contextlib.redirect_stderr(io.StringIO()))
        with mock.patch.object(subprocess, "run", side_effect=simulate) as run:
            self.assertEqual(review.main(), 1)
            self.assertIn("Incomplete review", console.getvalue())
            report = json.loads((output / "review.json").read_text())
            self.assertFalse(report["complete"])
            self.assertEqual(report["exit_code"], 7)
            with self.assertRaises(SystemExit):
                review.main()
            run.assert_called_once()
        self.assertEqual((output / "godot.log").read_text(), self.success)


if __name__ == "__main__":
    unittest.main()
