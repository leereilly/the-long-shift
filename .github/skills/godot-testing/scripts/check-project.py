#!/usr/bin/env python3
"""Check Godot imports and selected SceneTree suites, preserving failure logs."""

import argparse
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

ERROR = re.compile(r"^\s*(?:SCRIPT ERROR:|ERROR:)", re.MULTILINE)


def run_phase(command, project, log, timeout):
    log.parent.mkdir(parents=True, exist_ok=True)
    exit_code = None
    error = ""
    try:
        process = subprocess.run(
            command, cwd=project, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, timeout=timeout, check=False,
        )
        output = process.stdout or ""
        exit_code = process.returncode
        if exit_code:
            error = f"process exited {exit_code}"
        elif ERROR.search(output):
            error = "Godot reported errors despite a zero process exit"
    except subprocess.TimeoutExpired as failure:
        output = failure.stdout or ""
        if isinstance(output, bytes):
            output = output.decode("utf-8", errors="replace")
        error = f"timed out after {timeout} seconds"
    except OSError as failure:
        output = ""
        error = str(failure)
    log.write_text(output + (f"\nCHECK FAILED: {error}\n" if error else ""), encoding="utf-8")
    return {
        "command": command, "status": "failed" if error else "passed",
        "exit_code": exit_code, "log": str(log), "error": error,
    }


def check_project(
    project, godot, suites=None, graphical_suites=None, import_only=False, timeout=180,
):
    project = Path(project).resolve()
    if not (project / "project.godot").is_file():
        raise ValueError(f"Godot project not found: {project}")
    if not math.isfinite(timeout) or timeout <= 0:
        raise ValueError("timeout must be positive and finite")
    suites = list(suites or [])
    graphical_suites = list(graphical_suites or [])
    if import_only and (suites or graphical_suites):
        raise ValueError("--import-only cannot be combined with suites")
    if not import_only and not suites and not graphical_suites:
        if (project / "tests/run.gd").is_file():
            suites = ["res://tests/run.gd"]
    for suite in suites + graphical_suites:
        if not suite.startswith("res://"):
            raise ValueError(f"suite must be a res:// script: {suite}")
        path = (project / suite[6:]).resolve()
        if not path.is_relative_to(project) or not path.is_file() or path.suffix != ".gd":
            raise ValueError(f"suite not found within the project: {suite}")
    directory = project / "build/skill-checks"
    directory.mkdir(parents=True, exist_ok=True)
    (directory / ".gdignore").touch()
    phases = [
        ("import", [godot, "--headless", "--path", str(project), "--editor", "--import"]),
    ]
    for headless, cases in ((True, suites), (False, graphical_suites)):
        for index, suite in enumerate(cases, 1):
            name = f"{'headless' if headless else 'graphical'}-{index}"
            command = [godot] + (["--headless"] if headless else [])
            command += ["--path", str(project), "--script", suite]
            phases.append((name, command))
    report = {
        "project": str(project),
        "coverage": "import-and-suites" if suites or graphical_suites else "import-only",
        "phases": [],
    }
    for name, command in phases:
        phase = run_phase(command, project, directory / f"{name}.log", timeout)
        phase["name"] = name
        report["phases"].append(phase)
        if phase["status"] == "failed":
            break
    failed = any(phase["status"] == "failed" for phase in report["phases"])
    report["status"] = "failed" if failed else "passed"
    (directory / "report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return (1 if failed else 0), report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=Path.cwd())
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument("--suite", action="append", default=[])
    parser.add_argument("--graphical-suite", action="append", default=[])
    parser.add_argument("--import-only", action="store_true")
    parser.add_argument("--timeout", type=float, default=180)
    args = parser.parse_args()
    executable = shutil.which(args.godot)
    if executable is None:
        parser.error(f"Godot executable not found: {args.godot}; set GODOT_BIN or --godot")
    try:
        code, report = check_project(
            args.project, executable, args.suite, args.graphical_suite,
            args.import_only, args.timeout,
        )
    except ValueError as error:
        parser.error(str(error))
    print(json.dumps(report, indent=2))
    return code


if __name__ == "__main__":
    sys.exit(main())
