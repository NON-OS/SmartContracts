/-!
# Upgrades and roles

In `NOXTokenFinal.sol`, `_authorizeUpgrade` always reverts, and `grantRole`
and `revokeRole` always revert (`UpgradesEnded`, `RolesFixed`). The only
writes to the role table after `initializeFinal` are `renounceRole` (the
caller drops its own role) and the revoke inside `lowerTax` at 0/0 (the
caller drops `TAX_ROLE`). Both remove; neither adds.

The model: a role table is a predicate on (role, account); each entry point
either reverts or returns the new table.
-/

namespace NoxFinal.Roles

abbrev Table := Nat → Nat → Bool

inductive Call where
  | upgrade (impl : Nat)
  | grant (role who : Nat)
  | revoke (role who : Nat)
  | renounce (role : Nat)
  | taxToZero

def TAX : Nat := 0

/-- One entry point, called by `caller`; `none` is a revert. -/
def step (t : Table) (caller : Nat) : Call → Option Table
  | .upgrade _ => none
  | .grant _ _ => none
  | .revoke _ _ => none
  | .renounce r => some fun r' a => if r' = r ∧ a = caller then false else t r' a
  | .taxToZero => if t TAX caller then some fun r a => if r = TAX ∧ a = caller then false else t r a
                  else none

def run (t : Table) : List (Nat × Call) → Table
  | [] => t
  | (who, c) :: rest => run ((step t who c).getD t) rest

/-- Every upgrade reverts. -/
theorem no_upgrade (t : Table) (who impl : Nat) : step t who (.upgrade impl) = none := rfl

/-- No call gives anyone a role. -/
theorem step_only_removes {t u : Table} {who : Nat} {c : Call} (h : step t who c = some u)
    (r a : Nat) : u r a = true → t r a = true := by
  cases c with
  | upgrade => cases h
  | grant => cases h
  | revoke => cases h
  | renounce r0 =>
    cases h
    intro hu
    by_cases hc : r = r0 ∧ a = who
    · simp [hc] at hu
    · simpa [hc] using hu
  | taxToZero =>
    simp only [step] at h
    split at h
    · cases h
      intro hu
      by_cases hc : r = TAX ∧ a = who
      · simp [hc] at hu
      · simpa [hc] using hu
    · cases h

/-- Whatever calls are made, in any order, the roles held afterwards were held
    before: the set of role holders can only shrink. -/
theorem run_only_removes (t : Table) (calls : List (Nat × Call)) (r a : Nat) :
    run t calls r a = true → t r a = true := by
  induction calls generalizing t with
  | nil => exact id
  | cons x rest ih =>
    obtain ⟨who, c⟩ := x
    intro h
    have h' := ih _ h
    cases hs : step t who c with
    | none => simpa [hs] using h'
    | some u => exact step_only_removes hs r a (by simpa [hs] using h')

end NoxFinal.Roles
