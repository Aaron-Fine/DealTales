# Narrative events for writers and implementers

Created 2026-12-17 · Revised 2026-12-20 · Draft 0.4

## First delivery

Emit one factual `queen_taken` cue after trick settlement with the recipient, penalty and stable trick ID. The host chooses a reaction from the recipient. In v0.1 the host example proves this by branching its closing line on the cue. In the MVP add hearts broken, moon shot and lead change. The wider catalog below describes future options. Skill grading, simulation and counterfactual review are outside the POC and MVP.

## As built • v0.3

`NarrativeCue` carries the host contract and `to_data()` gives it as plain data with `skill_credit` always null. Every Hearts cue is read from public facts, so every cue is public and none exists that would tell of a hidden card.

| Cue | Raised when | Released | ID |
|---|---|---|---|
| `queen_taken` | A settled trick holds the queen of spades | After the trick | `<hand>/trick<n>/queen_taken` |
| `hearts_broken` | The play that first allows a heart to be led. Not raised where a heart may always be led. | After the play | `<hand>/trick<n>/hearts_broken` |
| `moon_shot` | A seat took every penalty card. The special result. | After the score | `<hand>/settle/moon_shot/<seat>` |
| `lead_change` | A different seat leads alone than the last that did | After the score | `<hand>/settle/lead_change/<seat>` |
| `tie` | The seats sharing the lead are not those that shared it before the hand | After the score | `<hand>/settle/tie` |
| `major_reversal` | The new sole leader trailed before the hand and its margin moved by the threshold or more | After the score | `<hand>/settle/major_reversal/<seat>` |
| `comeback_win` | The match is over, one seat won, and it once trailed by the threshold or more | After the score | `<hand>/settle/comeback_win/<seat>` |

`ScoreCues.resolve` follows the calibration below: progress is the negative score, margin is against the best other seat, the last sole leader is kept through ties, and a tie at either end is no reversal. Three choices are this implementation's own. A `major_reversal` replaces the `lead_change` it implies. The first sole leader of a match is a `lead_change`. The hand that ends the match raises no `lead_change` and no `tie`, since the match result names the winners. Both thresholds are `CueThresholds` on the setup and are zero, which is off, until someone sets them from real matches.

`HandSession.cues_released(beat: CueBeat)` hands the host the cues due at a moment as one beat. `beat.headline` is the weightiest: a comeback win, then a major reversal, then a moon shot, then the routine kinds. `beat.fresh` holds the cues whose ID the match has not handed out before. A cue raised again under the same ID, after a restart of the hand or a resume, is in `beat.cues` and not in `beat.fresh`, so a reward tied to `fresh` is granted once. The ledger is `HandBoundary.consumed_cue_ids`.

At `RULES` and `FULL` the session also says one line for the score cues of a hand, keyed by the headline. A beat of only routine news is said at `FULL` alone. `standout_play` and `missed_opportunity` are not built.

`tests/play/narrative_cue_test.gd` holds the worked fixture and the Hearts rows of the regression matrix. It also rebuilds every cue of concealed matches from the plays animated and the scores displayed.

## Two questions, two clocks

**Was that a strong decision?** Freeze what the player could know before the move. Compare legal alternatives on the same objective. Publish the assessment only after commitment and when its evidence is safe to disclose.

**Did the game turn around?** Compare the actual position before and after a resolved scoring unit. A reversal can result from luck, a mistake, a sequence of plays or a special rule. Do not assign causal credit automatically.

| Cue | Trigger | Safe line when public |
|---|---|---|
| standout_play | A meaningful alternative was clearly worse on a named objective | “You found the one play that wins right now.” Only use this line with exhaustive proof. |
| lead_change | A different player owns the outright lead | “You’re ahead.” |
| major_reversal | A former trailer takes the lead and meets the configured swing threshold | “I was sixteen ahead. Now I’m ten behind.” |
| comeback_win | A winner previously trailed by the configured deficit | “You came all the way back.” |
| missed_opportunity | A clearly superior option was available at the time | Reserve for requested review. |
| special_result | A rules event such as a moon shot, sweep, undercut or double run occurs | Describe the actual event using the active ruleset. |

## Calibration

Start with exact tactical evidence. Require at least two legal choices, a complete comparison for claims of uniqueness, and a meaningful difference. An exact immediate win against alternatives that cannot win this turn qualifies. A forced winning play gets an outcome cue only. A teacher’s preference can support character praise without certifying objective excellence.

Later simulation may compare alternatives on paired samples of plausible deals. Record sample count, model, objective, uncertainty and coverage. Suppress strong claims when the gap is uncertain or actions were pruned. Never promote hindsight or face-up analysis into ordinary skill credit.

For scores use progress = score in higher-wins games and progress = negative score in Hearts. A seat’s margin equals its progress minus the best opposing progress, grouping teams where applicable. A reversal requires a strictly negative starting margin and strictly positive ending margin. Retain the last sole leader across ties for ordinary lead-change narration. Emit a tie separately. Treat a tie in either endpoint as insufficient for this reversal formula.

Resolve Hearts after complete hand scoring including moon adjustments, Cassino after a scored deal, Cribbage after a scoring play or separately counted hand/crib, and Gin after all bonuses. Stop at game end. Never narrate intermediate scoring animations as distinct reversals.

## Worked Hearts fixture

With conventional add-26 moon scoring, scores A/B/C/D start at 58/42/64/70. A takes every penalty card. Scores become 58/68/90/96. A’s margin moves from −16 to +10, a swing of 26. For this fixture only, use a major threshold of 20. Emit a moon shot and major reversal. The hand result alone says nothing about the quality of the final card.

```json
{
  "version": 1,
  "id": "match7/main/hand4/settle/major_reversal/A",
  "kind": "major_reversal",
  "subject": "A",
  "audience": "public",
  "release": "after_score_display",
  "evidence": "resolved_score",
  "margin_before": -16,
  "margin_after": 10,
  "swing": 26,
  "unit": "points",
  "related": ["moon_shot"],
  "skill_credit": null
}
```

Set thresholds per game and scoring variant after reviewing a corpus of actual matches. Raw scores across games are incomparable. A Gin undercut can happen without a lead change. A Cassino sweep may merit a reaction long before the end-of-deal score is known.

## Host contract

Deliver a list of filtered cues with stable IDs, speaker eligibility, evidence references and release timing. Never expose a private cue’s existence to unauthorized listeners. Recheck delayed claims at reveal. The host chooses dialogue, facial expression, audio and rewards. Group related cues into one beat. Prefer a match result over a reversal over a routine tactic. Make minor commentary optional.

The consumed cue ledger travels in the hand-boundary snapshot the host stores at MVP. Reloading after a reward must not grant it twice. The POC has no lasting rewards. Restart clears the scene and cancels stale callbacks.
