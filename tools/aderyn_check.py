#!/usr/bin/env python3
"""Run Aderyn on each set of live sources and fail on any finding not triaged.

Aderyn runs once per set (contracts/token/src, contracts/staking/src,
contracts/zsp/src), since the sets use different compilers. Every finding,
keyed by set, detector, file and line, is listed in
docs/aderyn-triaged.json with its verdict in docs/AUDITS.md. A finding not
in the list, or a listed one that disappears, fails the check; the live
sources are never edited to silence one.

  python3 -I tools/aderyn_check.py           check
  python3 -I tools/aderyn_check.py --write   rewrite the list (then triage)
"""

import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
LIST = os.path.join(ROOT, "docs", "aderyn-triaged.json")
SETS = ("token", "staking", "zsp")


def findings():
    out = {}
    with tempfile.TemporaryDirectory() as tmp:
        for s in SETS:
            report = os.path.join(tmp, s + ".json")
            subprocess.run(["aderyn", ".", "--src", f"contracts/{s}/src", "-o", report], cwd=ROOT,
                           capture_output=True, text=True, check=True)
            with open(report) as f:
                d = json.load(f)
            for sev in ("high_issues", "low_issues"):
                for issue in d[sev]["issues"]:
                    for x in issue["instances"]:
                        key = f"{s}:{issue['detector_name']}:{x['contract_path'].split('/')[-1]}:{x['line_no']}"
                        out[key] = sev.split("_")[0]
    return out


def main():
    got = findings()
    if "--write" in sys.argv:
        with open(LIST, "w") as f:
            json.dump(dict(sorted(got.items())), f, indent=1)
        print(f"wrote {len(got)} findings to {LIST}")
        return
    with open(LIST) as f:
        known = json.load(f)
    new, gone = sorted(set(got) - set(known)), sorted(set(known) - set(got))
    for k in new:
        print("NEW ", got[k], k)
    for k in gone:
        print("GONE", known[k], k)
    print(f"{len(got)} findings, {len(got) - len(new)} triaged, {len(new)} new, {len(gone)} gone")
    sys.exit(1 if new or gone else 0)


if __name__ == "__main__":
    main()
