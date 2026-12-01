# Historical research baseline — Frax Ether (2022)

Reference: https://code4rena.com/reports/2022-09-frax
Official audit index: https://docs.frax.com/protocol/security/audit

Audit contest: September 22–25, 2022. Report publication: November 29, 2022.
The report categorized 2 high and 10 medium severity findings. This is a
historical reference, not evidence of vulnerabilities in current deployments.

## Scope

The fixture in src/fixtures/StakingPool2022.sol is independently written,
uses synthetic ETH and addresses, and does not interact with Frax deployments.
It is not a reproduction of the protocol or an ERC4626 implementation.

## Regression matrix

| Property | Expected behavior |
| --- | --- |
| Reward backing | Accounted rewards require a funded transaction |
| Empty pool | Rewards rejected until shares exist |
| Admin authorization | Unprivileged pause and reward operations rejected |
| Emergency pause | New deposits blocked; existing redemptions remain available |
| Slippage | Deposit and redemption minimums enforced |
| Share ownership | Redemption cannot exceed caller's shares |
| Distribution | Funded rewards distributed proportionately in the tested scenario |
| Solvency | Accounted assets never exceed actual ETH in tested flows |
| Conservation | Supply equals sum of fixture participants' shares |
| Complete exit | All tracked assets and shares are cleared after full redemption |
| Callback guard | Nested redemption is rejected by the guard |
| Failed payout | Accounting rolls back and a subsequent payout can succeed |

Run locally: forge test --match-contract 'StakingPool2022Test|StakingCallbackTest'

The existing GitHub Actions workflow automatically includes this suite in its
offline and local-fork runs. Default fork block 19000000 is not the original
2022 deployment block; the fixture does not depend on historical contract state.

Limitations: no validator integration, token standard, proxy, oracle,
withdrawal queue, economic attack modeling, or production deployment support.
Callback and payout rollback checks exercise only the synthetic fixture.
Arithmetic assumes realistic fixture-sized values. This suite is not
a comprehensive audit. No live balances, addresses, or current vulnerabilities
are asserted. Any future protocol-specific tests require documented authorization.
