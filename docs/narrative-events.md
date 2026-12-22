# Narrative events for writers and implementers

Created 2026-12-17 · Revised 2026-12-20 · Draft 0.5

## First delivery

Emit one factual `queen_taken` cue after trick settlement with the recipient, penalty and stable trick ID. The host chooses a reaction from the recipient. In v0.1 the host example proves this by branching its closing line on the cue. In the MVP add hearts broken, moon shot and lead change. The wider catalog below describes future options. Simulation and counterfactual review are outside the POC and MVP. The one skill judgment built is the exact [standout judge](#the-standout-judge--v03) below.

## As built • v0.3

`NarrativeCue` carries the host contract and `to_data()` gives it as plain data. `skill_credit` is null for every cue but `standout_play`. The seven score and outcome cues are read from public facts, so each is public and none tells of a hidden card. `standout_play` is read from the learner's own view and is described under [the standout judge](#the-standout-judge--v03).

| Cue | Raised when | Released | ID |
|---|---|---|---|
| `queen_taken` | A settled trick holds the queen of spades | After the trick | `<hand>/trick<n>/queen_taken` |
| `hearts_broken` | The play that first allows a heart to be led. Not raised where a heart may always be led. | After the play | `<hand>/trick<n>/hearts_broken` |
| `moon_shot` | A seat took every penalty card. The special result. | After the score | `<hand>/settle/moon_shot/<seat>` |
| `lead_change` | A different seat leads alone than the last that did | After the score | `<hand>/settle/lead_change/<seat>` |
| `tie` | The seats sharing the lead are not those that shared it before the hand | After the score | `<hand>/settle/tie` |
| `major_reversal` | The new sole leader trailed before the hand and its margin moved by the threshold or more | After the score | `<hand>/settle/major_reversal/<seat>` |
| `comeback_win` | The match is over, one seat won, and it once trailed by the threshold or more | After the score | `<hand>/settle/comeback_win/<seat>` |
| `standout_play` | The learner's card was certainly better than another legal card on a named objective, by the threshold or more | After the trick | `<hand>/trick<n>/standout_play` |

`ScoreCues.resolve` follows the calibration below: progress is the negative score, margin is against the best other seat, the last sole leader is kept through ties, and a tie at either end is no reversal. A tie at either end means the seat itself shared the lead before the hand or shares it after. A seat that was strictly behind two seats tied for the lead did trail, so it can reverse: from totals of 10, 10, 20 and 30, the third seat's moon is a reversal at a threshold of 20. Three choices are this implementation's own. A `major_reversal` replaces the `lead_change` it implies. The first sole leader of a match is a `lead_change`. The hand that ends the match raises no `lead_change` and no `tie`, since the match result names the winners. Both thresholds are `CueThresholds` on the setup and are zero, which is off, until someone sets them from real matches. The third threshold, `standout_points`, is 3 by default.

`HandSession.cues_released(beat: CueBeat)` hands the host the cues due at a moment as one beat. `beat.headline` is the weightiest: a comeback win, then a major reversal, then a moon shot or a standout play, then the routine kinds. A standout shares its trick's beat with a `queen_taken` on the same trick, leads it and names the queen's cue as related. `beat.fresh` holds the cues whose ID the match has not handed out before. A cue raised again under the same ID, after a restart of the hand or a resume, is in `beat.cues` and not in `beat.fresh`, so a reward tied to `fresh` is granted once. The ledger is `HandBoundary.consumed_cue_ids`. A cue joins it when its beat is handed to the host, not when the game raises it. A hand restarted, or a snapshot taken, between the two (while the first heart's play animates, before the queen's beat reaches the host, between the last trick and the score) still has the cue fresh at its next raising. `HeartsRunner` hands its beats out at the same three moments, so its snapshots hold the same ledger.

At full commentary the host gets the after-trick beat before the sweep so a praise line can keep the four cards in view. During skip and at lower levels the host gets that beat after collection. A beat is released once. A public remark uses no cue ID, earns no reward and adds nothing to the ledger. A cue line takes priority over a remark at the same settlement.

At `RULES` and `FULL` the session also says one line for the score cues of a hand, keyed by the headline. A beat of only routine news is said at `FULL` alone. `missed_opportunity` is not built.

### The standout judge • v0.3

`StandoutJudge.judge(observation, chosen, rules, threshold)` answers the first question below for one play and returns a `StandoutVerdict`. It is side-effect free. Its whole input is the acting seat's `SeatObservation` before the play: its hand, the open trick, the legal cards of the shared rule evaluation and the public course of the hand. Nothing is simulated or sampled, no other hand is read, and nothing that happened after the play is read. A lucky result is judged exactly like an unlucky one.

One objective is judged, penalty points in the current trick. A verdict needs two legal cards, a chosen card that certainly cannot win the trick, and an alternative whose outcome was certainly worse by the threshold or more.

| Case | Objective | The chosen card | The alternative it is compared with | Points counted |
|---|---|---|---|---|
| `duck_under` | `trick_points_avoided` | Follows suit below the winning card on a trick that already holds points | A legal card that certainly takes the trick: the seat plays last, or every higher card of the suit has been played or is in its own hand | The points already on the table |
| `discard_penalty` | `penalty_points_shed` | A discard worth points. No legal card is worth more. At the default threshold that is the queen of spades. | A legal card that certainly sheds fewer: one worth nothing, one worth less that cannot win, or a certain winner | The difference in points shed |
| `under_higher` | `penalty_points_shed` | A card worth points followed under a higher card already winning. Under the standard values that is the queen of spades under the king or ace. | As above | As above |

What is never a standout, each with a typed reason on the verdict:

- **Forced.** One legal card. `forced`.
- **A lead.** Nothing on the table is certain yet. `on_lead`.
- **A card that may win.** A card above the current winner can still take the trick. `risks_trick`.
- **Equal outcomes.** No legal card was certainly worse. `no_worse_choice`.
- **An uncertain alternative.** The only worse card is one that beats the current winner with seats still to play and a higher card unaccounted for. `uncertain`. In a hand begun mid-way cards cannot be counted, so only the last seat to play has a certain winner.
- **Below the threshold.** `below_threshold`. Point values come from the rules in play, so a queen worth 0 is never shed for credit and never counts on the table.
- **A moon still possible.** While one seat could take every penalty card, taking points is not plainly bad and giving them away is not plainly good. The judge compares the chosen card only with a legal card for which a moon is out of reach whichever of the two is played, and declines when no such card reaches the threshold. A moon is out of reach when the rules score none, when two seats already hold penalty cards, or when one seat does and the trick, with the card in question played, certainly holds a penalty card and certainly goes to another seat. The trick certainly holds one when one lies on the table or the card itself is one. The seats still to play are never counted on to add one, so the queen of spades discarded on a trick with no penalty card is not compared with a plain card: with the plain card the one holder would stay alone. The holder certainly does not take the trick when it has played and its card is not the one winning, or when it is still to play and every card above the winning one has been played or is in the learner's hand. The learner need not play last. `moon_open`.
- **The first-trick bar.** Where the rules bar penalty cards on the first trick, a barred card is not a legal alternative, and a seat left with one legal card is forced.
- **Points the alternative would add itself.** Keeping the queen of spades off a trick the seat would win is not counted. Only points already on the table are avoided.

Two things the judge does not claim. It does not say the card was the only good one: another legal card may have done as well. It does not say the play was best for the hand or the match, only for the points of this trick.

`HeartsGame` judges the learner's plays only, in the session and in the headless runner alike. A bot's play raises no `standout_play`. The cue is released after the trick settles, which is after commitment. It goes through the ledger like every cue, so a hand restarted or a match resumed tells it again without it being fresh.

`skill_credit` for a standout:

```json
{
  "basis": "exact",
  "objective": "penalty_points_shed",
  "case": "discard_penalty",
  "points": 13,
  "threshold": 3,
  "chosen": "QS",
  "compared_count": 4,
  "compared_with": ["KC", "7D", "JD", "AS"]
}
```

`basis` is always `exact`, the only kind of evidence built. The cards compared with are still in the learner's hand. With every hand face up the cue's audience is `public` and they are listed. With hands concealed the audience is `learner`, `compared_with` is empty and only the count is given, so the plain data names no unplayed card. `cards` holds the chosen card and the card that was winning, both already played face up. A host must not show a `learner` cue to anyone who may not see the learner's hand. The typed `NarrativeCue.verdict` holds the full evidence for the host and for a later review screen. `NarrativeCue.for_audience()` gives the cue with a verdict that names no held card, and that is what a praise line carries with hands concealed.

A verdict is closed when the judge returns it and a cue when the game records it. A closed one ignores every write and hands its lists out as copies, so a handler of `cues_released` cannot change the skill credit on record, the praise that follows or a fingerprint.

At `FULL` the planner asks one bot for a praise line when the beat holds a fresh standout. See [teaching](teaching.md#praise-as-built--v03).

`tests/teaching/standout_judge_test.gd` holds a fixture for each case and each refusal, and `tests/teaching/standout_moon_test.gd` the positions of the moon guard. `tests/strategy/hidden_information_test.gd` swaps hidden cards among the other seats and requires the same verdict on every legal card. The random runs compare the judge with `StandoutOracle` at every play of every seat. The oracle shares none of the judge's reasoning: it plays the trick out in every way the seats still to play could end it, each putting down any card the seat has not seen or a card that changes nothing, and calls a fact certain when it holds in every ending. Its test for the moon is the definition: in every ending, with either compared card, two seats or more hold a penalty card once the trick is taken. Both take a seat still to play to be free to play a card that neither wins nor costs. In a rare endgame it holds none, and a play that could have been credited is declined.

`tests/play/narrative_cue_test.gd` holds the worked fixture and the Hearts rows of the regression matrix. It also rebuilds every cue of concealed matches from the plays animated, the scores displayed and, for a standout, the learner's own cards as the table showed them.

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
