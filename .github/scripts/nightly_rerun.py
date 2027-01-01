# SPDX-License-Identifier: AGPL-3.0-or-later
"""Decides whether a failed nightly platform run is rerun by itself (nightly-followup.yml; owner, 2027-01-01).

Reads GitHub's answer for one run attempt's jobs (`gh api repos/<repo>/actions/runs/<id>/attempts/1/jobs?per_page=100`)
on stdin and prints `rerun=true` or `rerun=false`, then `reason=…` (both lines fit into $GITHUB_OUTPUT).
It says true only when every failed job never got a runner, so a rerun can't hide a real failure. A lost job looks like
this in the recorded nightly runs (16 jobs, 24 to 30 December 2026; GitHub's note on them: "The job was not acquired by
Runner of type hosted even after multiple attempts"): conclusion `cancelled`, no steps, no runner, and given up 900 or
901 seconds after it was created. What looks similar and is not lost:
- a job that failed, or that GitHub cancelled at its time limit: it has a runner and steps;
- a job of a run somebody cancelled: it has a runner and steps, or, while it still waited, ended after seconds (2 to 15
  in the recorded runs). Hence the lower limit on the waiting time.
The jobs that only sum up or report the others fail because of them, so their failures don't count; anything else that
isn't known to be fine counts as a real failure.
Run with `--self-test` to check the decision (CI job `static-checks`).
"""
import json
import pathlib
import sys
from datetime import datetime

SUMMING = ("platform", "nightly-report")  # job names in platform.yml
_FINE = ("success", "skipped", "neutral")
_MIN_WAIT_SECONDS = 14 * 60


def _seconds(job):
    """How long the job lasted or waited, 0 when a time is missing."""
    start, end = job.get("started_at"), job.get("completed_at")
    if not start or not end:
        return 0
    return (datetime.fromisoformat(end) - datetime.fromisoformat(start)).total_seconds()


def never_started(job):
    """GitHub gave the job no runner and gave it up."""
    return (
        job.get("conclusion") == "cancelled"
        and not job.get("steps")
        and not job.get("runner_id")
        and _seconds(job) >= _MIN_WAIT_SECONDS
    )


def decide(answer):
    """(rerun, reason) for one attempt's jobs."""
    jobs = answer["jobs"]
    if answer["total_count"] != len(jobs):
        return False, f"only {len(jobs)} of {answer['total_count']} jobs are known"
    failed = [job for job in jobs if job.get("conclusion") not in _FINE]
    lost = [job["name"] for job in failed if never_started(job)]
    real = [job["name"] for job in failed if not never_started(job) and job["name"] not in SUMMING]
    if real:
        return False, f"failed for real: {', '.join(real)}" + (f"; never got a runner: {', '.join(lost)}" if lost else "")
    if not lost:
        return False, "no job without a runner"
    return True, f"only jobs that never got a runner failed: {', '.join(lost)}"


def _job(name, conclusion, steps, runner_id, started_at, completed_at):
    return {
        "name": name, "conclusion": conclusion, "steps": [{}] * steps, "runner_id": runner_id,
        "started_at": started_at, "completed_at": completed_at,
    }


def _answer(*jobs):
    fine = [
        _job("changes", "success", 5, 7, "2026-12-29T08:58:20Z", "2026-12-29T08:58:28Z"),
        _job("android-build (play)", "success", 25, 8, "2026-12-29T08:58:32Z", "2026-12-29T09:20:00Z"),
    ]
    return {"total_count": len(fine) + len(jobs), "jobs": [*fine, *jobs]}


# Jobs as GitHub answered them, trimmed to what the decision reads (the names of their time: two or three shards).
_LOST = _job("ios-test (tablet 1/2)", "cancelled", 0, 0, "2026-12-29T08:58:28Z", "2026-12-29T09:13:29Z")  # 52486409592
_LOST_BUILD = _job("ios-build", "cancelled", 0, 0, "2026-12-24T08:05:50Z", "2026-12-24T08:20:51Z")  # 51541956536
_FAILED = _job("ios-test (tablet 2/2)", "failure", 20, 1000007154, "2026-12-29T09:03:32Z", "2026-12-29T10:28:54Z")  # 52486409592
_FAILED_1 = _job("ios-test (phone 1/3)", "failure", 20, 1000009182, "2027-01-01T09:11:11Z", "2027-01-01T10:28:44Z")  # 53116952966
_FAILED_2 = _job("ios-test (tablet 1/3)", "failure", 20, 1000009181, "2027-01-01T09:11:14Z", "2027-01-01T10:29:22Z")  # 53116952966
_FAILED_3 = _job("ios-test (tablet 2/3)", "failure", 20, 1000009196, "2027-01-01T10:13:57Z", "2027-01-01T11:30:18Z")  # 53116952966
_PLATFORM = _job("platform", "failure", 5, 1000007185, "2026-12-29T10:37:56Z", "2026-12-29T10:38:02Z")  # 52486409592
_REPORT = _job("nightly-report", "success", 3, 1000007186, "2026-12-29T10:38:23Z", "2026-12-29T10:38:30Z")  # 52486409592
# Cancelled with their run (superseded pull request runs): still waiting, never due, and running (69 minutes).
_WAITING = _job("android-build (play)", "cancelled", 0, 0, "2026-12-31T18:11:06Z", "2026-12-31T18:11:08Z")  # 53014570102
_NOT_DUE = _job("nightly-report", "cancelled", 0, None, "2026-12-31T18:11:33Z", "2026-12-31T18:11:32Z")  # 53014570102
_RUNNING = _job("android-test (tablet 3/3)", "cancelled", 23, 1000006833, "2026-12-28T21:36:35Z", "2026-12-28T22:45:38Z")  # 52390670661
# Cancelled at its own time limit of 45 minutes (a job of ci.yml; no recorded platform job reached its limit).
_TIME_LIMIT = _job("checks", "cancelled", 30, 1000008014, "2026-12-30T11:05:46Z", "2026-12-30T11:51:09Z")  # 52736828113
# Made up: the summing job itself got no runner.
_LOST_PLATFORM = _job("platform", "cancelled", 0, 0, "2027-01-02T04:15:10Z", "2027-01-02T04:30:11Z")


def _self_test():
    cases = [
        # Nobody gave these jobs a runner, and nothing else failed.
        (True, _answer(_LOST, _PLATFORM, _REPORT)),
        (True, _answer(_LOST, _LOST_BUILD, _PLATFORM)),
        (True, _answer(_LOST_PLATFORM)),
        # The recorded nights: real failures, alone or beside lost jobs.
        (False, _answer(_FAILED_1, _FAILED_2, _FAILED_3, _PLATFORM, _REPORT)),
        (False, _answer(_LOST, _FAILED, _PLATFORM, _REPORT)),
        # A time limit and a cancelled run are no lost runner.
        (False, _answer(_TIME_LIMIT, _PLATFORM)),
        (False, _answer(_LOST, _TIME_LIMIT, _PLATFORM)),
        (False, _answer(_WAITING, _PLATFORM, _NOT_DUE)),
        (False, _answer(_LOST, _RUNNING, _PLATFORM)),
        # Nothing failed but the summing up, nothing failed, nothing ran (a run superseded while it waited).
        (False, _answer(_PLATFORM)),
        (False, _answer()),
        (False, {"total_count": 0, "jobs": []}),
        # An unknown or missing conclusion counts as a real failure; so does an incomplete list.
        (False, _answer(_LOST, {**_FAILED, "conclusion": "something_new"}, _PLATFORM)),
        (False, _answer(_LOST, {**_FAILED, "conclusion": None, "completed_at": None}, _PLATFORM)),
        (False, {**_answer(_LOST, _PLATFORM), "total_count": 101}),
    ]
    for number, (expected, answer) in enumerate(cases, 1):
        got, reason = decide(answer)
        assert got == expected, f"case {number}: expected {expected}, got {got} ({reason})"
        assert "\n" not in reason
    # The names above are the jobs' names in platform.yml: renamed there, a night would never be rerun.
    workflow = (pathlib.Path(__file__).parent.parent / "workflows" / "platform.yml").read_text()
    for name in SUMMING:
        assert f"|| '{name}' }}}}" in workflow or f"name: {name}\n" in workflow, f"no job named {name} in platform.yml"
    print(f"nightly_rerun self-test passed ({len(cases)} cases)")


if __name__ == "__main__":
    if sys.argv[1:] == ["--self-test"]:
        _self_test()
    else:
        rerun, why = decide(json.load(sys.stdin))
        print(f"rerun={'true' if rerun else 'false'}")
        print(f"reason={why}")
