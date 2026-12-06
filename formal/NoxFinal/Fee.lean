/-!
# The fee split

`_takeFee` in `NOXTokenFinal.sol`, for a buy or sell through a pair at rate
`bps` (at most 10,000) with burn share `burnShare` (at most 10,000):

    fee    = amount * bps / 10000
    toBurn = fee * burnShare / 10000
    held   = fee - toBurn        (to the token contract, sold later for ETH)
    out    = amount - fee        (to the recipient)

Solidity's `/` on `uint256` is `Nat` division; every product here is far
below 2^256 for amounts under the supply, so no step overflows.
-/

namespace NoxFinal.Fee

def BPS : Nat := 10000

def fee (amount bps : Nat) : Nat := amount * bps / BPS
def toBurn (amount bps share : Nat) : Nat := fee amount bps * share / BPS
def held (amount bps share : Nat) : Nat := fee amount bps - toBurn amount bps share
def out (amount bps : Nat) : Nat := amount - fee amount bps

theorem fee_le (amount bps : Nat) (h : bps ≤ BPS) : fee amount bps ≤ amount := by
  unfold fee
  apply Nat.div_le_of_le_mul
  exact Nat.le_trans (Nat.mul_le_mul_left amount h) (Nat.le_of_eq (Nat.mul_comm _ _))

theorem burn_le (amount bps share : Nat) (h : share ≤ BPS) :
    toBurn amount bps share ≤ fee amount bps := by
  unfold toBurn
  apply Nat.div_le_of_le_mul
  exact Nat.le_trans (Nat.mul_le_mul_left _ h) (Nat.le_of_eq (Nat.mul_comm _ _))

/-- No token is created or lost: what the recipient gets, what is burned and
    what the contract holds add up to the amount sent. -/
theorem conserved (amount bps share : Nat) (hb : bps ≤ BPS) (hs : share ≤ BPS) :
    out amount bps + toBurn amount bps share + held amount bps share = amount := by
  have h1 := fee_le amount bps hb
  have h2 := burn_le amount bps share hs
  unfold out held
  omega

/-- At rate zero nothing is taken. -/
theorem zero_rate (amount share : Nat) :
    out amount 0 = amount ∧ toBurn amount 0 share = 0 ∧ held amount 0 share = 0 := by
  simp [out, toBurn, held, fee]

/-- The fee is never more than the rate asks, rounded down. -/
theorem fee_exact (amount bps : Nat) : fee amount bps * BPS ≤ amount * bps := by
  unfold fee
  exact Nat.div_mul_le_self _ _

end NoxFinal.Fee
