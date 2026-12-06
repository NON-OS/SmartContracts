/-!
# The tax power

`lowerTax(buyBps, sellBps)` in `NOXTokenFinal.sol`: neither rate may rise and
one must fall; at zero buy and zero sell the caller's `TAX_ROLE` is revoked in
the same call. Nothing else writes `buyBps` or `sellBps` after
`initializeFinal`.

The model keeps the two rates and whether the role is held. A call returns the
new state, or `none` when the contract reverts.
-/

namespace NoxFinal.Tax

structure St where
  buy : Nat
  sell : Nat
  role : Bool
deriving DecidableEq, Repr

/-- `lowerTax`, called by the holder of `TAX_ROLE` (`none` is a revert). -/
def lowerTax (s : St) (b c : Nat) : Option St :=
  if !s.role then none
  else if b > s.buy || c > s.sell || (b == s.buy && c == s.sell) then none
  else some { buy := b, sell := c, role := !(b == 0 && c == 0) }

/-- A run of calls; a reverted call leaves the state as it was. -/
def run (s : St) : List (Nat × Nat) → St
  | [] => s
  | (b, c) :: rest => run ((lowerTax s b c).getD s) rest

theorem lowerTax_le {s t : St} {b c : Nat} (h : lowerTax s b c = some t) :
    t.buy ≤ s.buy ∧ t.sell ≤ s.sell := by
  unfold lowerTax at h
  split at h
  · contradiction
  · split at h
    · contradiction
    · rename_i h2
      simp only [Bool.or_eq_true, decide_eq_true_eq, beq_iff_eq, Bool.and_eq_true, not_or,
        not_and] at h2
      cases h; exact ⟨Nat.le_of_not_lt h2.1.1, Nat.le_of_not_lt h2.1.2⟩

/-- A successful call lowers at least one rate. -/
theorem lowerTax_lowers {s t : St} {b c : Nat} (h : lowerTax s b c = some t) :
    t.buy < s.buy ∨ t.sell < s.sell := by
  unfold lowerTax at h
  split at h
  · contradiction
  · split at h
    · contradiction
    · rename_i h2
      simp only [Bool.or_eq_true, decide_eq_true_eq, beq_iff_eq, Bool.and_eq_true, not_or,
        not_and] at h2
      cases h
      simp only
      omega

/-- The tax never rises, whatever calls are made, in any order. -/
theorem run_le (s : St) (calls : List (Nat × Nat)) :
    (run s calls).buy ≤ s.buy ∧ (run s calls).sell ≤ s.sell := by
  induction calls generalizing s with
  | nil => exact ⟨Nat.le_refl _, Nat.le_refl _⟩
  | cons x rest ih =>
    obtain ⟨b, c⟩ := x
    simp only [run]
    cases h : lowerTax s b c with
    | none => simpa using ih s
    | some t =>
      have := lowerTax_le h
      have := ih t
      simp only [Option.getD_some]
      omega

/-- Without the role every call reverts. -/
theorem no_role_no_change (s : St) (h : s.role = false) (b c : Nat) :
    lowerTax s b c = none := by
  simp [lowerTax, h]

/-- Reaching zero buy and zero sell revokes the role in the same call. -/
theorem zero_revokes {s t : St} (h : lowerTax s 0 0 = some t) : t.role = false := by
  unfold lowerTax at h
  split at h
  · contradiction
  · split at h
    · contradiction
    · cases h; rfl

/-- Once the role is gone the tax is fixed for good. -/
theorem fixed_after_revoke (s : St) (h : s.role = false) (calls : List (Nat × Nat)) :
    run s calls = s := by
  induction calls with
  | nil => rfl
  | cons x rest ih =>
    obtain ⟨b, c⟩ := x
    simp only [run, no_role_no_change s h b c, Option.getD_none]
    exact ih

/-- The live settings, buy 0 and sell 300 bps, can only go down to 0 and 0. -/
theorem from_live (calls : List (Nat × Nat)) :
    (run ⟨0, 300, true⟩ calls).buy = 0 ∧ (run ⟨0, 300, true⟩ calls).sell ≤ 300 := by
  have := run_le ⟨0, 300, true⟩ calls
  simp only at this
  omega

end NoxFinal.Tax
