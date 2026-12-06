/-!
# The same-block resale rule

`_fresh`, `_setFresh`, `_checkResale` and `_passFresh` in `NOXTokenFinal.sol`.
NOX that comes out of a pair in a block is fresh for that block. A transfer
between accounts passes on fresh NOX first, up to the amount sent. A transfer
into a pair (a sell) is refused when it would use fresh NOX. A transfer to
address zero or to the token contract (a burn, a fee) passes nothing on. At
the next block every fresh amount reads as zero.

The model keeps each account's balance and fresh amount; pairs sit outside
it, so a buy only adds and a sell only removes. The result: within one block
the accounts can sell into pairs at most what they held when the block
began. NOX bought in a block cannot be sold in it, however it is passed
around first.
-/

namespace NoxFinal.Resale

structure St where
  bal : Nat → Nat
  fresh : Nat → Nat

inductive Op where
  /-- A pair sends `x` to `a`. -/
  | buy (a x : Nat)
  /-- `a` sends `x` to another account `b`. -/
  | send (a b x : Nat)
  /-- `a` sends `x` into a pair. -/
  | sell (a x : Nat)
  /-- `a` burns `x`, or sends it to the token contract. -/
  | out (a x : Nat)

def upd (f : Nat → Nat) (a v : Nat) : Nat → Nat := fun u => if u = a then v else f u

/-- One transfer; `none` is a revert. -/
def step (s : St) : Op → Option St
  | .buy a x => some ⟨upd s.bal a (s.bal a + x), upd s.fresh a (s.fresh a + x)⟩
  | .send a b x =>
    if a = b ∨ s.bal a < x then none
    else
      let m := min x (s.fresh a)
      let s1 : St := ⟨upd s.bal a (s.bal a - x), upd s.fresh a (s.fresh a - m)⟩
      some ⟨upd s1.bal b (s1.bal b + x), upd s1.fresh b (s1.fresh b + m)⟩
  | .sell a x =>
    if s.bal a < x then none
    else if s.fresh a ≠ 0 ∧ x > s.bal a - s.fresh a then none
    else some ⟨upd s.bal a (s.bal a - x), s.fresh⟩
  | .out a x =>
    if s.bal a < x then none
    else some ⟨upd s.bal a (s.bal a - x), upd s.fresh a (s.fresh a - min x (s.fresh a))⟩

def sold : Op → Nat
  | .sell _ x => x
  | _ => 0

def touches : Op → List Nat
  | .buy a _ => [a]
  | .send a b _ => [a, b]
  | .sell a _ => [a]
  | .out a _ => [a]

/-- Fresh NOX is part of the balance. -/
def Inv (s : St) : Prop := ∀ u, s.fresh u ≤ s.bal u

theorem step_inv {s t : St} {o : Op} (hi : Inv s) (h : step s o = some t) : Inv t := by
  intro u
  cases o with
  | buy a x =>
    cases h; simp only [upd]; split <;> have := hi u <;> have := hi a <;> omega
  | send a b x =>
    simp only [step] at h
    split at h
    · cases h
    · rename_i hab
      cases h
      simp only [upd]
      have := hi u; have := hi a; have := hi b
      split <;> split <;> (try split) <;> (try split) <;> simp_all <;> omega
  | sell a x =>
    simp only [step] at h
    by_cases hx : s.bal a < x
    · simp [hx] at h
    · by_cases hf : s.fresh a ≠ 0 ∧ x > s.bal a - s.fresh a
      · simp [hx, hf] at h
      · simp only [hx, hf, if_false] at h
        cases h
        have := hi u; have ia := hi a
        simp only [upd]
        split
        · rename_i e; subst e
          by_cases h0 : s.fresh u = 0
          · omega
          · have : ¬ x > s.bal u - s.fresh u := fun g => hf ⟨h0, g⟩
            omega
        · omega
  | out a x =>
    simp only [step] at h
    split at h
    · cases h
    · cases h; simp only [upd]; split <;> have := hi u <;> have := hi a <;> omega

/-- NOX free to sell: the balance less its fresh part. -/
def free (s : St) (u : Nat) : Nat := s.bal u - s.fresh u

def total (g : Nat → Nat) : List Nat → Nat
  | [] => 0
  | u :: rest => g u + total g rest

theorem total_congr (g h : Nat → Nat) (us : List Nat) (e : ∀ u ∈ us, g u = h u) :
    total g us = total h us := by
  induction us with
  | nil => rfl
  | cons u rest ih =>
    simp only [total]
    rw [e u (List.mem_cons_self _ _), ih (fun v hv => e v (List.mem_cons_of_mem _ hv))]

/-- Changing one account's value changes the total by exactly that difference. -/
theorem total_point (g h : Nat → Nat) (a : Nat) (us : List Nat) (nd : us.Nodup) (ha : a ∈ us)
    (e : ∀ u, u ≠ a → g u = h u) : total h us + g a = total g us + h a := by
  induction us with
  | nil => cases ha
  | cons u rest ih =>
    rw [List.nodup_cons] at nd
    simp only [total]
    by_cases hu : u = a
    · subst hu
      have : total g rest = total h rest :=
        total_congr g h rest (fun v hv => e v (fun hva => nd.1 (hva ▸ hv)))
      omega
    · have ha' : a ∈ rest := by
        cases ha with
        | head => exact absurd rfl hu
        | tail _ h => exact h
      have := ih nd.2 ha'
      have := e u hu
      omega

/-- Each step: what is sold comes out of the free total, and nothing else adds to it. -/
theorem step_free {s t : St} {o : Op} (us : List Nat) (nd : us.Nodup) (hi : Inv s)
    (ht : ∀ a ∈ touches o, a ∈ us) (h : step s o = some t) :
    total (free t) us + sold o ≤ total (free s) us := by
  cases o with
  | buy a x =>
    cases h
    have := total_point (free s) (free ⟨upd s.bal a (s.bal a + x), upd s.fresh a (s.fresh a + x)⟩)
      a us nd (ht a (by simp [touches])) (by intro u hu; simp [free, upd, hu])
    simp only [free, upd, if_pos] at this
    simp only [sold]
    omega
  | send a b x =>
    simp only [step] at h
    split at h
    · cases h
    · rename_i hab
      have hab' : a ≠ b := fun e => hab (Or.inl e)
      have hx : x ≤ s.bal a := Nat.le_of_not_lt (fun l => hab (Or.inr l))
      cases h
      let s1 : St := ⟨upd s.bal a (s.bal a - x), upd s.fresh a (s.fresh a - min x (s.fresh a))⟩
      have p1 := total_point (free s) (free s1) a us nd (ht a (by simp [touches]))
        (by intro u hu; simp [s1, free, upd, hu])
      have p2 := total_point (free s1)
        (free ⟨upd s1.bal b (s1.bal b + x), upd s1.fresh b (s1.fresh b + min x (s.fresh a))⟩)
        b us nd (ht b (by simp [touches])) (by intro u hu; simp [free, upd, hu])
      have ia := hi a
      have ib := hi b
      simp only [s1, free, upd, if_pos, Ne.symm hab', if_false] at p1 p2 ⊢
      simp only [sold]
      omega
  | sell a x =>
    simp only [step] at h
    by_cases hx : s.bal a < x
    · simp [hx] at h
    · by_cases hf : s.fresh a ≠ 0 ∧ x > s.bal a - s.fresh a
      · simp [hx, hf] at h
      · simp only [hx, hf, if_false] at h
        cases h
        have p := total_point (free s) (free ⟨upd s.bal a (s.bal a - x), s.fresh⟩) a us nd
          (ht a (by simp [touches])) (by intro u hu; simp [free, upd, hu])
        have ia := hi a
        simp only [free, upd, if_pos] at p
        simp only [sold]
        by_cases h0 : s.fresh a = 0
        · omega
        · have : ¬ x > s.bal a - s.fresh a := fun g => hf ⟨h0, g⟩
          omega
  | out a x =>
    simp only [step] at h
    split at h
    · cases h
    · cases h
      have p := total_point (free s)
        (free ⟨upd s.bal a (s.bal a - x), upd s.fresh a (s.fresh a - min x (s.fresh a))⟩) a us nd
        (ht a (by simp [touches])) (by intro u hu; simp [free, upd, hu])
      have ia := hi a
      simp only [free, upd, if_pos] at p
      simp only [sold]
      omega

/-- A block's transfers, in order; a reverted one changes nothing. -/
def run (s : St) : List Op → St × Nat
  | [] => (s, 0)
  | o :: rest =>
    match step s o with
    | none => run s rest
    | some t => let r := run t rest; (r.1, sold o + r.2)

theorem run_bound (s : St) (ops : List Op) (us : List Nat) (nd : us.Nodup) (hi : Inv s)
    (ht : ∀ o ∈ ops, ∀ a ∈ touches o, a ∈ us) :
    (run s ops).2 + total (free (run s ops).1) us ≤ total (free s) us := by
  induction ops generalizing s with
  | nil => simp [run]
  | cons o rest ih =>
    have htr : ∀ o' ∈ rest, ∀ a ∈ touches o', a ∈ us := fun o' h => ht o' (List.mem_cons_of_mem _ h)
    simp only [run]
    split
    · exact ih s hi htr
    · rename_i t h
      have := step_free us nd hi (ht o (List.mem_cons_self _ _)) h
      have := ih t (step_inv hi h) htr
      simp only
      omega

/-- At the start of a block no amount is fresh. -/
def NewBlock (s : St) : Prop := ∀ u, s.fresh u = 0

theorem free_new_block (s : St) (h : NewBlock s) (us : List Nat) :
    total (free s) us = total s.bal us :=
  total_congr _ _ us (fun u _ => by simp [free, h u])

/-- The rule: in one block the accounts sell into pairs at most what they
    held when it began. Whatever is bought in the block, and however it is
    passed between accounts, stays out of the pairs until the next block. -/
theorem sold_in_block_le_start (s : St) (h : NewBlock s) (ops : List Op) (us : List Nat)
    (nd : us.Nodup) (ht : ∀ o ∈ ops, ∀ a ∈ touches o, a ∈ us) :
    (run s ops).2 ≤ total s.bal us := by
  have hi : Inv s := fun u => by simp [h u]
  have := run_bound s ops us nd hi ht
  rw [free_new_block s h] at this
  omega

end NoxFinal.Resale
