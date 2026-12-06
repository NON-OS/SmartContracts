import NoxFinal

/-! Each theorem below must rest only on Lean's standard axioms
(`propext`, `Classical.choice`, `Quot.sound`); `check_axioms.sh` fails on
anything else, `sorryAx` included. -/

#print axioms NoxFinal.Tax.run_le
#print axioms NoxFinal.Tax.zero_revokes
#print axioms NoxFinal.Tax.fixed_after_revoke
#print axioms NoxFinal.Tax.from_live
#print axioms NoxFinal.Fee.conserved
#print axioms NoxFinal.Fee.zero_rate
#print axioms NoxFinal.Fee.fee_exact
#print axioms NoxFinal.Roles.no_upgrade
#print axioms NoxFinal.Roles.run_only_removes
#print axioms NoxFinal.Resale.step_inv
#print axioms NoxFinal.Resale.sold_in_block_le_start
