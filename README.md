# Dig — Ethereum fork security lab

Reproducible, local-only security regression testing with Foundry and Anvil.
This public repository contains synthetic fixtures, not live target discovery or confidential findings.

## GitHub Actions

1. Open Settings → Secrets and variables → Actions → New repository secret.
2. Add `ETH_RPC_URL` containing an Ethereum mainnet RPC endpoint with historical state (archive access).
3. Open Actions → Ethereum fork security lab → Run workflow on `main`.
4. Choose an Ethereum block number (default: 19000000).

The workflow validates the upstream chain ID (1), starts Anvil on loopback with a separate chain ID (31337), checks the pinned block, and runs the fixture suite against the local fork. It also runs the same suite offline first. No production wallet key is needed. No broadcast or deployment to mainnet is performed.

## Local offline tests

Install Foundry v1.3.6 and run:

```sh
forge test
```

## Research scope

Use owned contracts, explicitly authorized bug bounty targets, or synthetic/historical training fixtures. Record the authorization, contract version, snapshot block, and expected security properties before adding tests. Keep confidential findings out of this public repository and follow the applicable responsible disclosure policy.

The initial fixture tests access control, authorized withdrawals and balance/accounting conservation. It is deliberately small and is not a production vault or a complete audit.

## Tooling

- Foundry v1.3.6
- Solidity 0.8.24
- GitHub Actions manual dispatch on main
- Ethereum archive RPC (secret)
