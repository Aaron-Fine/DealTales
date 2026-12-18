# Verification plan and risk register

Created 2026-12-17 · Draft 0.1

All checks are proposed. No engine tests have run.

| Order | Risk | Evidence required to proceed |
|---|---|---|
| 1 | Native packaging fails | Draw, save, restore and repeat in packaged Ren’Py and Godot builds. Verify Ren’Py rollback against a headless transcript. |
| 2 | Rules permit impossible states | Hearts fixtures and generated legal histories preserve 52 unique cards, suit obligations and 26 raw penalty points before adjustments. |
| 3 | Ordinary strategy sees hidden cards | Change only undisclosed cards in reachable deals. With matching views, memory and RNG, require identical ordinary actions, reasons and public cues. Include delayed reactions. |
| 4 | Teachers invent reasons | Trace each claim to a rule, observation, deduction, preference or measured comparison. Human-review disagreements and misleading certainty. |
| 5 | Narrative cues misattribute luck | Run the matrix below. Check both emitted events and forbidden reactions. |
| 6 | Generalization costs exceed savings | Add Cassino captures, Cribbage cut enumeration and Gin meld fixtures. Record changes to the core API and effort per game before extracting shared abstractions. |
| 7 | Explanations interrupt play | Observe a learner trying a new deal unaided. Record misunderstood rules and repeated interruptions. Trim automatic dialogue first. |

## Narrative regression matrix

| Fixture | Expected | Forbidden |
|---|---|---|
| Only legal card completes a moon shot | Special result | Standout decision based solely on the result |
| Cribbage player at 119 plays the only card that scores two immediately | Exact immediate-win assessment after checking every alternative | Claim other lines eventually lose |
| Strong estimated choice followed by unlucky draw | Retain original assessment with its uncertainty | Retroactive blunder label |
| Lucky starter changes the leader | Lead change if confirmed at scoring | Skill credit for drawing the starter |
| Gin undercut leaves same leader | Undercut | Lead change |
| Hearts fixture in event spec | One combined reaction to two facts | Duplicate relationship rewards |
| Private discard exposes a future threat | Private feedback where authorized | Public voice line, portrait change or sound that gives it away |
| Ask for advice, branch, then restore | Identical next decision and original ledger | RNG drift or lasting rewards |
| Enter a tie then take a narrow lead | Tie, then lead if applicable | Major reversal from a zero-margin endpoint |

Record ruleset, seed, ordered actions, agent versions, observations and expected outputs in private test fixtures. Minimize failing histories into regression cases. Never put hidden test diagnostics into live dialogue payloads.
