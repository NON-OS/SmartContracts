#!/usr/bin/env python3
"""Rebuild every contract this repository says is live, exactly as it was
verified, and compare the result with what runs on Ethereum mainnet. An entry
without an address is a build not yet deployed: it is rebuilt and compared
with its recorded hash, so the code that will be deployed is fixed in advance.

For each entry in deployments/mainnet.json the tool compiles the listed
source units with the pinned solc release and the recorded settings (solc
standard JSON; source unit names as at verification, contents read from this
repository and from the pinned npm packages), then compares the runtime code
with the recorded hash of the on-chain code. Immutable values (a UUPS
implementation's own address, an owner set at construction) are masked at
the positions the compiler reports, as Sourcify does. A difference of one
byte fails.

  python3 -I tools/reproduce.py            offline: against the recorded hashes
  python3 -I tools/reproduce.py --rpc URL  also against the code at each address

solc is downloaded once from binaries.soliditylang.org into ~/.cache/nox-solc
and checked against the sha256 pinned below before it runs: the Linux build
on Linux, the macOS build on macOS. Both builds of a version give the same
bytes.
"""

import hashlib
import json
import os
import stat
import subprocess
import sys
import urllib.request

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
PLATFORM = "macosx-amd64" if sys.platform == "darwin" else "linux-amd64"
SOLC = {  # (platform, version) -> (release file, sha256), from binaries.soliditylang.org/<platform>/list.json
    ("linux-amd64", "0.8.20"): ("solc-linux-amd64-v0.8.20+commit.a1b79de6",
                                "0479d44fdf9c501c25337fdc540419f1593b884a87b47f023da4f1c700fda782"),
    ("linux-amd64", "0.8.24"): ("solc-linux-amd64-v0.8.24+commit.e11b9ed9",
                                "fb03a29a517452b9f12bcf459ef37d0a543765bb3bbc911e70a87d6a37c30d5f"),
    # macOS: 0.8.24 is a universal binary; 0.8.20 is x86-64 only and needs
    # Rosetta 2 on Apple silicon (softwareupdate --install-rosetta).
    ("macosx-amd64", "0.8.20"): ("solc-macosx-amd64-v0.8.20+commit.a1b79de6",
                                 "fc329945e0068e4e955d0a7b583776dc8d25e72ab657a044618a7ce7dd0519aa"),
    ("macosx-amd64", "0.8.24"): ("solc-macosx-amd64-v0.8.24+commit.e11b9ed9",
                                 "cc2d44c706905ccc382f484625dff61d741e0c24232d226f139a6835fc644f3f"),
}


def digest(data):
    """sha256 of the masked runtime: only this tool reads it, and the standard
    library has it, so the check needs nothing installed."""
    return "0x" + hashlib.sha256(data).hexdigest()


def solc(version):
    name, sha = SOLC[(PLATFORM, version)]
    path = os.path.join(os.path.expanduser("~/.cache/nox-solc"), name)
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        req = urllib.request.Request(f"https://binaries.soliditylang.org/{PLATFORM}/" + name,
                                     headers={"User-Agent": "nox-reproduce"})
        with urllib.request.urlopen(req, timeout=120) as r, open(path, "wb") as f:
            f.write(r.read())
    if hashlib.sha256(open(path, "rb").read()).hexdigest() != sha:
        raise SystemExit(f"{path}: sha256 is not the pinned {sha}")
    os.chmod(path, os.stat(path).st_mode | stat.S_IXUSR)
    return path


def read_source(unit, aliases):
    """The file behind a source unit name, as it was named at verification."""
    for prefix, local in aliases.items():
        if unit.startswith(prefix):
            unit = local + unit[len(prefix):]
            break
    with open(os.path.join(ROOT, unit)) as f:
        return f.read()


def compile_entry(e):
    std = {"language": "Solidity",
           "sources": {u: {"content": read_source(u, e.get("aliases", {}))} for u in e["sources"]},
           "settings": dict(e["settings"], outputSelection={"*": {"*": ["evm.deployedBytecode"]}})}
    out = json.loads(subprocess.run([solc(e["compiler"]), "--standard-json"], input=json.dumps(std),
                                    capture_output=True, text=True, check=True).stdout)
    errors = [x for x in out.get("errors", []) if x["severity"] == "error"]
    if errors:
        raise SystemExit(f"{e['name']}: {errors[0]['formattedMessage']}")
    unit, contract = e["target"].rsplit(":", 1)
    d = out["contracts"][unit][contract]["evm"]["deployedBytecode"]
    spans = [(r["start"], r["length"]) for refs in d.get("immutableReferences", {}).values() for r in refs]
    return bytes.fromhex(d["object"]), spans


def masked(code, spans):
    b = bytearray(code)
    for start, length in spans:
        b[start:start + length] = bytes(length)
    return bytes(b)


def chain_code(rpc, address):
    req = urllib.request.Request(rpc, json.dumps({"jsonrpc": "2.0", "id": 1, "method": "eth_getCode",
                                                  "params": [address, "latest"]}).encode(),
                                 {"Content-Type": "application/json", "User-Agent": "nox-reproduce"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return bytes.fromhex(json.load(r)["result"][2:])


def main():
    rpc = sys.argv[sys.argv.index("--rpc") + 1] if "--rpc" in sys.argv else None
    with open(os.path.join(ROOT, "deployments", "mainnet.json")) as f:
        entries = json.load(f)["contracts"]
    failed = 0
    for e in entries:
        built, spans = compile_entry(e)
        got = digest(masked(built, spans))
        ok = got == e["runtime_sha256_masked"] and len(built) == e["runtime_length"]
        where = e["address"] or "not deployed".ljust(42)
        line = f"{e['name']:<28} {where}  {'ok  ' if ok else 'FAIL'} rebuilt {got[:18]}"
        if rpc and e["address"]:
            live = chain_code(rpc, e["address"])
            same = len(live) == len(built) and masked(live, spans) == masked(built, spans)
            ok = ok and same
            line += f"  chain {'same' if same else 'DIFFERENT'}"
        print(line)
        failed += not ok
    print(f"{len(entries) - failed} of {len(entries)} contracts reproduce byte for byte")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
