# Verification plan and risk register

Created 2026-12-17 · Revised 2026-12-18 · Draft 0.2

All checks are proposed. No engine tests have run.

## POC checks

- Run the fixture headlessly. Assert J♣, 9♣, the learner’s choice and Q♠ in order. Reject 4♠ and 8♥ separately and compare complete state before and after.
- With 5♣ expect William +13. With K♣ expect learner +13. All other score deltas are zero. Assert one cue, four captured cards and twelve cards left in hands.
- Give James a club instead of 6♦ in a negative test. He must follow suit. Suppress the queen line and cue. This catches dialogue tied to turn numbers.
- In the export, skip dialogue, click twice, try a drag during speech and restart during an animation. Verify a single commit per turn and no stale highlights or cues.
- If testing concealed play, compare identical choices with the same starting hands. Inspect dialogue and highlights for private details.

## Full game and later checks

| Order | Risk | Evidence required to proceed |
|---|---|---|
| 1 | Save drift | Restore the Godot session at a stable decision. Compare cards, next action, commentary memory and cue ledger. |
| 2 | Rules permit impossible states | Full Hearts fixtures and 10,000 generated legal histories preserve 52 unique cards, suit obligations and 26 raw penalty points before adjustments. |
| 3 | Ordinary strategy sees hidden cards | Change only undisclosed cards in reachable deals. With matching views, memory and RNG, require identical ordinary actions, reasons and public cues. Include delayed reactions. |
| 4 | Teachers invent reasons | Trace each claim to a rule, observation, deduction, preference or measured comparison. Human-review disagreements and misleading certainty. |
| 5 | Narrative cues misattribute luck | Run the matrix below. Check both emitted events and forbidden reactions. |
| 6 | Generalization costs exceed savings | Add Cassino captures, Cribbage cut enumeration and Gin meld fixtures. Record changes to the core API and effort per game before extracting shared abstractions. |
| 7 | Explanations interrupt play | Observe a learner trying a new deal unaided. Record misunderstood rules and repeated interruptions. Trim automatic dialogue first. |

## Narrative regression matrix

Use these cases as the corresponding features arrive. Advanced assessments and other games are future checks.

| Fixture | Expected | Forbidden |
|---|---|---|
| Only legal card completes a moon shot | Special result | Standout decision based solely on the result |
| Cribbage player at 119 plays the only card that scores two immediately | Exact immediate-win assessment after checking every alternative | Claim other lines eventually lose |
| Strong estimated choice followed by unlucky draw | Retain original assessment with its uncertainty | Retroactive blunder label |
| Lucky starter changes the leader | Lead change if confirmed at scoring | Skill credit for drawing the starter |
| Gin undercut leaves same leader | Undercut | Lead change |
| Hearts fixture in event spec | One combined reaction to two facts | Duplicate relationship rewards |
| Private discard exposes a future threat | Private feedback where authorized | Public voice line, portrait change or sound that gives it away |
| Restart during speech | Initial fixture and fresh cue ledger | Stale callback advances a seat |
| Enter a tie then take a narrow lead | Tie, then lead if applicable | Major reversal from a zero-margin endpoint |

Record ruleset, seed, ordered actions, agent versions, observations and expected outputs in private test fixtures. Minimize failing histories into regression cases. Never put hidden test diagnostics into live dialogue payloads.
