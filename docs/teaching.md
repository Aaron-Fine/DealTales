# Teaching profiles and game boundaries

Created 2026-12-17 · Revised 2026-12-19 · Draft 0.3

A player’s strategic knowledge, memory, calculation budget, risk preference and teaching style vary independently. Start with named presets and explicit capabilities. Add numeric sliders only when their behavioral effects are measurable.

| Game | Simple teacher | Experienced teacher | Specialist capability |
|---|---|---|---|
| Hearts | Duck a trick already led high | Preserve low cards and plan a void | Infer missing suits from observed failures to follow |
| Cassino | Find a matching capture | Combine disjoint groups and preserve builds | Track outstanding capture values and sweep exposure |
| Cribbage | Keep pairs and fifteens | Account for crib ownership and pegging | Enumerate cuts and account for distance to 121 |
| Gin Rummy | Reduce current deadwood | Keep flexible runs and sets | Weigh opponent pickups and undercut risk |

## First lesson • One trick, four perspectives

Start mid-hand with hearts already broken, William leading and four cards per seat. This is a partial fixture. Score only this trick. Seat order is clockwise as listed.

| Seat | Hand | Decision and reason |
|---|---|---|
| William | J♣ 4♦ 7♦ K♥ | Lead a non-penalty singleton to create a void. Only J♣ qualifies. K♥ costs a point and there are two diamonds. |
| Emily | 3♣ 9♣ 8♦ 5♥ | Play the highest club below the winning jack, preserving the three. |
| Learner | 5♣ K♣ 4♠ 8♥ | Choose either club. |
| James | Q♠ A♦ 6♦ 2♥ | Void in clubs. Prefer discarding Q♠ when another seat will take it. |

Only the acting seat's hand and public state inform selection. The characters teach through their own actions. Face-up observations can explain the cost of a tactic without changing it.

0. **Table** — “In Hearts, points are bad. Every heart you take costs 1 and the queen of spades costs 13. Lowest score wins, so try not to win a trick that holds them.” Highlight every penalty card the audience may see, here K♥, 5♥, 8♥, 2♥ and Q♠, until the learner advances. The two costs come from the ruleset in play. Nobody has played yet. The table keeps a one-line reminder in view for the rest of the lesson: “Lowest score wins. Hearts cost 1, the queen of spades costs 13.”
1. **William** — “I’d normally lead my last club so I could throw a heart away next time clubs come around.” Highlight J♣. In open play only, he adds “But look at James. He has no clubs, and he is holding the queen of spades. Let’s see who takes it.” Keep J♣ marked and highlight James’s Q♠. Use the second line only after checking both claims against the whole table. James is void in clubs, and James holds Q♠. If either fails, omit the line and the highlight.
2. **Emily** — “Both clubs lose to the jack. I’ll keep the three for later.” Keep the led J♣ marked alongside 3♣ and 9♣ until the learner advances, then play 9♣.
3. **Table** — “Clubs were led. You still have clubs, so you must play one.” Highlight 5♣ and K♣. Repeat the explanation if the learner tries 4♠ or 8♥. An illegal attempt never forfeits the turn.
4. **James** — “No clubs here. I can discard any card, and I want to get rid of the queen.” Highlight the queen, then commit it.
5. **Resolution** — Identify the winning club and show the queen’s 13 penalty points. State that points count against whoever takes them. This is the scoring rule and passes no judgment on the learner’s choice. With 5♣, William takes them and says “There goes my jack, and I get the queen with it.” With K♣, the learner takes them and William says “Your king beat my jack, so the queen landed with you.”

Restart the whole scene to compare choices. The objective is a concept explained once. After the learner has advanced past it, a restart in the same session opens on William and the reminder stays in view. A new session, such as a host starting the lesson again, states it again. For the optional concealed run, hide opponents from the start and omit private commentary. Keep public rules and scoring feedback.

## How the lesson runs

Use one read-only Godot scenario resource, `hearts.last_club`, for the table and the headless tests. Store the stable ID, four ordered hands, leader, broken-hearts flag, concept IDs and a typed [HeartsRuleset](rules.md) reference. Start each run from a fresh copy. Expected plays and scores belong in test assertions. Keep the resource free of scripted moves.

The rules evaluator explains every held card. The strategy considers only allowed cards. The first applicable rule supplies both the move and the reason ID. Check for a forced play first, then the seat’s tactic, then fall back to the lowest legal card with a stable suit order for ties.

| Seat | Tactic | Reason ID |
|---|---|---|
| William | On lead, shed a non-penalty singleton. | `create_void` |
| Emily | When following with two or more cards that lose to the current winner, play the highest of them and keep the lower ones. With fewer than two there is no low card left to preserve, so the tactic does not apply and the fallback chooses. | `preserve_low` |
| James | When void, discard the queen if legal and it cannot win. | `discard_queen` |

Keep exposed-hand remarks separate from the ordinary reasons. Verify the entire table observation before using William’s remark about James. It makes two claims, that James is void in clubs and that he holds Q♠. If either fails, omit it. The remark never changes William’s lead. James can choose another legal discard. The queen is his preference.

## Scaling to a full hand

Use authored reason templates and card references. Explain new concepts once, repeat violations on demand through play, and reserve repeated dialogue for meaningful changes. Keep a set of introduced concepts per session. The first lesson already does this for `hearts.objective`, which its fixture lists among its concept IDs. No free-form questions, reveal switch or generated dialogue. The tactical specialists below are future examples.

## Four small fixtures

- **Hearts.** Clubs led, J♣ currently high, last seat holds 3♣ and 9♣. Both lose this trick. A teacher can justify preserving the three. An evaluator looking only at the winner must report a tie.
- **Cassino.** Play 8♥ onto 8♠, 3♥, 5♦ and 2♣. Under the chosen additive-capture rule, take the eight and the three-plus-five together. The two remains. Reject double use of any card.
- **Cribbage.** For a two-player six-card deal, evaluate 15 keeps over 46 possible starters each. Report exact hand scores under the uniform unknown-cut assumption. Label crib contributions as estimates unless the discard policy is specified and enumerated. Pegging and match position are separate objectives.
- **Gin Rummy.** With 4♥ 5♥ 6♥ 6♣ 6♦, display the competing run and set. Do not assign the 6♥ twice. A future draw can change the preferred arrangement.

The simple teacher can omit advanced considerations. Every teacher must obey rules, qualify uncertain claims and distinguish personal preferences from deductions.
