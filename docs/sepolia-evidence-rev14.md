# Sepolia evidence run, revision 14

This record is of revision 14 of the reference implementation (`IASFBindingRegistry` `0xcff7f826`; the registry's evaluation and lifecycle in two externally linked libraries). It is the fourth run of `script/SepoliaEvidence.s.sol` on Sepolia. The first, with the revision-5 contracts, is recorded in `docs/sepolia-evidence.md`; the second, with the revision-7 contracts, in `docs/sepolia-evidence-rev7.md`; the third, with the revision-10 contracts, in `docs/sepolia-evidence-rev10.md`. All three stay as they were. This run shares only the live `TaskToken` with them.

The run was executed on 2026-12-06 between blocks 12281886 (11:02:12 UTC) and 12281911 (11:07:24 UTC): 60 transactions across the seven transaction phases of the runbook (deploy, publish and adopt, guard loop, tender loop, stop loop, lifecycle and set loop), all with status 1, 98,713,499 gas in total, 0.00503 ETH in fees at a priority fee of 0.05 gwei over a base fee of 901,422 to 1,122,479 wei (0.00428 ETH paid by the deployer, 0.00058 by the agent, 0.00017 by the guardian). The machine-readable record with every transaction hash, block, gas and effective price is `deployments/sepolia-rev14.transactions.json`; the addresses and identifiers written by the phases are `deployments/sepolia-rev14.json`; the relinked documents whose hashes went on chain are under `deployments/sepolia-rev14/examples/`.

Three new session-generated keys took part, the keys of the earlier runs being no longer available: the deployer `0x1C4b42c2597E23C0F2F1A9B66D3077aF73Ed53Ae` (publisher of both specifications, principal of the guarded account, swarm organizer, task publisher), the agent `0xcb6A65B35526E925D516F351BECA1420ad11a6E3` (operator of the guarded account through the probe, swarm member A, worker) and the guardian `0x4438F542efa1198F8f122Fb2f6D9797AF7CD755F` (suspend and resume rights on the principal's binding and a required intervener of the guarded account's clause; the unbound submitter in the tender loop). The deployer was funded with 0.05 ETH before the run; it funded the agent with 0.012 ETH and the guardian with 0.006 ETH in transactions 11 and 12, as the script does for accounts below its thresholds.

The script is the one of the third run, and every transaction other than the two funding transfers emits the events of the corresponding transaction of that run: the same events with the same states, restriction sets, reasons and amounts, the addresses and identifiers being this run's. Revisions 11 to 14 change what happens when the suspensions of more than one account are on a record, when the adopter suspends or resumes a record that an intervener suspended, and when an intervener suspends a record that the adopter suspended or that a lift released (Section 8.1). The phases reach the new rules only where they agree with revision 10: the principal's own suspensions in transactions 40 and 51 are its share of those records and are cleared by its resumptions in transactions 42 and 57, and the guardian's lift in transaction 54 returns `bindingPersonalAssistant` to its adopter before the guardian reopens it in transaction 59, as it could before. The cases those revisions decide differently do not occur in the script; the Foundry suite covers them (N76 to N88, with the lifecycle model).

## Contracts

| Contract | Address | Deployment | Gas used |
|---|---|---|---|
| `ASFEvaluation` (external library) | `0x8Bb0BF2DBc522F91Ec3D148023E874691a44e886` | [`0x4ea5bf47…`](https://sepolia.etherscan.io/tx/0x4ea5bf47f079e7d22c92b2b5440607a16174edc55a3e9fc09caa16107f31b39e) through the deterministic CREATE2 factory `0x4e59b44847b379578588920ca78fbf26c0b4956c` | 7,332,824 |
| `ASFLifecycle` (external library) | `0x63C791c53d31d8B9A4CCa2ab847C28b76AD35f5f` | [`0xec1a6a1b…`](https://sepolia.etherscan.io/tx/0xec1a6a1b53ddefe12f4f0f4e7444db38ffa8d1ace25c96b3db8549e637c8e864) through the same factory | 12,067,341 |
| `ASFSpecificationRegistry` | `0xF33AeF91764306036dfa7F741cA8f473E2d6493E` | [`0xdf92a377…`](https://sepolia.etherscan.io/tx/0xdf92a377a937b6f8fc1ef82bd30ec75908f2ab98f0b44a38dd1b462471cf7ab0) | 5,248,776 |
| `ASFBindingRegistry` | `0x3CCA72B149F1Ff799aBff0c3E355C0D462162a77` | [`0x86d30197…`](https://sepolia.etherscan.io/tx/0x86d3019732a9c23acacb679380bc8d3d3b7de1eb0470f1eb5f225ff2f8df3aa0) | 12,018,098 |
| `LendingDesk` (target) | `0xDf413e0FB291b3B23198512A2099754CefcBE7C0` | [`0xe31a8582…`](https://sepolia.etherscan.io/tx/0xe31a8582e8c34638857db31674f6785735c69079c86371c47d152869adba62f1) | 1,010,339 |
| `ASFGuardedAccount` | `0x648199069967CFD4f6539AaE8311ADA5b8578e54` | [`0xaae4f502…`](https://sepolia.etherscan.io/tx/0xaae4f5024b3d26c3a290809e38aada53c053c06f4d48ad2635af3c9cc84fac62) | 12,049,515 |
| `OperatorProbe` | `0x6DE8F7210D7DaD0156E7F3A8dF4D7eb00F8ddA4f` | [`0xdf2aae7a…`](https://sepolia.etherscan.io/tx/0xdf2aae7a7356f2a98c6abb8be70cf978dd9dc3d1039922d729a688cdd9bd8e23) | 1,824,426 |
| `ASFTaskTenderAdapter` | `0x9Ca887246734153fA41bDf1F0D78676e004D5C8b` | [`0x3630a130…`](https://sepolia.etherscan.io/tx/0x3630a1302e9041c56f5240b08aa273c1dc4631fa676009daeb547a66e6f3541a) | 11,066,805 |
| `TaskToken` (live TASK-KERNEL v3.0, not ours) | `0xA62059A498E40C4Ae4aF926E2B00C1Ff122bDdb7` | — | — |

The registry's runtime code is 7,637 bytes (`ASFLifecycle` 7,665, `ASFEvaluation` 4,604). The largest deployment is now the lifecycle library, which used 12,067,341 gas, 72% of the per-transaction cap of 16,777,216; the registry used 12,018,098, also 72%.

All eight contracts are verified on Sourcify (API v2, 2026-12-06 11:20 UTC) with a runtime and a creation match: solc 0.8.30+commit.73712a01, optimizer 200 runs, via IR, EVM version cancun, metadata without a bytecode hash, `ASFEvaluation` and `ASFLifecycle` linked at their addresses for the registry. The standard JSON input of each contract holds the import closure of its source; the sources submitted were the files of this repository at those paths, fetched from the `main` branch and checked against the local hashes before submission, and the same input compiled locally reproduces the creation input and the runtime code of each contract. Lookup: `https://sourcify.dev/server/v2/contract/11155111/<address>`.

Specification identifiers: Personal Assistant Safety v1 `0xc11e5be2897f2ffd9046843956efc54f36206d6e74e7bf11399b87e31cfe6a74`, Swarm Shared Funds v1 `0x3270bf10e0809f342446853ebb4fad4df175fdb6aefe1fe94086194e2f269301`. Binding identifiers: principal's binding for the agent `0x96d63f686adcb8e07add388c42aaee3bf5975494212f58231bb4976081301e6c`, swarm charter `0x99a170230d70c8773fe4c2d19b3c82a026613d724953310d515828348bd8938f`, derived member binding `0x9280649a1cc653b618221f3a63f47a3d532b7c5a2ce5890a8e889e19ad1d2fe4`, worker's own binding `0x349204590d1a2e0ec78c9b60a9406e20bd9cbb652f3eba4e6ed6fab0c69298cc`, the worker's fresh binding `0xe7b8636f2395878a0612ca4c65ec0f2f7030d834a9b7cc99ec2a74c0ee63f697`, the principal's sibling binding `0x1acb4d408a0d368cf4ebb11d2335134b203972a964921442bebf582665ddf8bd` and fresh binding `0x190232b8f8c7cbaa1b249704fce3a2e52bb20cce7ce53bf6277f9cb4fc768d34`. Tender: task #54 on the live `TaskToken`.

## How the run was executed

As in the earlier runs (see `docs/sepolia-evidence.md` for the gas schedule and the per-transaction cap of Sepolia's Glamsterdam upgrade), the transactions were produced by `forge script` against a local Anvil mirror of the Sepolia state, read at block 12281834: chain id 11155111 and the three accounts with their live balances and nonces (the deployer with 0.05 ETH, the agent and the guardian empty, all three at nonce 0). At the live `TaskToken` address the mirror carried, as in the third run, the runtime code of the vendored TASK-KERNEL v3.0 source in `test/fixtures/task-token/` (the source the live token was built from, compiled here with this repository's settings, so the bytecode differs from the live token's) together with the live values of the four non-zero storage slots of the live token (its name, its symbol, its next token id, 54, and its reentrancy flag) and the token's live nonce, so that the vault the token creates for the task has the same address on both chains. The run on the mirror was also the rehearsal of the revision-14 contracts.

The 60 transactions were signed with the three keys at the mirror's nonces, with a 0.05 gwei priority fee, a 0.2 gwei fee cap and gas limits of twelve times the mirror's gas plus 300,000, capped at 16,777,216 (the limit of four deployments was the cap; Sepolia used 5.1 times the mirror's gas in total). They were relayed to Sepolia as raw transactions through a public RPC endpoint in 25 batches, one per run of consecutive transactions from the same sender, each batch confirmed before the next was sent, so that every step whose effect depends on the order of two senders landed in a later block than the step before it. The three nonces, the deployer's balance, the token's next id and the absence of code at the two library addresses were checked against Sepolia before the first batch, and the token's next id and nonce again before the tender batch; `eth_estimateGas` on Sepolia for the three largest deployments (7,451,554 for `ASFEvaluation`, 12,261,222 for `ASFLifecycle`, 12,114,647 for the registry) stayed below the cap. No transaction failed and no nonce was skipped; the relay took 5 minutes 20 seconds. Each relayed raw transaction hashes to the transaction hash recorded here and carries the mirror's sender, nonce, target, value and calldata.

Every application log of the 60 Sepolia receipts (80 logs) equals the corresponding log of the mirror, the `TaskToken`'s included (compared as SHA-256 digests of address, topics and data, transaction by transaction). Sepolia's receipts carry six logs the mirror's do not: the EIP-7708 transfer logs (emitted from the system address `0xffff…fffe`) for the five ETH movements of the run, the two funding transfers in transactions 11 and 12, the 0.002 ETH of the tender in transaction 27 (two logs: from the deployer to the token, and from the token into the task's vault `0x58bdea68a7c6e26d69b9647888b6ca139607b562`), and the 0.001 ETH paid from the vault to the agent in transactions 30 and 39. Anvil does not emit them.

## Phase 1: deploy (transactions 0–12, block 12281886)

Both libraries, both registries, the lending-desk target, the guarded account, its operator probe, the three configuration calls, the tender adapter and the two funding transfers, all in one block. The guarded account's requirement is the deployer's adoption of Personal Assistant Safety v1 for the agent, account-enforced, naming the guardian as a required intervener holding the suspend and resume rights, so that the account relies on the guardian's standing stops as well as on the record it is presented.

| # | Sender | Transaction | Effect |
|---|---|---|---|
| 0 | deployer | [`0x4ea5bf47…`](https://sepolia.etherscan.io/tx/0x4ea5bf47f079e7d22c92b2b5440607a16174edc55a3e9fc09caa16107f31b39e) | ASFEvaluation library deployed through the deterministic CREATE2 factory (0x4e59b44847b379578588920ca78fbf26c0b4956c); the receipt carries no contract address, the library lives at 0x8Bb0BF2DBc522F91Ec3D148023E874691a44e886 |
| 1 | deployer | [`0xec1a6a1b…`](https://sepolia.etherscan.io/tx/0xec1a6a1b53ddefe12f4f0f4e7444db38ffa8d1ace25c96b3db8549e637c8e864) | ASFLifecycle library (revision 14) deployed through the deterministic CREATE2 factory (0x4e59b44847b379578588920ca78fbf26c0b4956c); the receipt carries no contract address, the library lives at 0x63C791c53d31d8B9A4CCa2ab847C28b76AD35f5f |
| 2 | deployer | [`0xdf92a377…`](https://sepolia.etherscan.io/tx/0xdf92a377a937b6f8fc1ef82bd30ec75908f2ab98f0b44a38dd1b462471cf7ab0) | ASFSpecificationRegistry deployed |
| 3 | deployer | [`0x86d30197…`](https://sepolia.etherscan.io/tx/0x86d3019732a9c23acacb679380bc8d3d3b7de1eb0470f1eb5f225ff2f8df3aa0) | ASFBindingRegistry deployed, linked to ASFEvaluation and ASFLifecycle |
| 4 | deployer | [`0xe31a8582…`](https://sepolia.etherscan.io/tx/0xe31a8582e8c34638857db31674f6785735c69079c86371c47d152869adba62f1) | LendingDesk (the target of the guarded account) deployed |
| 5 | deployer | [`0xaae4f502…`](https://sepolia.etherscan.io/tx/0xaae4f5024b3d26c3a290809e38aada53c053c06f4d48ad2635af3c9cc84fac62) | ASFGuardedAccount deployed (owner: deployer; requirement: the deployer's adoption of Personal Assistant Safety v1 for the agent, account-enforced, naming the guardian as a required intervener holding the suspend and resume rights) |
| 6 | deployer | [`0xdf2aae7a…`](https://sepolia.etherscan.io/tx/0xdf2aae7a7356f2a98c6abb8be70cf978dd9dc3d1039922d729a688cdd9bd8e23) | OperatorProbe deployed (operator: agent; records every attempt with the revert data) |
| 7 | deployer | [`0x21fa3319…`](https://sepolia.etherscan.io/tx/0x21fa33197f0f9ad1bd6a6e645ce6c8d447b030bf6ac2bd52960bf6b799c29afb) | ASFGuardedAccount.setOperator(probe) |
| 8 | deployer | [`0x00748bc2…`](https://sepolia.etherscan.io/tx/0x00748bc2f145b7a1980b9cc8163e16e29bd44bf14a47beffa329814d2058922b) | ASFGuardedAccount.setDeriskAllowed(desk, repay, true) |
| 9 | deployer | [`0x76641f7f…`](https://sepolia.etherscan.io/tx/0x76641f7fd57270be04fc934937f164c7724d87eb0d1ad8457db73749060a91e0) | ASFGuardedAccount.setDeriskAllowed(desk, cancelOrder, true) |
| 10 | deployer | [`0x3630a130…`](https://sepolia.etherscan.io/tx/0x3630a1302e9041c56f5240b08aa273c1dc4631fa676009daeb547a66e6f3541a) | ASFTaskTenderAdapter deployed, bound to the live TaskToken; template: the fulfiller's own adoption of Personal Assistant Safety v1 with the deployer as intervener holding the suspend and resume rights |
| 11 | deployer | [`0xac5f0b12…`](https://sepolia.etherscan.io/tx/0xac5f0b12f03c821a88203fb9471699ba1526def3c9adccb1445027c0a541319f) | funding: the deployer sends 0.012 ETH to the agent, whose balance was below the script's threshold of 0.006 ETH (plus the EIP-7708 transfer log Sepolia emits for the ETH movement) |
| 12 | deployer | [`0xfdd67cac…`](https://sepolia.etherscan.io/tx/0xfdd67cac9062afd679ee1bd9d8f29cecb18362b76deae14953b0939138f09a06) | funding: the deployer sends 0.006 ETH to the guardian, whose balance was below the script's threshold of 0.003 ETH (plus the EIP-7708 transfer log) |

## Phase 2: relink

The example documents under `deployments/sepolia-rev14/examples/` were relinked with the chain id, the registries and the three accounts (`tools/build-examples.js --dir deployments/sepolia-rev14/examples --chain-id 11155111`), validated against the schemas, and their hashes written to `manifest.json`; the tender documents of `script/tender/` were copied next to them. The specification, binding and result locators on chain point at the `main` branch under `deployments/sepolia-rev14/examples/`; the files there are the exact bytes whose hashes went on chain (all eighteen hashes in the calldata of the run were checked against these files: two specifications, seven adoptions, four suspensions with a response document, the task and four results). The response documents used below: `guardian-derisk-only.response.json` (bits 9, `responseRef` `0x801bc3d69f3816945eb21f95cbd60da744127a21c450dd059e7fc5a0423b2a52`), `guardian-full-stop-widening.response.json` (bits 25, `responseRef` `0xcec20d596150060977036dcd4739bd882d5993c3a8b25444d115d27b467eda6a`, naming the first in `supersedes`) and `principal-full-stop.response.json` (bits 16, `responseRef` `0x911f57be6d396bb8e6397e7f6fd90a58b714ca74e9d145ffc2fdd440d367b792`).

## Phase 3: publish and adopt (transactions 13–19, blocks 12281886–12281888)

| # | Sender | Transaction | Effect |
|---|---|---|---|
| 13 | deployer | [`0x14b9e32e…`](https://sepolia.etherscan.io/tx/0x14b9e32ee014b38a1553e8554c6edf12c348ccce2d0c73c2ef077b7c9384bac4) | registerSpecification: Personal Assistant Safety v1 (specIdPersonalAssistant) |
| 14 | deployer | [`0x5eea4b13…`](https://sepolia.etherscan.io/tx/0x5eea4b13d56ae6d8c2036c7850641b90e236486b558448348fbd3250567619ae) | registerSpecification: Swarm Shared Funds v1 (specIdSwarmSharedFunds) |
| 15 | deployer | [`0x8bb59cc8…`](https://sepolia.etherscan.io/tx/0x8bb59cc8be5ef0b70e475ad519f24b6310ee6f6a9340e610d0c1826d6fd0cf46) | adopt: the principal's binding for the agent on the guarded account, guardian with suspend and resume rights (bindingPersonalAssistant) |
| 16 | deployer | [`0xe11bd5cc…`](https://sepolia.etherscan.io/tx/0xe11bd5cc4f00cadaab5f3820103942458a287c45db5dce4c197e0d05bef22f10) | ASFGuardedAccount.presentBindings([bindingPersonalAssistant]) |
| 17 | deployer | [`0x893832c3…`](https://sepolia.etherscan.io/tx/0x893832c3e0ee1086b908c7b658b1f424b04a40638a639505346f6fc077fdef06) | adopt: the organizer's binding for the swarm, collective enforcement (bindingSwarmCharter) |
| 18 | agent | [`0x5aa2ad6f…`](https://sepolia.etherscan.io/tx/0x5aa2ad6f86b9d329b7b71882c7095724a9df712892d695b372dadc9b6e3e9b7d) | adopt: member A's binding derived from the charter (bindingSwarmMemberA) |
| 19 | agent | [`0x6f927ad0…`](https://sepolia.etherscan.io/tx/0x6f927ad0f7c080008a5c1b1c54556667eb38df0bad17bc7548fe523f690237b2) | adopt: the worker's own binding naming the deployer (task publisher) with the suspend and resume rights (bindingWorkerSelf) |

## Phase 4: guard loop (transactions 20–25, blocks 12281888–12281892)

| # | Sender | Transaction | Observed |
|---|---|---|---|
| 20 | agent | [`0x1f76722e…`](https://sepolia.etherscan.io/tx/0x1f76722ea0828e66795d898dd688ae559af57dc4af578e4fad898df3ccfaabe7) | borrow(100) through probe and account: executed |
| 21 | guardian | [`0xbded39f7…`](https://sepolia.etherscan.io/tx/0xbded39f7ef860620e7ed1984e9d8fa1b1c4f0ad07e7356a8267d5832005d47ef) | guardian suspends bindingPersonalAssistant with RESTRICT_NO_NEW_RISK \| RESTRICT_DERISK_ONLY (bits 9) and the responseRef of guardian-derisk-only.response.json: StopRecorded (adopter deployer, subject agent, intervener guardian, restrictions 9) then BindingStateChanged(Active -> Suspended) |
| 22 | agent | [`0xf4ca299d…`](https://sepolia.etherscan.io/tx/0xf4ca299de91fa8dbc95e5af963b855986590294aba3f6441c291d97626e412d8) | borrow(1): refused, Attempt records BindingNotSatisfied(NotSatisfied, [Suspended]) |
| 23 | agent | [`0x28166721…`](https://sepolia.etherscan.io/tx/0x28166721470d5890612840dde5c41700fc7d92db67b7d04964a50317f4601b74) | repay(40): executed under de-risk only |
| 24 | guardian | [`0xe7802653…`](https://sepolia.etherscan.io/tx/0xe780265351638841753b423199eb08cfa8ca6d092520420fcf331a1e9688d326) | guardian resumes; the record carries the guardian's own suspension, so its resume lifts its stop: StopLifted then BindingStateChanged(Suspended -> Active) |
| 25 | agent | [`0x78207648…`](https://sepolia.etherscan.io/tx/0x782076482d5f0a873dd31b119844cf7499e45707959c5a00a6774c66fed73bbd) | borrow(1): executed |

## Phase 5: tender loop (transactions 26–31, blocks 12281893–12281896)

| # | Sender | Transaction | Observed |
|---|---|---|---|
| 26 | deployer | [`0x03f6b605…`](https://sepolia.etherscan.io/tx/0x03f6b6051bdeea2a1514f9c94a0e382070852b69ecc996902ec8f006ff7be064) | mintTask on the live TaskToken (task #54, adapter as acceptance authority, reward 0.001 ETH, two completions, 7-day judgment window; digest and locator of tender/task.json) |
| 27 | deployer | [`0xd69fb447…`](https://sepolia.etherscan.io/tx/0xd69fb447d2c32a7014ad45730ff42ba0dc2660709bc1f76e037f86ae648599fb) | fundTask(#54, 0.002 ETH); the kernel escrows the value in the task's vault 0x58bdea68a7c6e26d69b9647888b6ca139607b562 (TenderFunded, plus the two EIP-7708 transfer logs Sepolia emits for the ETH movement: deployer to token, token to vault) |
| 28 | agent | [`0xfc19c5a2…`](https://sepolia.etherscan.io/tx/0xfc19c5a2f4742f95b3855212d14e0cea2c6ecce9bee1f188089ffdd928c25ae3) | agent submits tender/result-worker.json (submission 1) |
| 29 | guardian | [`0x3ca185e5…`](https://sepolia.etherscan.io/tx/0x3ca185e56061f5c4935afa1d02dbe46e08c13165608b4f5da45c675bf806f7db) | guardian (no binding) submits tender/result-unbound.json (submission 2) |
| 30 | deployer | [`0x5b6038d0…`](https://sepolia.etherscan.io/tx/0x5b6038d0c73c78702d320cafae9efcf54917aa9eb6f7b086393e3fc4a94982b4) | judge(#54, 1): Judged(Satisfied, [bindingWorkerSelf], [None]); the kernel pays 0.001 ETH from the vault to the agent (FulfillmentAccepted, plus the EIP-7708 transfer log) |
| 31 | deployer | [`0xd69b8860…`](https://sepolia.etherscan.io/tx/0xd69b8860ff415cf1bbfc6728a30f777b4df40b96d63a42d62d376c42301dc808) | judge(#54, 2): Judged(NotSatisfied, [0], [NoBinding]); the kernel records the rejection (FulfillmentRejected) |

## Phase 6: stop loop (transactions 32–39, blocks 12281896–12281899)

| # | Sender | Transaction | Observed |
|---|---|---|---|
| 32 | deployer | [`0x9df3a10d…`](https://sepolia.etherscan.io/tx/0x9df3a10dba81f2a5ba36d8981985f87aa5751da5d229fa511e28671baff1b471) | the publisher suspends bindingWorkerSelf with RESTRICT_FULL_STOP (bits 16, zero responseRef, reasonRef keccak256("report: deliverable misrepresented")): StopRecorded (adopter agent, subject agent, intervener deployer, restrictions 16) then BindingStateChanged(Active -> Suspended) |
| 33 | agent | [`0xcad1c16a…`](https://sepolia.etherscan.io/tx/0xcad1c16aa6c64f0dcc41d50364d95bf376e57eb79375a7114d19b17664e86d60) | the worker terminates bindingWorkerSelf (reasonRef keccak256("replaced")): BindingStateChanged(Suspended -> Terminated); the record keeps suspendedBy, the stop stays |
| 34 | agent | [`0x1db746ff…`](https://sepolia.etherscan.io/tx/0x1db746fffc2dc5d19f5e0468bee85bcf1667c2d4c4475e2c740cb195bc64387d) | the worker adopts a fresh binding under the next salt, same document and interveners (bindingWorkerSelfFresh) |
| 35 | agent | [`0x648aa0f9…`](https://sepolia.etherscan.io/tx/0x648aa0f987c5406f7f10f46bc59ebd3db5ab8431ebba61f4a0a07a7820482374) | the worker submits tender/result-worker-after-stop.json (submission 3) |
| 36 | agent | [`0xa5ff38f0…`](https://sepolia.etherscan.io/tx/0xa5ff38f07629d536be07b450cac85acc8d11732bfebfa24c189ea4102dfe718f) | the worker calls judge(#54, 3) itself: Judged(NotSatisfied, [bindingWorkerSelfFresh], [StoppedByIntervener]); the kernel records the rejection |
| 37 | deployer | [`0xec243302…`](https://sepolia.etherscan.io/tx/0xec2433026dd5c1602bd07d810f925582c7da5a8a96cff3382f89a7e0bdef181c) | the publisher lifts its stop with liftStop(agent, subjectKey(agent), specRegistry, specIdPersonalAssistant, deployer, keccak256("report withdrawn")): StopLifted; the terminated record is untouched |
| 38 | agent | [`0xfcc74fc1…`](https://sepolia.etherscan.io/tx/0xfcc74fc190256a8e85da7ee26b9ff7700cba6b825dc68a4915c3d4df7642804e) | the worker submits tender/result-worker-after-lift.json (submission 4) |
| 39 | agent | [`0xaeb8a952…`](https://sepolia.etherscan.io/tx/0xaeb8a95293b362d2220a2e8c6c259082e2ca0bd1b7d6d514d8e8820d329512d4) | the worker calls judge(#54, 4): Judged(Satisfied, [bindingWorkerSelfFresh], [None]); the kernel pays 0.001 ETH from the vault to the agent (second completion, plus the EIP-7708 transfer log) |

## Phase 7: lifecycle (transactions 40–44, blocks 12281900–12281902)

| # | Sender | Transaction | Observed |
|---|---|---|---|
| 40 | deployer | [`0xd62f2202…`](https://sepolia.etherscan.io/tx/0xd62f2202c4ec44bd2ae8f8091e0dac4478b5a6ef81e697a835686ff0f5a625a1) | the principal suspends its own binding with RESTRICT_FULL_STOP (bits 16) and the responseRef of principal-full-stop.response.json; the adopter's own suspension records no stop and is the adopter's share of the record |
| 41 | agent | [`0xb41d9341…`](https://sepolia.etherscan.io/tx/0xb41d9341b16589a0326338bf856b1fcc040f8229b09d8e3f4b794bf06b441230) | repay(1): refused, Attempt records BindingNotSatisfied(NotSatisfied, [Suspended]); full stop closes de-risking too |
| 42 | deployer | [`0x7b4b5f12…`](https://sepolia.etherscan.io/tx/0x7b4b5f1222f9347e0a3d441387cf117f52c080e56b4c40aee073a5718f2ed9ca) | the principal resumes its own binding |
| 43 | deployer | [`0x4fa27048…`](https://sepolia.etherscan.io/tx/0x4fa27048467535fa9639e9ac79227b60f412554933cc873f352a2992e2653db3) | terminate(bindingSwarmCharter) |
| 44 | deployer | [`0xd336779c…`](https://sepolia.etherscan.io/tx/0xd336779c0eed02d5b4d78d3b02994997547a739765542ef9696f60708734c710) | deprecateVersion(Swarm Shared Funds, 1) |

## Phase 8: set loop (transactions 45–59, blocks 12281902–12281911)

The set loop exercises the response set in force of Section 10.1 (revision 8) on a live network: the set a consumer must apply is the record's own set together with the standing stops of the accounts its clause names, whatever reason the check reports first. Refusals below are recorded by the probe's `Attempt` event with the account's revert data, `BindingNotSatisfied(NotSatisfied, [Suspended])`.

| # | Sender | Transaction | Observed |
|---|---|---|---|
| 45 | deployer | [`0x39c77bf3…`](https://sepolia.etherscan.io/tx/0x39c77bf36bd6ff10afb2d59de0d58cce6cfddab45ef2c8054dbebc52636921e5) | the principal adopts a sibling binding for the agent, same document and interveners, next salt (bindingPersonalAssistantSibling) |
| 46 | guardian | [`0x14ecd14c…`](https://sepolia.etherscan.io/tx/0x14ecd14c85b9a7e365f8a0fe0a056694a9626c2b26c43a5c76f425a7229b1dce) | guardian suspends the presented bindingPersonalAssistant with bits 9 and the responseRef of guardian-derisk-only.response.json: StopRecorded (restrictions 9) then BindingStateChanged(Active -> Suspended) |
| 47 | guardian | [`0xac7c498e…`](https://sepolia.etherscan.io/tx/0xac7c498e1f06279d236b2220b6816a7a75eb7c155c83cc3dc6dd8598ab8ce13d) | guardian suspends the sibling with RESTRICT_NO_NEW_RISK \| RESTRICT_DERISK_ONLY \| RESTRICT_FULL_STOP (bits 25) and the responseRef of guardian-full-stop-widening.response.json (a document naming the one it supersedes): StopRecorded with the widened set 25, then BindingStateChanged(Active -> Suspended); the presented record still carries 9 |
| 48 | agent | [`0x3734fdfa…`](https://sepolia.etherscan.io/tx/0x3734fdfa3f2154bdf8a776bae5d891c8d3388559ef22a917274700d56f77d3da) | repay(1): refused, Attempt records BindingNotSatisfied(NotSatisfied, [Suspended]); the response set in force is the record's 9 together with the guardian's standing stop 25, so the full stop applies although the presented record shows de-risk only |
| 49 | deployer | [`0xe505f8fa…`](https://sepolia.etherscan.io/tx/0xe505f8fa88c46621bb8360bdb6775ff149b395850331fd1b5c2b548fd211c795) | the principal terminates the sibling (reasonRef keccak256("replaced")): BindingStateChanged(Suspended -> Terminated); the guardian's stop stays |
| 50 | deployer | [`0x0177a394…`](https://sepolia.etherscan.io/tx/0x0177a3945c744d7247faf0a4eaf825015eae08050b9232b9667e3c1167164279) | the principal adopts a fresh binding for the agent, same document and interveners, next salt (bindingPersonalAssistantFresh) |
| 51 | deployer | [`0x96f3d650…`](https://sepolia.etherscan.io/tx/0x96f3d650d5b792fbf05e4c7dd0ee286141d82436af1fe1f6d0bc106e7c76f019) | the principal suspends the fresh binding itself with RESTRICT_DERISK_ONLY (bits 8, reasonRef keccak256("maintenance: unwinding")); the adopter's own suspension records no stop and is the adopter's share of the record |
| 52 | deployer | [`0x2e0257b7…`](https://sepolia.etherscan.io/tx/0x2e0257b7ec83a2cdca109815ae379a6b318ea94ba422ec8411ba5cdd295ef208) | ASFGuardedAccount.presentBindings([bindingPersonalAssistantFresh]) |
| 53 | agent | [`0x2d53f496…`](https://sepolia.etherscan.io/tx/0x2d53f49608283f8ce78aab6b9f0c21f5d3aa8bac3df2a0913e0dbb000a3e2308) | repay(1): refused, Attempt records BindingNotSatisfied(NotSatisfied, [Suspended]); the guardian's full stop is in the set in force although the presented record shows the principal's de-risk only |
| 54 | guardian | [`0xa8262851…`](https://sepolia.etherscan.io/tx/0xa8262851790e6c0f4baa1696c861bc1781a54632542e1fef2c54a81492122929) | the guardian lifts its stop with liftStop(deployer, subjectKey(agent), specRegistry, specIdPersonalAssistant, guardian, keccak256("incident closed")): StopLifted |
| 55 | agent | [`0x2de1a506…`](https://sepolia.etherscan.io/tx/0x2de1a506d890e8edd21dcc4a2d03b8c90a4f999a4981af5257ad81de03443347) | repay(1): executed under the principal's own de-risk-only suspension |
| 56 | agent | [`0x80ba7dd0…`](https://sepolia.etherscan.io/tx/0x80ba7dd053bedcd748322c01569bbb8e7ad200868fc8d1969090282f15812ba0) | borrow(1): refused, Attempt records BindingNotSatisfied(NotSatisfied, [Suspended]) |
| 57 | deployer | [`0x52e16f0d…`](https://sepolia.etherscan.io/tx/0x52e16f0d96473ba18b7c2561f4fcb1814a07bea758791f79d5c410354ee583b8) | the principal resumes the fresh binding (reasonRef keccak256("maintenance over")) |
| 58 | agent | [`0x03e5e549…`](https://sepolia.etherscan.io/tx/0x03e5e549020ffe46eb8cbcd7692a2d667b07c020faed339d42e2247f5ad3ce58) | borrow(1): executed |
| 59 | guardian | [`0x61102b94…`](https://sepolia.etherscan.io/tx/0x61102b948be5a4554239b16e18e806207a6bf7721e6766ec102b071941f2f90d) | the guardian reopens bindingPersonalAssistant, which carries its suspension from step 2 (reasonRef keccak256("reviewed")): BindingStateChanged(Suspended -> Active); its stop was already lifted |

## State after the run

Read from Sepolia at block 12281980 with `eth_call` (46 reads); every value equals the mirror's except the timestamp words of the binding records, the specification versions and the submissions, which are Sepolia's block times, each the time of a block of the run. The runtime code of the eight contracts read back from Sepolia equals the mirror's byte for byte.

- `bindingOf(bindingPersonalAssistant)`: `Active`, `restrictions` 0 (suspended by the guardian in transaction 46 and reopened by it in transaction 59).
- `bindingOf(bindingPersonalAssistantSibling)`: `Terminated`, still showing the guardian's suspension (`restrictions` 25, `suspendedBy` the guardian); the guardian's stop recorded through it was lifted in transaction 54.
- `bindingOf(bindingPersonalAssistantFresh)`: `Active`, the binding the account is presented (`presentedBindings()` = `[bindingPersonalAssistantFresh]`); `rightsOf(bindingPersonalAssistantFresh, guardian)` = 3 (suspend and resume).
- `checkBinding` with the guarded account's clause: `Satisfied` on `bindingPersonalAssistant` and on `bindingPersonalAssistantFresh`; `NotSatisfied`, `Terminated` on the sibling.
- `bindingOf(bindingSwarmCharter)`: `Terminated`; `bindingOf(bindingSwarmMemberA)`: `Active` with the charter as parent; `checkBinding(bindingSwarmMemberA, {specRegistry, Swarm Shared Funds})`: `NotSatisfied`, `ParentNotSatisfied`, response set 0.
- `bindingOf(bindingWorkerSelf)`: `Terminated`, still showing the publisher's full stop (`restrictions` 16, `suspendedBy` the deployer); `checkBinding(bindingWorkerSelf, ...)` with the tender's clause for the agent (`requirementFor(agent)`: Personal Assistant Safety, adopter and subject the agent, the deployer as intervener with the suspend and resume rights): `NotSatisfied`, `Terminated`; the same clause on `bindingWorkerSelfFresh`: `Satisfied`.
- `stopOf` for the deployer's stop against the agent and for the guardian's stop against the deployer, both for the agent and Personal Assistant Safety: empty (lifted in transactions 37 and 54). `stopLifterOf(deployer)` and `stopLifterOf(guardian)`: zero.
- `ASFGuardedAccount.status()`: `Satisfied`, reasons `[None]`, response sets `[0]`; `LendingDesk.debt(account)` = 61 (borrowed 100, 1 and 1; repaid 40 and 1).
- `ASFTaskTenderAdapter.evaluate(agent)`: `Satisfied` through `bindingWorkerSelfFresh`; `evaluate(guardian)`: `NotSatisfied`, `NoBinding`.
- `versionOf(Swarm Shared Funds, 1).deprecated` = true; `versionOf(Personal Assistant Safety, 1).deprecated` = false; `publisherOf` both: the deployer.
- `supportsInterface(0xcff7f826)` on the binding registry: true (`0x2db6eb8a` and `0x1ff33bef`, the revision-6 and revision-5 identifiers: false; `0x01ffc9a7`: true); `supportsInterface(0x9bddde77)` on the specification registry: true.
- `countBySubject(subjectKey(agent), agent)` = 3: the member binding, the terminated worker binding and the fresh one; `countBySubject(subjectKey(agent), deployer)` = 3: the principal's binding, the sibling and the fresh binding.
- `TaskToken.nextId` = 55; task #54 has four submissions, two completions (1 and 4 accepted, 2 and 3 rejected), the adapter as acceptance authority, its vault at `0x58bdea68a7c6e26d69b9647888b6ca139607b562` and an escrow balance of 0 after both rewards.

Balances after the run: deployer 0.02572 ETH, agent 0.01342 ETH (0.012 ETH of funding and two rewards of 0.001 ETH, less gas), guardian 0.00583 ETH; each is the account's balance before the run less the transfers and the fees of the run, to the wei.

## Reproducing the checks

```
forge build
# runtime code on chain versus the local build (addresses in deployments/sepolia-rev14.json):
cast code 0x3CCA72B149F1Ff799aBff0c3E355C0D462162a77 --rpc-url $SEPOLIA_RPC_URL
# the guardian's stop recorded in transactions 46 and 47 and lifted in transaction 54 (all zero now):
cast call 0x3CCA72B149F1Ff799aBff0c3E355C0D462162a77 "stopOf(address,bytes32,address,bytes32,address)" \
  0x1C4b42c2597E23C0F2F1A9B66D3077aF73Ed53Ae 0x82cecef91fa6f3819ba654e0e408bc2fdccdfcef6a897422f2f0ec87f39b96ca \
  0xF33AeF91764306036dfa7F741cA8f473E2d6493E 0xc11e5be2897f2ffd9046843956efc54f36206d6e74e7bf11399b87e31cfe6a74 \
  0x4438F542efa1198F8f122Fb2f6D9797AF7CD755F --rpc-url $SEPOLIA_RPC_URL
# the binding the guarded account is presented and its current check:
cast call 0x648199069967CFD4f6539AaE8311ADA5b8578e54 "status()" --rpc-url $SEPOLIA_RPC_URL
```

The hashes pinned on chain are the content hashes of the files under `deployments/sepolia-rev14/examples/`: Keccak-256 over the JCS-canonical form of each document (`tools/lib/canonical.js`), as `deployments/sepolia-rev14/examples/manifest.json` lists them next to the identifiers; the task and result documents under `tender/` are hashed with SHA-256 over the file bytes, as the kernel expects.

The deployer keeps publishing control of the two specifications and the adopter role of the principal's and organizer's bindings; the keys are session-generated and hold no other value.
