# Review and release status

This is the implementation contributor's adversarial review record, **not an independent audit or independent sign-off**. A separate IdentityMD contributor must review the source, tests and final launch manifest before release. No independent reviewer was available in this worker session. Deployment and explorer verification remain the authorized launch service's responsibilities; this worker has not broadcast a transaction or claimed a deployed address.

## Reviewed scope

Production: `src/PlaneLyricCellNFT.sol`, `src/LyricMetadata.sol`, `src/TextBuffer.sol`, and their vendored OpenZeppelin 5.1.0 import closure. Deployment rehearsal: `script/DeployPlaneLyricCellNFT.s.sol`. Test harnesses and mocks are not application contracts to deploy.

Review followed the supplied pinned Ethereum security reference, concentrating on authority, payment conservation, reentrancy, ABI identity, bounded rendering, and immutable dependencies. No confirmed unresolved application defect was identified in this pass. That conclusion is limited by the tests and manual analysis below and does not replace independent review.

## Adversarial checks and evidence

| Surface | Concrete attempts and expected behavior | Evidence |
| --- | --- | --- |
| Authority | Nonholders attempt ERC-721 transfers; factory attempts withdrawal without credit; unknown admin/upgrade/pause selectors fail | `PlaneLyricCellNFT.t.sol`, `Deployment.t.sol` |
| Supply and uniqueness | Mint all 10,000 distinct scaffolds, accept the last, reject number 10,001; replay another wallet's exact scaffold with a different parent | `Payments.t.sol`, `PlaneLyricCellNFT.t.sol` |
| ABI aliasing | Shared title/artist pointers, shared dynamic slice pointers, relocated strings, nonzero string padding, trailing calldata; all equivalent decoded tuples must have the same commitment | `CanonicalEncoding.t.sol` |
| Payment aliases | Holder, composer, treasury and minter overlap in every role combination; balances add and withdrawal pays exactly the ledger | `Payments.t.sol` |
| Parent dependency | Nonexistent, zero-returning, reverting and missing-code parents; owner transfer between mints; no parent call for standalone | `Validation.t.sol`, `PlaneLyricCellNFT.t.sol`, `SepoliaIntegration.t.sol` |
| Safe mint | Reverting hook, wrong selector, no receiver; all state and credits roll back; a successful hook observes finalized state | `Receivers.t.sol` |
| Reentrancy | NFT and ETH callbacks attempt both mint and withdrawal; guard rejects nested entry; authorized NFT transfer during callback remains possible | `Receivers.t.sol` |
| Failed ETH delivery | One credited holder refuses ETH, keeps its credit, and does not block composer/treasury withdrawals; later retry succeeds | `Receivers.t.sol` |
| Gas failure | Insufficient-gas mint and withdrawal calls must fail atomically, never report success without their required effect | `GasAndEvents.t.sol` |
| Metadata | Parse every stored field back from JSON, decode SVG independently, count 16 cells/24 edges, verify XML/URI escaping, max text/ranges/counts, all sources/voices | `Metadata.t.sol` |
| Arithmetic | All fee shares conserve value under aliases; royalties work even at uint256 maximum; graph event sum ≤2,048 per cell | `Payments.t.sol`, royalty fuzz test, maximum metadata test |
| State sequences | Random mint, duplicate, parent change, transfer, approval and withdrawal sequences conserve funds and preserve ownership, supply, commitments, creator and parent link | `test/invariant/LyricInvariant.t.sol` |
| Deployment floor | Empty-chain factory deployment, no constructor calls, bounded runtime/initcode, no reachable DELEGATECALL/CALLCODE/SELFDESTRUCT | `Deployment.t.sol` |

## Measured validation

- Solidity 0.8.26, pinned settings in root `foundry.toml`; Foundry 1.9.0.
- `forge build --sizes`: application runtime 17,876 bytes; initcode 18,784 bytes. EIP-170 and EIP-3860 margins remain positive. No external library linking is required.
- Final seeded offline suite: 50 passed, zero failed, one expected Sepolia integration setup skip; 512 runs per fuzz test. The invariant campaign completed 128 runs × 64 calls = 8,192 operations with zero unexpected reverts. Both fund conservation and identity/ownership/data invariant conditions passed. The full 10,000-edition test runs with aggregate test gas metering suspended, while individual gas tests remain metered.
- Maximum metadata fixture: `tokenURI` used 1,749,692 measured view gas and returned 15,082 bytes. A static call capped at 16,769,999 gas succeeded. This fixture uses eight slices, maximum string lengths and URI escapes, maximum numeric index widths, 16 cells, 256 events and voice 6. A separate fixture checks maximum XML ampersand expansion. Both allocated buffers have explicit bounds checks.
- Live read-only Sepolia observation at block 12,418,727: baseline runtime length 20,975 bytes, name `Tiled Planes Sound World`, symbol `PLNSND`, supply 0. Runtime hash is recorded in `docs/sepolia-baseline.json`; this observation alone does not establish explorer source equivalence.
- Sepolia integration: three tests passed at that block using the live baseline code. A locally minted original parent, holder transfer, linked allocation, local withdrawal, standalone mint and nonexistent-parent rejection were exercised. Tests account for ETH already present at local CREATE addresses as excess, not as mint credits.
- `forge fmt --check` passes after formatting.

The protected tests were read as acceptance inputs; this record does not claim their later manifest-driven factory rehearsal has already run. The worker's deployment tests independently rehearse the supplied restrictions without environment variables. Slither, Mythril and an external independent audit were not run.

## Manual analysis and trust assumptions

The only fee-bearing entry point requires exactly MINT_FEE. Every mint is fully validated before storage writes. Both external parent queries use STATICCALL through view interfaces, and the linked path refuses zero payees. All mint state, including all credits, is settled before the safe-mint callback. Withdrawals check only the caller's credit, zero it and reduce total liability before calling the payee. Both fee-bearing operations share OpenZeppelin's persistent reentrancy guard. A revert unwinds accounting and events.

Aliases cannot overwrite shares because each credit uses addition. Only a fixed fee is multiplied, all cumulative fees are bounded by 50 ETH, and royalties divide instead of multiplying an arbitrary sale price. Treasury receives the subtraction remainder. Invariant expected-credit accounting uses literal ETH allocations independently of the contract's basis-point implementation.

Scaffold identity uses typed `abi.encode`, never raw calldata or adjacent packed dynamic values. Bounds precede hashing/storage/rendering. Strings exclude JSON/XML structural delimiters; accepted URI-sensitive characters are escaped losslessly in JSON, and ampersands are escaped in SVG. User text is only inserted in text content. The SVG has no script, external resource, or user-controlled attribute/URL. Buffer writes check capacity and use Cancun MCOPY only within allocated memory, then finalize once. All rendering loops are bounded by the validated eight slices and fixed 16-cell graph.

The automated Forge lint warnings were reviewed: integer row-index division intentionally truncates; buffer/validation reverts in bounded loops are required; default-initialized locals are assigned in successful parent-query branches or intentionally accumulate from zero; and the ETH call occurs under the guard after liability effects. None of those warnings was suppressed as a substitute for analysis.

The immutable parent is trusted to implement the reference ABI and preserve the intended ownership/creator semantics. Standalone mints and existing withdrawals do not depend on parent availability. Future parent failures can disable linked mints with no local override. A malicious/compromised beneficiary cannot take another payee's existing credit but may refuse its own payment indefinitely.

## Explicit residual behavior and release gates

1. Public scaffold mints are first-come and front-runnable. No authorization proves authorship. CID changes and other field changes create different typed scaffolds; there is no semantic deduplication.
2. The royalty recipient is the Lyric-Cell minter, following the reference creator convention. Secondary royalties depend on marketplace compliance and are not accrued by this fee ledger. Independent review must confirm that convention against the requested economics.
3. Credits are a snapshot of parent payees at mint. NFT transfers do not transfer accrued money. A contract payee unable to call withdrawal or receive ETH can strand its credit. No role can redirect or rescue it.
4. Forced excess ETH and accidentally transferred assets cannot be swept. The accounting invariant is equality without forced excess and balance ≥ liabilities when excess exists.
5. The compact schema stores counts and timing ranges, not source media, cells/events payloads, complete reference JSON, or proof of licensing. CID integrity/availability and source rights are off-chain responsibilities.
6. No owner, pause, or upgrade capability exists to correct mistakes after launch. A replacement contract would be a separate deployment, not an upgrade.
7. Complete the separate independent contributor review, final manifest/factory checks, authorized Sepolia deployment, confirmed receipt publication, and explorer verification before describing this application as released or deployed.
