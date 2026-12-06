#!/usr/bin/env python3
"""Run Slither on the live sources and fail on any finding not triaged.

docs/slither-triaged.json lists every finding Slither 0.11.3 reports, by
its stable id, with the verdict recorded in docs/AUDITS.md. A finding that
is not in that list, or a listed one that disappears, fails the check, so
the record and the code cannot drift apart. The live sources are never
edited to silence a finding: they must keep matching the deployed bytes.

  python3 -I tools/slither_check.py           check
  python3 -I tools/slither_check.py --write   rewrite the list (then triage)
"""

import json
import os
import subprocess
import sys
import tempfile

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
LIST = os.path.join(ROOT, "docs", "slither-triaged.json")


def findings():
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "slither.json")
        subprocess.run(["slither", ".", "--ignore-compile", "--filter-paths", "lib/|node_modules/|/test/",
                        "--exclude-dependencies", "--json", out], cwd=ROOT, capture_output=True, text=True)
        with open(out) as f:
            rows = json.load(f)["results"]["detectors"]
    return {r["id"]: {"impact": r["impact"], "check": r["check"],
                      "where": r["first_markdown_element"].split("#")[0]} for r in rows}


def main():
    got = findings()
    if "--write" in sys.argv:
        with open(LIST, "w") as f:
            json.dump(dict(sorted(got.items(), key=lambda kv: (kv[1]["impact"], kv[1]["check"], kv[0]))), f, indent=1)
        print(f"wrote {len(got)} findings to {LIST}")
        return
    with open(LIST) as f:
        known = json.load(f)
    new, gone = set(got) - set(known), set(known) - set(got)
    for i in sorted(new):
        print(f"NEW  {got[i]['impact']:<13} {got[i]['check']:<24} {got[i]['where']}")
    for i in sorted(gone):
        print(f"GONE {known[i]['impact']:<13} {known[i]['check']:<24} {known[i]['where']}")
    print(f"{len(got)} findings, {len(got) - len(new)} triaged, {len(new)} new, {len(gone)} gone")
    sys.exit(1 if new or gone else 0)


if __name__ == "__main__":
    main()
