# ERC-8468: Agent Safety Framework (ASF)

Reference repository of **ERC-8468, Agent Safety Framework (ASF)** (Draft): a registry model through which the safety arrangements that govern autonomous systems (agents, swarms, economic units, any referenceable system) become protocol objects with a source, a version, a scope, an attributable adoption relation and a lifecycle.

Status: Draft. ERC-8468 was assigned on 2026-10-27 in [ethereum/ERCs#2113](https://github.com/ethereum/ERCs/pull/2113) (filed on 2026-10-25 under the placeholder number 9999) and merged into ethereum/ERCs as a Draft on 2026-11-25 with the text of revision 10; revision 11 was merged as an update on 2026-11-30 in [ethereum/ERCs#2249](https://github.com/ethereum/ERCs/pull/2249), revision 12 on 2026-12-02 in [ethereum/ERCs#2265](https://github.com/ethereum/ERCs/pull/2265), revision 13 on 2026-12-04 in [ethereum/ERCs#2301](https://github.com/ethereum/ERCs/pull/2301), revision 14 on 2026-12-06 in [ethereum/ERCs#2321](https://github.com/ethereum/ERCs/pull/2321), and revision 15 on 2026-12-08 in [ethereum/ERCs#2343](https://github.com/ethereum/ERCs/pull/2343). Discussion thread: [ERC-8468: Agent Safety Framework (ASF)](https://ethereum-magicians.org/t/erc-8468-agent-safety-framework-asf/30073) on Ethereum Magicians. This repository holds revision 15 of the draft (v0.16.0). Reference implementation, schemas, vectors, worked examples and two closed-loop consumers are complete and tested; the evidence run was executed on Sepolia four times, with the revision-5, revision-7, revision-10 and revision-14 contracts (36, 43, 58 and 60 transactions), all transactions successful and all contracts verified (see below); the contracts of the fourth run are the current ones, revision 15 changing only the text.

## What it is

The framework standardizes two objects and one check, and consumes everything else from the standards that already provide it.

1. **Safety Specification.** A reusable, versioned, content-addressed document: which protected interests a set of requirements serves (`assets-economic`, `information-privacy`, `control-rules`, `credit-eligibility`, `human-public`, each with the roles whose interest is protected: principal, operator, counterparty, bystander, public), which constraints apply and under which profile, which uses are permitted and prohibited, who may adopt and enforce, which evidence is expected, through which channels and at which **enforcement locations** (`self`, `account`, `runtime`, `custodian`, `contract`, `collective`) the constraints are enforced, how unknown conditions and failures are handled, and which remedies are pre-accepted (reversibility, intervention window, service continuity, incident reporting). Versions are immutable; publishing version 2 changes nothing for adopters of version 1.
2. **Safety Binding.** The attributable, on-chain statement that an adopter (always `msg.sender`) adopts one pinned specification version for one subject within one scope, under a named external authority basis, with declared enforcement locations, a validity window, named **interveners** with explicit rights, and a lifecycle `Active -> Suspended -> Active | Terminated`. A suspension records who made it, and no suspension narrows a record: the adopter's own suspensions are its share of the record, which it adds to by suspending, a suspended record included, and withdraws by resuming, and an intervener's suspensions are the set it holds the record with. A suspension recorded by an intervener can be lifted only by an intervener holding the resume right, never by the adopter while any intervener whose suspension is on the record still has its stop standing (every such intervener holds the record, whose set is then the adopter's share and the union of the sets they hold it with, and the adopter's resumption withdraws only its share; once the last of them lifts its stop the record is the adopter's again, for good, keeping that intervener's set until it is resumed, and a later recording of a stop does not hold it again; the adopter can always terminate, and a terminated record keeps showing the stop it carried), and an intervener's suspension is never blocked, neither by an existing suspension (it widens a record that interveners hold, and starts afresh, as its own, a record the adopter suspended itself or one that no intervener holds any more, keeping the adopter's share) nor by termination (it records the intervener's stop through a terminated record, which itself never changes); a record's response document is always the document of the account whose suspension started it. An intervener's suspension is also a **standing stop** against the adopter for the subject and the specification, and the stop is the intervener's: it outlives the termination of the binding it was recorded through, widens by union when the intervener suspends another binding of the adopter (a response document supplied with the widening states the widened requirements or names the document it supersedes), is lifted only by that intervener or by the one lifter it named (by no right of the adopter, and not by the resume holders of a binding; lifting through `liftStop` ends only that intervener's response, while its `resume` of a record also reopens the record, the adopter's share included), and no binding of that adopter for that subject and specification satisfies a clause that names the intervener while it stands. A suspension carries a combinable set of **response requirements** (`RESTRICT_NO_NEW_RISK` 1, `RESTRICT_SHRINK` 2, `RESTRICT_ESSENTIAL_ONLY` 4, `RESTRICT_DERISK_ONLY` 8, `RESTRICT_FULL_STOP` 16; full stop dominates) and the hash of a structured **intervention response** document that states who started the response, what it covers, what it prohibits, allows and keeps running, how in-flight actions are handled and who may end it. Bindings can be **derived** from a parent binding and never widen it. A binding identifier is never recreated.
3. **The check.** `check(requirement, bindingIds)` evaluates a requirement set (clauses combined by all-of / any-of / k-of) against candidate bindings at the current block time and returns `Satisfied`, `NotSatisfied` or `Unknown` with a reason and the response set in force per clause. A clause can also require **interveners** with given rights, so that a resource insists that someone other than the subject can stop it; a clause that names interveners also closes the resume right to the accounts it names, since the adopter chooses the interveners and could otherwise lift any stop through an account of its own. Pure registry logic (existence, state, validity, pin, adopter, subject, scope, enforcement, required interveners, standing stops by the accounts the clause names, ancestors); no policy is evaluated, and `Unknown` never counts as satisfied. The response set in force is the union over the binding, its suspended ancestors and the standing stops of the accounts the clause names (empty when the chain is terminated or expired), returned whatever reason is reported first, so a parent's de-risk-only response reaches derived bindings intact, a full stop anywhere in the chain is visible below it, and a record the adopter suspended itself with a mild set cannot hide an intervener's full stop from a consumer that applies the set. The verdicts and reasons are the registry's own; the native results of permission, policy and validation mechanisms that consumers read alongside them are preserved, not normalized.

The registry never decides whether the adopter was entitled to adopt (consumers verify that against the permission source named by `authorityRef`), whether an action is permitted (policy and permission mechanisms do), or whether the arrangement is actually enforced (the declared locations are attributable commitments; evidence and the mechanisms carry the verification). Incident reports, claims and labels have no effect of their own; only the rules of the consumer that reads them give them one.

Two consumers close the loop at an execution boundary: `ASFGuardedAccount` (an operator may act only while the principal's binding is satisfied; de-risking calls stay open while the response set in force, of the presented binding, of its suspended ancestors and of the standing stops its requirement relies on, includes `RESTRICT_DERISK_ONLY` and not `RESTRICT_FULL_STOP`; there is no path that skips the check) and `ASFTaskTenderAdapter` (an acceptance authority for token-bound task tenders that admits only fulfillers holding the required bindings, with the task publisher as a required intervener, and leaves the tender's own clock in force on `Unknown`; tested against the real TASK-KERNEL v3.0 `TaskToken`).

## Analysis basis

The design memo (`docs/design-memo.md`) maps the problem space on three axes used as a multi-label index, never as an exclusive classification: seven **links** of an agent system (substrate, identity, authority, information flow, decision, accountability, collective), five **protected domains** (the `protects.domain` values above) and six **sources** of failure. Eight requirement families group the profiles. The memo also carries the object-and-authority attribution table (which object settles which question, and under whose authority), a walkthrough of fourteen scenarios against the registry behaviour and the test suite, and the overlap and adaptation review against the neighbouring proposals.

## Repository

```
ERCS/erc-asf.md                      ERC text (source; the filing package names it erc-8468.md)
assets/erc-asf/
  contracts/                         ASFSpecificationRegistry, ASFBindingRegistry, ASFTypes, ASFErrors,
                                     interfaces/ (incl. the vendored ITaskTenderKernel subset),
                                     libraries/ (ASFKeys, ASFRequirementLib; ASFEvaluation and ASFLifecycle: the
                                     registry's check and its writes as externally linked libraries),
                                     examples/ASFGuardedAccount, adapters/ASFTaskTenderAdapter
  schemas/                           JSON Schemas (safety specification, safety binding, requirement set,
                                     intervention response, profile descriptor, common)
  vectors/                           interface ids, identifiers, keys, canonicalization, spec id, binding id,
                                     requirement id, response requirement bits, example hashes
  examples/                          2 specifications, 4 bindings (one derived), 2 requirement sets,
                                     3 intervention responses (one widening), 6 profile descriptors, manifest.json
test/                                Foundry suite (115 tests, 89 of them negative conformance scenarios)
                                     incl. a model of the lifecycle checked over random sequences, ethers <-> solc
                                     vector cross-checks and the vendored TaskToken fixture
tools/                               build-examples.js, vectors.js, validate.js, lint-erc.js, lib/canonical.js,
                                     test/ (node --test)
script/SepoliaEvidence.s.sol         evidence run (deploy, publish, adopt, guard loop, tender loop, stop loop, lifecycle, set loop)
scripts/make-filing-package.py       builds ercs-pr-package/ for the ethereum/ERCs pull request
deployments/                         Sepolia records of the four runs: addresses and identifiers, the transactions,
                                     the relinked examples (sepolia*, revision 5; sepolia-rev7*, revision 7;
                                     sepolia-rev10*, revision 10; sepolia-rev14*, revision 14)
docs/                                design memo, Magicians post and revision notes, test record, Sepolia runbook
                                     and the four evidence records
```

## Build and test

```
npm install
forge build
forge test
npm run check          # rebuild examples, regenerate vectors, validate schemas, run the tool tests
npm run lint:erc       # eipw lint of the ERC text (spelling findings are listed, not gating)
python3 scripts/make-filing-package.py                 # --number and --discussions-to override the defaults (8468, the thread URL)
```

`forge` needs solc 0.8.30 (downloaded automatically) and the vendored `lib/forge-std` (1.9.7). The project compiles via IR (`via_ir = true` in `foundry.toml`; the suite also passes without it): the binding registry delegates its check to the externally linked library `ASFEvaluation` and its writes (`adopt`, `suspend`, `resume`, `terminate`, `liftStop`, `setStopLifter`) to `ASFLifecycle`, which keeps the registry's deployed code within the per-transaction gas cap of networks that price code deposit heavily (see `docs/sepolia-evidence.md`); the interface, the identifiers and the behaviour are unchanged by the split.

## Identifiers

| Item | Value |
|---|---|
| `IASFSpecificationRegistry` interface id | `0x9bddde77` |
| `IASFBindingRegistry` interface id | `0xcff7f826` |
| Content hash | `keccak256(UTF-8(JCS(document)))` (RFC 8785) |
| `subjectKey` | `keccak256(UTF-8(reference))`, account reference `eip155:<chainId>:<lowercase address>` |
| `scopeKey` | `keccak256(UTF-8(JCS(scope object)))` |
| `specId` | `keccak256(abi.encode(chainId, specRegistry, publisher, salt))` |
| `bindingId` | `keccak256(abi.encode(chainId, bindingRegistry, adopter, subjectKey, scopeKey, specRegistry, specId, version, salt))` |
| `requirementId` | `keccak256(abi.encode(RequirementSet))`; a clause carries `(address,uint8)[]` required interveners |
| `responseRef` | content hash of the intervention response document |

## Relation to other proposals

The framework is designed to sit on top of existing and emerging agent standards without normative dependencies: identity and reputation registries, wallet permissions and delegations, action-bound policy verdicts, agent mandates, collective decision mechanisms, task tenders and skill packages, swarm charters, economic units and resource discovery are referenced by bindings and requirement sets as the subjects, scopes, authority bases and enforcement mechanisms of an adoption, never re-defined, and their own results are read as they are. The ERC text requires only ERC-165.

## Sepolia

The evidence run (`script/SepoliaEvidence.s.sol`) has been executed on Sepolia four times, each time against the live TASK-KERNEL v3.0 `TaskToken`. The record of each run is in `deployments/` and `docs/`; the procedure in `docs/sepolia-runbook.md`.

The fourth run, on 2026-12-06 (blocks 12281886 to 12281911), deployed the current contracts, revision 14 (interface identifier `0xcff7f826`; revision 15 changes only the text), with three new keys, and executed the phases of the third run unchanged: 60 transactions (the 58 of the third run and the two transfers that fund the new agent and guardian keys), all successful, 0.00503 ETH in fees. Every transaction emits the events of the corresponding transaction of the third run, every application log equals the rehearsal mirror's, and the state read back after the run equals the mirror's except for block times. Revisions 11 to 14 change the lifecycle, and revisions 13 and 14 also the evaluation of a record's set (Section 8.1: a withdrawn suspension returns the record to its adopter, a record that no intervener holds starts afresh, every intervener whose suspension is on a record holds it, and the adopter's own suspensions are its share of the record, which no suspension narrows); the cases they decide differently do not occur in the script and are covered by the test suite. `docs/sepolia-evidence-rev14.md`, `deployments/sepolia-rev14.json`, `deployments/sepolia-rev14.transactions.json`.

| Contract (revision 14) | Sepolia address |
|---|---|
| `ASFSpecificationRegistry` | `0xF33AeF91764306036dfa7F741cA8f473E2d6493E` |
| `ASFBindingRegistry` | `0x3CCA72B149F1Ff799aBff0c3E355C0D462162a77` |
| `ASFEvaluation` (library linked by the binding registry) | `0x8Bb0BF2DBc522F91Ec3D148023E874691a44e886` |
| `ASFLifecycle` (library linked by the binding registry) | `0x63C791c53d31d8B9A4CCa2ab847C28b76AD35f5f` |
| `ASFGuardedAccount` | `0x648199069967CFD4f6539AaE8311ADA5b8578e54` |
| `OperatorProbe` | `0x6DE8F7210D7DaD0156E7F3A8dF4D7eb00F8ddA4f` |
| `LendingDesk` | `0xDf413e0FB291b3B23198512A2099754CefcBE7C0` |
| `ASFTaskTenderAdapter` | `0x9Ca887246734153fA41bDf1F0D78676e004D5C8b` |
| `TaskToken` (live TASK-KERNEL v3.0, consumed) | `0xA62059A498E40C4Ae4aF926E2B00C1Ff122bDdb7` |

All eight deployed contracts are verified on Sourcify (runtime and creation match; solc 0.8.30, optimizer 200 runs, via IR). Specification identifiers: Personal Assistant Safety v1 `0xc11e5be2…6a74`, Swarm Shared Funds v1 `0x3270bf10…9301` (full values in `deployments/sepolia-rev14.json`).

The third run, on 2026-11-15 (blocks 12140959 to 12140990), deployed the revision-10 contracts (interface identifier `0xcff7f826`). Besides the phases of the second run it exercised the set loop that revision 8 added: the guarded account's clause names the guardian as a required intervener; the guardian suspends the presented binding with its de-risk-only response and widens its standing stop to a full stop through a sibling binding with a response document that names the one it supersedes; repayment through the account is refused although the presented record shows de-risk only; the principal terminates the sibling, adopts a fresh binding, suspends it itself with de-risk only and presents it, and repayment is refused again because the guardian's full stop is in the response set in force; once the guardian lifts its stop, repayment passes under the principal's own suspension and borrowing does not, until the principal resumes. 58 transactions, all successful, 0.00464 ETH in fees; every application log equals the rehearsal mirror's; `docs/sepolia-evidence-rev10.md`, `deployments/sepolia-rev10.json`, `deployments/sepolia-rev10.transactions.json`. Those contracts stay deployed as they were.

| Contract (revision 10) | Sepolia address |
|---|---|
| `ASFSpecificationRegistry` | `0x9cC8A10207F6B3E54241657cD040580939dDef5A` |
| `ASFBindingRegistry` | `0x17D5A20094d5C97C53d921b101Fe8A9eE7c031D7` |
| `ASFEvaluation` (library linked by the binding registry) | `0x7Dad89304047AC97814405921d140616f1708032` |
| `ASFLifecycle` (library linked by the binding registry) | `0x00706AD939f32e8e40833658485b410Def0662Eb` |
| `ASFGuardedAccount` | `0xb2E426d9b2A6f9A884ff9303288949267D76863D` |
| `OperatorProbe` | `0xf4217a47323b5212172F308A4Be1B862b702bBd7` |
| `LendingDesk` | `0xe8E77A1dD2b39B3f2C63e8f1528287d05758E9B2` |
| `ASFTaskTenderAdapter` | `0x2b7662128D9bc8Bd59E4a1206C19EE71be9A8cFf` |
| `TaskToken` (live TASK-KERNEL v3.0, consumed) | `0xA62059A498E40C4Ae4aF926E2B00C1Ff122bDdb7` |

All eight deployed contracts are verified on Sourcify (runtime and creation match; solc 0.8.30, optimizer 200 runs, via IR). Specification identifiers: Personal Assistant Safety v1 `0xc2675934…3bf6`, Swarm Shared Funds v1 `0xc923ee99…14d9` (full values in `deployments/sepolia-rev10.json`).

The second run, on 2026-10-27 (blocks 12003345 to 12003478), deployed the revision-7 contracts (interface identifier `0xcff7f826`): it deployed both registries with their two linked libraries, published the two example specifications, created the example bindings (including the derived member binding), exercised the guarded-account loop (execute, the guardian suspends with its de-risk-only response and the registry records the guardian's standing stop, the de-risk call passes, new exposure reverts, the guardian's resume lifts its stop), the tender loop against the live `TaskToken` (the bound worker accepted and paid, the unbound submitter rejected), the standing-stop loop of Section 8.5 (the task publisher stops the worker's binding; the worker terminates it and adopts a fresh one, submits and is rejected with `StoppedByIntervener`; the publisher lifts its stop through `liftStop`; the worker submits again and is accepted and paid) and the lifecycle phase (the principal's full-stop response refuses even repayment, charter termination, the derived binding reporting `ParentNotSatisfied`, deprecation). 43 transactions, all successful; `docs/sepolia-evidence-rev7.md`, `deployments/sepolia-rev7.json`, `deployments/sepolia-rev7.transactions.json`. Those contracts stay deployed as they were.

| Contract (revision 7) | Sepolia address |
|---|---|
| `ASFSpecificationRegistry` | `0x9110b622a17F83065f1e9773D961EB10672932e5` |
| `ASFBindingRegistry` | `0x136E2a88e1B518342CD997423BDa69Dd2c68e919` |
| `ASFEvaluation` (library linked by the binding registry) | `0x9b12f62D69EAfc9a240b9AB889cC1647Bf9C56db` |
| `ASFLifecycle` (library linked by the binding registry) | `0x6a6F645eC9F161735Cc22D441aFD1f513f3b143b` |
| `ASFGuardedAccount` | `0xc88A3FdbC5a4934D335b24416cC9fbF4046e88b0` |
| `OperatorProbe` | `0xA5cA2A45E0160c6fCAf00Fa846E9cD4C6241a18c` |
| `LendingDesk` | `0x655B256CC0f942fff44b977A50B00bE7391C7341` |
| `ASFTaskTenderAdapter` | `0x015393ECe2E3072055A3Fbe8Fc7f2979B7C7F3Ed` |
| `TaskToken` (live TASK-KERNEL v3.0, consumed) | `0xA62059A498E40C4Ae4aF926E2B00C1Ff122bDdb7` |

All eight deployed contracts are verified on Sourcify (runtime and creation match; solc 0.8.30, optimizer 200 runs, via IR). Specification identifiers: Personal Assistant Safety v1 `0x5ed86852…0e2a`, Swarm Shared Funds v1 `0x57dadd22…6888` (full values in `deployments/sepolia-rev7.json`).

The first run, on 2026-10-26 (blocks 11994931 to 11995051), deployed the revision-5 contracts (interface identifier `0x1ff33bef`, one linked library) and exercised the same phases without the stop loop: 36 transactions, all successful, seven contracts verified on Sourcify; `docs/sepolia-evidence.md`, `deployments/sepolia.json`, `deployments/sepolia.transactions.json`. Those contracts stay deployed as they were.

| Contract (revision 5) | Sepolia address |
|---|---|
| `ASFSpecificationRegistry` | `0x1939665F5905d0d9135Da4f27e36f1B8c84E014b` |
| `ASFBindingRegistry` | `0xc3e1A1Cb021Ab96EBBeD3279018840016114A5c4` |
| `ASFEvaluation` (library linked by the binding registry) | `0x663B84f1BfcE37bE4a78358b0301B5d5E5079269` |
| `ASFGuardedAccount` | `0x40AaD5106A7a13B15892E53099f6bD06bCF80aD3` |
| `OperatorProbe` | `0xD68B1bB09399Ca6acc802Bf2E2A4346ec810da77` |
| `LendingDesk` | `0x78A466eb7A5FB8E101b02bf3EAee9E6f9C701d9E` |
| `ASFTaskTenderAdapter` | `0x51772fabFB757Fb5A4186c0435Ec4fa76D75CE4e` |

## License

CC0-1.0 (see `LICENSE.md`).
