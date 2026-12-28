#!/usr/bin/env python3
"""Decide and request auto re-runs for GitHub Actions after macOS runner starvation.

Used by `.github/workflows/auto-rerun-release.yml` and `auto-rerun-ci.yml`.
Uses only GITHUB_TOKEN (via `gh`) — no extra secrets or paid tools.

Retry policy
------------
* Never-assigned / queue cancels (runner_id 0, empty steps): up to MAX_ATTEMPTS
  total attempts (run_attempt 1..MAX_ATTEMPTS).
* Genuine build/test failures (Release only): at most GENUINE_FAILURE_MAX_ATTEMPTS
  total attempts (one automatic re-run).
* CI never re-runs genuine test failures.
* Before re-running, sleep BACKOFF_MINUTES_PER_ATTEMPT * run_attempt minutes
  (capped), so requests are spaced out while staying on cheap ubuntu-latest.
* Release: refuse if main has moved (would displace a newer release-main run).
* CI: refuse if a newer CI run exists for the same branch (cancel-in-progress
  supersession), and skip fork pull requests.

GitHub caps a single workflow run at 50 re-runs; our budget stays well below that.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import time
from typing import Any

# Total attempts for never-assigned / GitHub queue cancels (attempt 1 + 7 re-runs).
MAX_ATTEMPTS = 8
# Genuine Release failures: allow one automatic re-run only (attempts 1 and 2).
GENUINE_FAILURE_MAX_ATTEMPTS = 2
# Backoff before requesting re-run of attempt N → N+1: N * this many minutes.
BACKOFF_MINUTES_PER_ATTEMPT = 2
BACKOFF_MINUTES_CAP = 14

# Job conclusions that indicate something went wrong enough to consider a re-run.
_FAILED_CONCLUSIONS = frozenset({"cancelled", "failure"})


def backoff_minutes(run_attempt: int) -> int:
    """Minutes to wait before requesting the next attempt."""
    if run_attempt < 1:
        return BACKOFF_MINUTES_PER_ATTEMPT
    return min(run_attempt * BACKOFF_MINUTES_PER_ATTEMPT, BACKOFF_MINUTES_CAP)


def is_never_assigned_job(job: dict[str, Any]) -> bool:
    """True when GitHub never gave the job a hosted runner.

    Observed Dec 2026 on macos-latest: conclusion cancelled after ~15 minutes,
    runner_id 0, empty runner_name, steps [], started_at == created_at.
    """
    if job.get("conclusion") not in _FAILED_CONCLUSIONS:
        return False
    steps = job.get("steps") or []
    runner_id = job.get("runner_id") or 0
    runner_name = (job.get("runner_name") or "").strip()
    if runner_id == 0 and len(steps) == 0:
        return True
    if len(steps) == 0 and not runner_name:
        return True
    # started_at equals created_at and no steps ⇒ never left the queue.
    created = job.get("created_at") or ""
    started = job.get("started_at") or ""
    if created and started and created == started and len(steps) == 0:
        return True
    return False


def classify_jobs(jobs: list[dict[str, Any]]) -> str:
    """Classify a completed run's jobs.

    Returns:
      never_assigned — at least one failed/cancelled job never got a runner,
                       or the run failed/cancelled with no failed job rows
                       (queued cancel with empty job list edge case).
      genuine_failure — failed/cancelled jobs all had a runner / steps.
      nothing_to_rerun — no failed or cancelled jobs.
    """
    interesting = [j for j in jobs if j.get("conclusion") in _FAILED_CONCLUSIONS]
    if not interesting:
        # Run-level failure/cancel with no job-level failures (e.g. pending
        # cancel before jobs materialize) — treat as runner starvation.
        return "never_assigned"
    if any(is_never_assigned_job(j) for j in interesting):
        return "never_assigned"
    return "genuine_failure"


def has_newer_run(runs: list[dict[str, Any]], run_id: int) -> bool:
    """True if any listed run is newer than run_id (same workflow listing)."""
    return any(int(r.get("id") or 0) > run_id for r in runs)


def decide(
    *,
    mode: str,
    run_attempt: int,
    conclusion: str,
    classification: str,
    head_sha: str,
    main_sha: str | None,
    newer_run_exists: bool,
    is_fork: bool,
) -> tuple[bool, str, str]:
    """Return (should_rerun, reason, rerun_api): rerun_api is 'rerun' or 'rerun-failed-jobs'."""
    if conclusion not in _FAILED_CONCLUSIONS:
        return False, f"conclusion={conclusion}; nothing to re-run", ""

    if mode == "ci" and is_fork:
        return False, "fork pull request; skipping auto re-run", ""

    if run_attempt >= MAX_ATTEMPTS:
        return False, f"retry budget exhausted (run_attempt={run_attempt}>={MAX_ATTEMPTS})", ""

    if mode == "release":
        if main_sha and head_sha and head_sha != main_sha:
            return (
                False,
                f"main has moved to {main_sha}; not re-running {head_sha} "
                "(would displace newer release-main concurrency)",
                "",
            )
    elif mode == "ci":
        if newer_run_exists:
            return (
                False,
                "newer CI run exists for this branch/PR "
                "(cancel-in-progress supersession); not re-running",
                "",
            )
    else:
        raise ValueError(f"unknown mode: {mode}")

    if classification == "never_assigned":
        return (
            True,
            f"never-assigned/queue cancel — re-run allowed "
            f"(attempt {run_attempt}/{MAX_ATTEMPTS})",
            "rerun",
        )

    if classification == "genuine_failure":
        if mode == "ci":
            return False, "genuine CI failure; not auto-re-running test/build failures", ""
        if run_attempt >= GENUINE_FAILURE_MAX_ATTEMPTS:
            return (
                False,
                f"genuine Release failure already at attempt {run_attempt}; "
                f"cap is {GENUINE_FAILURE_MAX_ATTEMPTS}",
                "",
            )
        return (
            True,
            f"genuine Release failure — one re-run of failed jobs "
            f"(attempt {run_attempt}/{GENUINE_FAILURE_MAX_ATTEMPTS})",
            "rerun-failed-jobs",
        )

    return False, f"unexpected classification={classification}", ""


def _gh_json(args: list[str]) -> Any:
    env = os.environ.copy()
    if "GH_TOKEN" not in env and "GITHUB_TOKEN" in env:
        env["GH_TOKEN"] = env["GITHUB_TOKEN"]
    proc = subprocess.run(
        ["gh", "api", *args],
        check=True,
        capture_output=True,
        text=True,
        env=env,
    )
    return json.loads(proc.stdout) if proc.stdout.strip() else None


def _gh_post(path: str) -> None:
    env = os.environ.copy()
    if "GH_TOKEN" not in env and "GITHUB_TOKEN" in env:
        env["GH_TOKEN"] = env["GITHUB_TOKEN"]
    subprocess.run(
        ["gh", "api", "-X", "POST", path],
        check=True,
        capture_output=True,
        text=True,
        env=env,
    )


def _fetch_jobs(repository: str, run_id: int) -> list[dict[str, Any]]:
    data = _gh_json([f"repos/{repository}/actions/runs/{run_id}/jobs?per_page=100"])
    return list(data.get("jobs") or [])


def _fetch_main_sha(repository: str) -> str:
    data = _gh_json([f"repos/{repository}/commits/main"])
    return str(data["sha"])


def _fetch_ci_runs(repository: str, branch: str, event: str) -> list[dict[str, Any]]:
    # Newest first. Filter by branch + original event so push-to-main and PR runs
    # do not suppress each other.
    path = (
        f"repos/{repository}/actions/workflows/ci.yml/runs"
        f"?branch={branch}&event={event}&per_page=20"
    )
    data = _gh_json([path])
    return list(data.get("workflow_runs") or [])


def run_from_env() -> int:
    """Entrypoint for GitHub Actions helper jobs."""
    mode = os.environ["AUTO_RERUN_MODE"]  # release | ci
    repository = os.environ["REPOSITORY"]
    run_id = int(os.environ["RUN_ID"])
    run_attempt = int(os.environ["RUN_ATTEMPT"])
    conclusion = os.environ["CONCLUSION"]
    head_sha = os.environ["HEAD_SHA"]
    head_branch = os.environ.get("HEAD_BRANCH", "")
    event = os.environ.get("EVENT_NAME", "")
    is_fork = os.environ.get("IS_FORK", "false").lower() in ("1", "true", "yes")

    print(
        f"{mode} run {run_id} attempt {run_attempt} concluded {conclusion} "
        f"branch={head_branch!r} event={event!r} fork={is_fork}"
    )

    jobs = _fetch_jobs(repository, run_id)
    classification = classify_jobs(jobs)
    never_count = sum(1 for j in jobs if is_never_assigned_job(j))
    failed_count = sum(1 for j in jobs if j.get("conclusion") in _FAILED_CONCLUSIONS)
    print(
        f"classification={classification} never_assigned_jobs={never_count} "
        f"failed_or_cancelled_jobs={failed_count}"
    )

    main_sha: str | None = None
    newer = False
    if mode == "release":
        main_sha = _fetch_main_sha(repository)
    elif mode == "ci":
        if not head_branch:
            print("HEAD_BRANCH missing; refusing CI re-run")
            return 0
        runs = _fetch_ci_runs(repository, head_branch, event or "push")
        newer = has_newer_run(runs, run_id)
        print(f"newer_ci_run_exists={newer} (scanned {len(runs)} recent runs)")

    should, reason, api = decide(
        mode=mode,
        run_attempt=run_attempt,
        conclusion=conclusion,
        classification=classification,
        head_sha=head_sha,
        main_sha=main_sha,
        newer_run_exists=newer,
        is_fork=is_fork,
    )
    print(reason)
    if not should:
        return 0

    wait = backoff_minutes(run_attempt)
    print(
        f"Backing off {wait} minute(s) before requesting re-run "
        f"(schedule: {BACKOFF_MINUTES_PER_ATTEMPT}×attempt, cap {BACKOFF_MINUTES_CAP})"
    )
    time.sleep(wait * 60)

    # Re-check staleness after backoff so a merge during the wait still wins.
    if mode == "release":
        main_sha = _fetch_main_sha(repository)
        if head_sha != main_sha:
            print(f"main moved to {main_sha} during backoff; not re-running.")
            return 0
    elif mode == "ci":
        runs = _fetch_ci_runs(repository, head_branch, event or "push")
        if has_newer_run(runs, run_id):
            print("Newer CI run appeared during backoff; not re-running.")
            return 0

    path = f"repos/{repository}/actions/runs/{run_id}/{api}"
    print(f"POST {path}")
    _gh_post(path)
    print(
        f"Re-run requested for {mode} run {run_id} "
        f"(next attempt will be {run_attempt + 1})."
    )
    return 0


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "command",
        nargs="?",
        default="run",
        choices=("run", "print-constants"),
        help="run: execute from env (Actions). print-constants: dump policy numbers.",
    )
    args = parser.parse_args(argv)
    if args.command == "print-constants":
        print(
            json.dumps(
                {
                    "MAX_ATTEMPTS": MAX_ATTEMPTS,
                    "GENUINE_FAILURE_MAX_ATTEMPTS": GENUINE_FAILURE_MAX_ATTEMPTS,
                    "BACKOFF_MINUTES_PER_ATTEMPT": BACKOFF_MINUTES_PER_ATTEMPT,
                    "BACKOFF_MINUTES_CAP": BACKOFF_MINUTES_CAP,
                    "backoff_schedule_minutes": [
                        backoff_minutes(i) for i in range(1, MAX_ATTEMPTS)
                    ],
                },
                indent=2,
            )
        )
        return 0
    return run_from_env()


if __name__ == "__main__":
    sys.exit(main())
