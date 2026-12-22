# Hearts Complete Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development. Astra (Codex) implements, one task at a time, the controller commits, and a separate reviewer gates each task.

**Goal:** Hearts that a newcomer wants a second hand of, in open and hidden play, with teachers whose tactics are sound and proven.

**Architecture:** Keep the headless add-on, the two ports and the example adapters. Correct the existing teachers, add a fourth profile as ordered rules, and add public remarks and an after-hand review as typed data the example project draws.

**Tech Stack:** Godot 4.7.2, typed GDScript, GdUnit4, Python 3 standard library for tools.

**Spec:** [design](../specs/2026-12-22-beyond-mvp-design.md), with the panel's rulings in it.

## Global Constraints

- The whole unit run (`just test`) finishes in under 5 minutes. At each milestone about the worst 20% of tests go, judged on redundancy, runtime and brittleness.
- Nothing under `addons/dealtales/` references a plug-in. Typed GDScript throughout. Project warnings are never weakened.
- A bot decides from its `SeatObservation` alone. Legality comes from the one evaluation. A voiced reason is true of the position.
- During a hand with hands concealed, the text, speaker, timing, highlights and existence of every line depend on public history and the learner's own cards alone.
- An audience is given a hand's public ID, never a deal's private ID.
- The casual profile keeps its plays: it is pinned by `tests/fixtures/v02_port_trace.json`.
- Policies are toggleable: a tactic reads values and policies from the ruleset, never a literal 13 or 26.

## Review Focus

- A ruleset with changed point values, or moon scoring that subtracts: tactics keyed to 13 or 26 go wrong. Expect them to read the snapshot.
- Restart during a remark, a review or a sweep: no stale line, highlight or card may survive.
- A match resumed at a hand boundary: totals, target and hand number must reach the score-aware rules.
- Keyboard-only play through every new panel, Esc always leading back, focus never lost.
- A replayed deal after a review: no praise or standout cue may be earned from foreknowledge.

### Task 1: Parallel tests, runs and a mutation probe
`just test` in shards with a merged, complete report. `just screenshot` and `just export-play` runs side by side. `just probe-tests` applies deliberate breaks in a disposable copy.

### Task 2: First prune
Delete about 20% of the tests (737 now, so 130 to 160). The probe's caught set may not shrink. Keep the later, more detailed test over the earlier duplicate. Record what went and why in the report, not in the repo.

### Task 3: Arena and corrected teachers
- `just compare-strategies A B`: seeded duplicate deals over all pass directions, A in each seat in turn against three B, paired with B in that seat. Print mean points a hand with a 95% interval clustered by deal, moon attempts, successes and concessions. Sharded. Outside `verify`.
- Corrections, for positional and card-tracking only:
  1. Hearts below ten rank by their rank when passing. Low hearts are kept.
  2. The queen is guarded by three or more spades *below* her. Then she stays. No spade below her is ever passed.
  3. First trick, when penalty cards are barred from it: follow with the highest club.
  4. Last to play, forced to win, points on the table: win with the highest card other than the queen of spades.
  5. No singleton ace or king of spades is led while the queen is out.
  6. Emptying a suit by discard needs a card of rank ten or more.
  7. Taking a free trick after trick eight needs an exit: a remaining card with a higher one of its suit outstanding.
  8. A seat remembers the cards it passed and to whom, while they are unplayed.
- Each correction has a fixture. Together they must score better than today's profiles in the arena, interval excluding zero. A correction that hurts is dropped and reported.

### Task 4: The table reads well
1. The active seat is the acting seat whenever a bot's line is shown.
2. Status shows "Trick 7 of 13" once the pass is done, and the suit led while a trick is open.
3. The card now winning the trick is marked, not by colour alone.
4. "Taken 5" replaces "Hand 5". The total is shown only in a match of several hands. "1 card" is singular.
5. The pass button is disabled and reads "2 of 3 chosen" until complete.
6. The first pass gives advice at the full level: high spades and high cards are the usual passes, low cards are worth keeping. The rotation is one clause, only in a match.
7. A bot's pass line matches the moment it is said, in tense and in whose cards are raised.
8. The settled trick stays visible through praise, and the factual sentence is shown under the praise.
9. The score panel says "Hand over" for one hand, gives the learner's place and where their points came from, and marks the learner's row apart from the winner's.
10. Normal speed leaves about 0.45 s between bot cards and 1.5 s on a settled trick. Fast stays brisk.
11. The teaching trick comes first in the menu as "Learn Hearts in one trick". Its replay button names the other club.
12. The speaker's seat is lit while they speak.

### Task 5: Hidden hands come alive
`PublicRemarks`: at most three remarks a hand at the full level, after a card or trick has landed, said by a character, not blocking play. Occasions: a void newly shown, the queen still out after two spade tricks, one seat holding every penalty so far, the queen landing. Built from public history only and never from a `PlayDecision`. Swapping undisclosed cards leaves the whole port trace identical.

### Task 6: Review the hand
After scoring, "Review the hand" opens from the score panel, in both modes. It starts at the learner's costliest trick and steps through all thirteen with every hand shown as it then was, the card each seat played and each bot's recorded reason. It calls no play best. Nothing from it reaches the boundary, the cues or later lines. A replay of a reviewed deal earns no praise. N02 is amended: hidden hands may be shown after the hand is scored, only when the learner asks.

### Task 7: The strategist, defence and score
`SeatObservation` gains the match totals, the target and the policies the rules need, all in `fingerprint()`. A fourth profile, `STRATEGIST`, extends the tracker with: never complete another seat's moon, keep a heart stopper, pay to stop, win a side suit early, read the score, do not end the match while behind. Conditions and thresholds as in the spec. Every reason gets a catalogue entry, a true sentence and authored lines.

### Task 8: The strategist shoots
Judge the hand before and after the pass, pass for it, win on purpose, abandon once another seat takes a penalty card. Attempts succeed at least half the time in the arena, and the profile beats the tracker with the interval excluding zero. Each tactic is also removed in turn, and one that does not help is dropped or explained.

### Task 9: Hearts closed
The strategist in the settings and the teaching table. Docs, content bill, requirements, version 0.4.0, baselines recaptured, export played, second prune.
