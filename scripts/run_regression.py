#!/usr/bin/env python3
"""Run the UVM regression in Questa/ModelSim and create a CSV + Markdown summary."""
from __future__ import annotations

import argparse
import csv
import re
import shutil
import subprocess
from dataclasses import dataclass
from pathlib import Path

TESTS = ["mem_smoke_test", "mem_random_test", "mem_error_test", "mem_reset_test"]

@dataclass
class Result:
    test: str
    status: str
    errors: int
    log: str


def run(command: list[str], cwd: Path, log_path: Path) -> int:
    with log_path.open("w", encoding="utf-8") as log:
        proc = subprocess.run(command, cwd=cwd, stdout=log, stderr=subprocess.STDOUT, text=True)
    return proc.returncode


def parse_errors(log_text: str) -> int:
    # Captures standard UVM report summary such as "UVM_ERROR :    0".
    found = re.findall(r"UVM_ERROR\s*:\s*(\d+)", log_text)
    return int(found[-1]) if found else 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tests", nargs="*", default=TESTS, help="UVM test names")
    args = parser.parse_args()

    root = Path(__file__).resolve().parents[1]
    logs = root / "logs"
    logs.mkdir(exist_ok=True)

    if not shutil.which("vlog") or not shutil.which("vsim"):
        print("ERROR: Questa/ModelSim commands vlog and vsim were not found on PATH.")
        print("Open the Siemens simulator command prompt, set UVM_HOME, then run this script again.")
        return 2
    if not Path(str(Path.home())).exists() and not (Path.cwd()):
        return 2

    compile_log = logs / "compile.log"
    if not (root / "work").exists():
        rc = run(["vlib", "work"], root, compile_log)
        if rc != 0:
            print(f"Could not create Questa work library. See {compile_log}")
            return rc
    rc = run(["vlog", "-sv", "-f", "scripts/filelist.f"], root, compile_log)
    if rc != 0:
        print(f"Compilation failed. See {compile_log}")
        return rc

    results: list[Result] = []
    for test in args.tests:
        log_path = logs / f"{test}.log"
        rc = run(["vsim", "-c", "tb_top", f"+UVM_TESTNAME={test}", "-do", "run -all; quit -f"], root, log_path)
        text = log_path.read_text(encoding="utf-8", errors="replace")
        errors = parse_errors(text)
        status = "PASS" if rc == 0 and errors == 0 and "UVM_FATAL" not in text else "FAIL"
        results.append(Result(test, status, errors, str(log_path.relative_to(root))))
        print(f"{test}: {status} (UVM errors: {errors})")

    csv_path = logs / "regression_summary.csv"
    with csv_path.open("w", newline="", encoding="utf-8") as f:
        writer = csv.DictWriter(f, fieldnames=["test", "status", "uvm_errors", "log"])
        writer.writeheader()
        writer.writerows({"test": r.test, "status": r.status, "uvm_errors": r.errors, "log": r.log} for r in results)

    md_path = logs / "regression_summary.md"
    with md_path.open("w", encoding="utf-8") as f:
        f.write("# Regression Summary\n\n| Test | Status | UVM errors | Log |\n|---|---:|---:|---|\n")
        for r in results:
            f.write(f"| {r.test} | {r.status} | {r.errors} | `{r.log}` |\n")

    print(f"Wrote {csv_path} and {md_path}")
    return 0 if all(r.status == "PASS" for r in results) else 1

if __name__ == "__main__":
    raise SystemExit(main())
