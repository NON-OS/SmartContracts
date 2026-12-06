# Rebuild every live contract and compare it with mainnet. See README.md.

.PHONY: deps verify verify-chain secrets

deps:
	npm ci --ignore-scripts --no-audit --no-fund

verify: deps
	python3 -I tools/reproduce.py

verify-chain: deps
	python3 -I tools/reproduce.py --rpc "$(RPC)"

secrets:
	gitleaks detect --source . --redact --no-banner
