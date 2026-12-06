#!/usr/bin/env python3
"""The final implementation keeps the proxy's storage exactly.

Reads the storage layout of NONOS_NOX_MAINNET_V3_1 (the layout the proxy
holds) and of NONOS_NOX_FINAL with `forge inspect`, and requires every V3_1
variable at the same slot and offset with the same type in the final, in
the same order, and nothing more in sequential storage. A variable the final
no longer uses keeps its place under a name with a leading underscore. The
EIP-3009 nonce map's ERC-7201 slot is recomputed from its namespace.

  python3 -I tools/layout_check.py      (from the repository root, forge and cast on PATH)
"""

import json
import re
import subprocess
import sys

OLD = "contracts/token/src/NOXTokenV3_1.sol:NONOS_NOX_MAINNET_V3_1"
NEW = "contracts/token/src/NOXTokenFinal.sol:NONOS_NOX_FINAL"
# Slots the final reads with a new meaning, by design. V3 kept a per-account
# block for its retired same-block guard; the final packs a block and an
# amount there, and any value V3 left reads as a past block.
RENAMED = {"lastTxBlock": "_boughtBlock"}


def layout(target):
    out = subprocess.run(["forge", "inspect", target, "storageLayout", "--json"],
                         capture_output=True, text=True, check=True).stdout
    d = json.loads(out)
    types = d["types"]

    def shape(t):
        """A type by its contents: a struct by its members, not by the contract that names it."""
        x = types[t]
        if "members" in x:
            return "struct{" + ",".join(f"{m['label']}:{shape(m['type'])}@{m['slot']}+{m['offset']}"
                                        for m in x["members"]) + "}"
        return x["label"]
    return [(int(v["slot"]), v["offset"], shape(v["type"]), v["label"]) for v in d["storage"]]


def erc7201(namespace):
    return int(subprocess.run(["cast", "index-erc7201", namespace], capture_output=True, text=True,
                              check=True).stdout.strip(), 16)


def main():
    old, new = layout(OLD), layout(NEW)
    bad = []
    src = open("contracts/token/src/NOXTransferAuthorization.sol").read()
    ns = re.search(r"erc7201:([\w.]+)", src).group(1)
    slot = int(re.search(r"AUTHORIZATION_SLOT = (0x[0-9a-fA-F]{64})", src).group(1), 16)
    if slot != erc7201(ns):
        bad.append(f"AUTHORIZATION_SLOT is {slot:#066x}, erc7201({ns}) is {erc7201(ns):#066x}")
    if len(old) != len(new):
        bad.append(f"{len(old)} variables in V3_1, {len(new)} in the final")
    for a, b in zip(old, new):
        name_ok = b[3].lstrip("_") == a[3].lstrip("_") or RENAMED.get(a[3]) == b[3]
        if a[:3] != b[:3] or not name_ok:
            bad.append(f"slot {a[0]} offset {a[1]}: V3_1 {a[3]} {a[2]}, final {b[3]} {b[2]} at slot {b[0]} offset {b[1]}")
    for line in bad:
        print("FAIL", line)
    last = max(s for s, _, _, _ in old)
    print(f"{len(old)} variables, slots 0 to {last}: " + ("identical" if not bad else f"{len(bad)} differences"))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
