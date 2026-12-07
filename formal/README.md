# Formal proofs

Lean 4 models of the rules in
[`NOXTokenFinal.sol`](../contracts/token/src/NOXTokenFinal.sol), with
machine-checked proofs. The models use only Lean's core library (Lean
4.15.0, pinned in `lean-toolchain`). The tests check the rules on sampled
inputs; the proofs cover every input and every order of calls within the
models.

```sh
make proofs   # runs formal/check_axioms.sh
```

`check_axioms.sh` runs `lake build`, then `#print axioms` for each theorem
listed in `Axioms.lean`, and fails unless every one depends only on Lean's
standard axioms (`propext`, `Classical.choice` and `Quot.sound`). A `sorry`
fails the check.

## Theorems

| File | Models | Theorem | Statement |
|---|---|---|---|
| `NoxFinal/Tax.lean` | `lowerTax` | `run_le` | After any sequence of calls, neither rate is higher than at the start. |
| | | `lowerTax_lowers` | A successful call lowers at least one rate. |
| | | `zero_revokes` | Lowering both rates to zero revokes the caller's `TAX_ROLE`. |
| | | `fixed_after_revoke` | Without the role, every call reverts and the rates never change. |
| | | `from_live` | Starting from 0 and 300 basis points, the buy rate stays 0 and the sell rate stays at or below 300. |
| `NoxFinal/Fee.lean` | `_takeFee` | `conserved` | The amount received, the amount burned and the amount retained add up to the amount sent. |
| | | `zero_rate` | At a zero rate no fee is taken. |
| | | `fee_exact` | The fee is at most the rate times the amount. |
| `NoxFinal/Roles.lean` | `_authorizeUpgrade`, `grantRole`, `revokeRole`, `renounceRole`, `lowerTax` | `no_upgrade` | Every upgrade reverts. |
| | | `run_only_removes` | After any sequence of calls, every role held was already held before. |
| `NoxFinal/Resale.lean` | `_fresh`, `_setFresh`, `_checkResale`, `_passFresh` | `step_inv` | An account's fresh amount never exceeds its balance. |
| | | `sold_in_block_le_start` | Within one block, accounts cannot sell more into pairs than they held at the start of the block. |

`lowerTax_lowers` is built by `lake build` but is not listed in
`Axioms.lean`.

## Scope of the models

- Solidity's 256-bit integers are modelled as unbounded natural numbers. In the fee calculation, every intermediate product stays below 2^256 for any amount up to the total supply.
- In the resale model, pairs are outside the set of accounts: a purchase adds to an account and a sale removes from it.
- The role model covers every function that can change the role table after `initializeFinal`. The test `test_admin_functions_are_gone` checks that the earlier admin functions are absent.
- The proofs apply to the models, not to the compiled bytecode. `make verify` ties the bytecode to this source.
