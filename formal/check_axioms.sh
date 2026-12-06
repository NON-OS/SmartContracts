#!/usr/bin/env bash
# Builds the proofs, then fails unless every listed theorem uses only the
# standard axioms.
set -euo pipefail
cd "$(dirname "$0")"
lake build
out=$(lake env lean Axioms.lean)
echo "$out"
n=$(grep -c "depends on axioms\|does not depend on any axioms" <<<"$out")
want=$(grep -c "^#print axioms" Axioms.lean)
[ "$n" -eq "$want" ] || { echo "expected $want results, got $n"; exit 1; }
if grep -o "\[[^]]*\]" <<<"$out" | tr -d '[] ' | tr ',' '\n' | grep -vxE "propext|Classical.choice|Quot.sound|"; then
  echo "a theorem uses an axiom outside the standard three"; exit 1
fi
echo "all $want theorems use only the standard axioms"
