#!/usr/bin/env python3
"""Unit tests for gha_auto_rerun.py (no live GitHub API calls)."""

from __future__ import annotations

import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import gha_auto_rerun as rerun  # noqa: E402


def _job(
    *,
    conclusion: str = "cancelled",
    runner_id: int = 0,
    runner_name: str = "",
    steps: list | None = None,
    created_at: str = "2026-12-28T21:11:20Z",
    started_at: str = "2026-12-28T21:11:20Z",
) -> dict:
    return {
        "conclusion": conclusion,
        "runner_id": runner_id,
        "runner_name": runner_name,
        "steps": [] if steps is None else steps,
        "created_at": created_at,
        "started_at": started_at,
    }


class BackoffTests(unittest.TestCase):
    def test_grows_with_attempt_and_caps(self):
        self.assertEqual(rerun.backoff_minutes(1), 2)
        self.assertEqual(rerun.backoff_minutes(2), 4)
        self.assertEqual(rerun.backoff_minutes(7), 14)
        self.assertEqual(rerun.backoff_minutes(8), 14)  # cap
        self.assertEqual(
            [rerun.backoff_minutes(i) for i in range(1, 8)],
            [2, 4, 6, 8, 10, 12, 14],
        )


class NeverAssignedTests(unittest.TestCase):
    def test_dec28_release_job_shape(self):
        # Real shape from Release run 52386447699 / job 162057220265.
        job = _job(runner_id=0, runner_name="", steps=[])
        self.assertTrue(rerun.is_never_assigned_job(job))

    def test_dec28_ci_job_shape(self):
        job = _job(runner_id=0, steps=[])
        self.assertTrue(rerun.is_never_assigned_job(job))

    def test_started_equals_created_empty_steps(self):
        job = _job(
            runner_id=99,
            runner_name="ghost",
            steps=[],
            created_at="2026-12-28T21:00:00Z",
            started_at="2026-12-28T21:00:00Z",
        )
        # runner_id set but still no steps and timestamps equal → never left queue.
        self.assertTrue(rerun.is_never_assigned_job(job))

    def test_genuine_failure_has_steps(self):
        job = _job(
            conclusion="failure",
            runner_id=42,
            runner_name="GitHub Actions 100000",
            steps=[{"name": "Checkout", "conclusion": "success"}],
            created_at="2026-12-28T21:00:00Z",
            started_at="2026-12-28T21:00:05Z",
        )
        self.assertFalse(rerun.is_never_assigned_job(job))

    def test_success_not_never_assigned(self):
        job = _job(conclusion="success", runner_id=0, steps=[])
        self.assertFalse(rerun.is_never_assigned_job(job))


class ClassifyTests(unittest.TestCase):
    def test_empty_jobs_treated_as_never_assigned(self):
        self.assertEqual(rerun.classify_jobs([]), "never_assigned")

    def test_mixed_prefers_never_assigned(self):
        jobs = [
            _job(conclusion="cancelled", runner_id=0, steps=[]),
            _job(
                conclusion="failure",
                runner_id=1,
                runner_name="r",
                steps=[{"name": "x", "conclusion": "failure"}],
                started_at="2026-12-28T21:01:00Z",
            ),
        ]
        self.assertEqual(rerun.classify_jobs(jobs), "never_assigned")

    def test_genuine_only(self):
        jobs = [
            _job(
                conclusion="failure",
                runner_id=1,
                runner_name="r",
                steps=[{"name": "x", "conclusion": "failure"}],
                started_at="2026-12-28T21:01:00Z",
            )
        ]
        self.assertEqual(rerun.classify_jobs(jobs), "genuine_failure")


class DecideReleaseTests(unittest.TestCase):
    def test_never_assigned_up_to_max_attempts(self):
        ok, reason, api = rerun.decide(
            mode="release",
            run_attempt=7,
            conclusion="cancelled",
            classification="never_assigned",
            head_sha="abc",
            main_sha="abc",
            newer_run_exists=False,
            is_fork=False,
        )
        self.assertTrue(ok)
        self.assertEqual(api, "rerun")
        self.assertIn("never-assigned", reason)

        ok, _, _ = rerun.decide(
            mode="release",
            run_attempt=8,
            conclusion="cancelled",
            classification="never_assigned",
            head_sha="abc",
            main_sha="abc",
            newer_run_exists=False,
            is_fork=False,
        )
        self.assertFalse(ok)

    def test_genuine_failure_only_once(self):
        ok, _, api = rerun.decide(
            mode="release",
            run_attempt=1,
            conclusion="failure",
            classification="genuine_failure",
            head_sha="abc",
            main_sha="abc",
            newer_run_exists=False,
            is_fork=False,
        )
        self.assertTrue(ok)
        self.assertEqual(api, "rerun-failed-jobs")

        ok, reason, _ = rerun.decide(
            mode="release",
            run_attempt=2,
            conclusion="failure",
            classification="genuine_failure",
            head_sha="abc",
            main_sha="abc",
            newer_run_exists=False,
            is_fork=False,
        )
        self.assertFalse(ok)
        self.assertIn("genuine Release failure", reason)

    def test_main_moved_blocks_rerun(self):
        ok, reason, _ = rerun.decide(
            mode="release",
            run_attempt=1,
            conclusion="cancelled",
            classification="never_assigned",
            head_sha="old",
            main_sha="new",
            newer_run_exists=False,
            is_fork=False,
        )
        self.assertFalse(ok)
        self.assertIn("main has moved", reason)


class DecideCITests(unittest.TestCase):
    def test_never_assigned_allowed(self):
        ok, _, api = rerun.decide(
            mode="ci",
            run_attempt=1,
            conclusion="cancelled",
            classification="never_assigned",
            head_sha="abc",
            main_sha=None,
            newer_run_exists=False,
            is_fork=False,
        )
        self.assertTrue(ok)
        self.assertEqual(api, "rerun")

    def test_genuine_failure_never_rerun(self):
        ok, reason, _ = rerun.decide(
            mode="ci",
            run_attempt=1,
            conclusion="failure",
            classification="genuine_failure",
            head_sha="abc",
            main_sha=None,
            newer_run_exists=False,
            is_fork=False,
        )
        self.assertFalse(ok)
        self.assertIn("genuine CI failure", reason)

    def test_newer_run_blocks(self):
        ok, reason, _ = rerun.decide(
            mode="ci",
            run_attempt=1,
            conclusion="cancelled",
            classification="never_assigned",
            head_sha="abc",
            main_sha=None,
            newer_run_exists=True,
            is_fork=False,
        )
        self.assertFalse(ok)
        self.assertIn("newer CI run", reason)

    def test_fork_skipped(self):
        ok, reason, _ = rerun.decide(
            mode="ci",
            run_attempt=1,
            conclusion="cancelled",
            classification="never_assigned",
            head_sha="abc",
            main_sha=None,
            newer_run_exists=False,
            is_fork=True,
        )
        self.assertFalse(ok)
        self.assertIn("fork", reason)


class NewerRunHelperTests(unittest.TestCase):
    def test_has_newer_run(self):
        runs = [{"id": 10}, {"id": 20}, {"id": 5}]
        self.assertTrue(rerun.has_newer_run(runs, 10))
        self.assertFalse(rerun.has_newer_run(runs, 20))
        self.assertFalse(rerun.has_newer_run([], 1))


if __name__ == "__main__":
    unittest.main()
