# Rebuild every live contract and compare it with mainnet. See README.md.

.PHONY: deps verify verify-chain test test-fork layout proofs coverage analyze secrets

deps:
	npm ci --ignore-scripts --no-audit --no-fund

verify: deps
	python3 -I tools/reproduce.py

verify-chain: deps
	python3 -I tools/reproduce.py --rpc "$(RPC)"

test: deps
	forge test

test-fork: deps
	MAINNET_RPC_URL="$(RPC)" forge test

layout: deps
	python3 -I tools/layout_check.py

proofs:
	formal/check_axioms.sh

coverage: deps
	forge coverage --ir-minimum --report summary

analyze: deps
	forge build --build-info --skip "*/test/**"
	python3 -I tools/slither_check.py
	python3 -I tools/aderyn_check.py

secrets:
	gitleaks detect --source . --redact --no-banner
