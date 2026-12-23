# Teaching profiles and game boundaries

Created 2026-12-17 · Revised 2026-12-22 · Draft 0.6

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

## Profiles as built • v0.3

Four named profiles are built from ordered rules over the seat's own observation. The first rule that applies supplies the card and the reason. Every profile checks for a forced play first and ends on the lowest legal card. `StrategyProfile.strategy(kind)` returns one and `ProfileAssignment` seats them.

| Profile | Rules in order, after the forced play | Pass |
|---|---|---|
| Casual | Discard the queen when void. Discard the highest heart when void. Discard the highest card when void. Duck under the winning card. Last to play with no points on the table, take the trick. Keep the queen back. | The three most dangerous cards: `pass_danger`. |
| Positional | When void, discard the queen, a singleton ten or higher, hearts, then high cards. Unload the queen under a higher spade. On the restricted first trick follow clubs high. Last to play, spend the highest non-queen winner if points are unavoidable. Take a free trick high through trick eight, then only with an exit. Preserve low cards and duck. Lead a singleton or shorten a side suit. Keep the queen back. Avoid leading a lone A♠ or K♠ while the queen is out and worth points if another lead is legal. Retry the normal lead rules without that spade. | Pass Q♠, K♠ and A♠ first with three spades or fewer, highest first. With four or more spades, keep those high cards. When keeping the queen, keep the lower spades too. Empty the shorter side suit when it fits. Rank hearts below ten like ordinary cards. |
| Card-tracking | As positional without the short-suit lead. Discard A♠ or K♠ ahead of other singletons while the queen is out. Lead low spades to flush her, lead a certain loser or avoid a shown void. | Count spades below the queen. Keep those low spades and protect the high ones with at least three lower cards. Otherwise pass the exposed high spades first. Handle other suits as positional does. |
| Strategist | Shoot when the hand and score allow. Otherwise withhold the last penalty, pay to interrupt a moon or keep a heart stopper. Fall through to card-tracking. | Pass low cards for a possible moon when close enough. Otherwise use card-tracking. |

### Strategist decisions

The profile key is `strategist`, stored as 4. The example lineup stays the same. The seat sees the totals before this hand and either the target or the number of hands left including this one. Opening restrictions, penalty values and moon policy come from the snapshot. These inputs travel in the observation fingerprint. [PenaltyLedger](../addons/dealtales/strategy/penalty_ledger.gd) assigns settled penalty cards to trick winners. Open penalties are off the outstanding count but have no owner yet. Only complete histories support a moon alert. Defend against both forms of moon scoring in matches. Skip defence for a zero-value hand or a subtractive moon with a single hand and no prior scores.

[MoonPlan](../addons/dealtales/strategy/moon_plan.gd) counts a loser for each of the highest three cards held in a suit with a higher card missing. A K x has one loser and A Q J has two. The original holding must have six or more cards headed by A K or seven or more headed by A Q J. Require A♥, at most one heart loser and at most one loser across the other suits. Q♠ needs A♠, K♠ or three lower spades. Without Q♠ require both A♠ and K♠.

Allow one extra side loser when trailing the lowest total by at least 20. Project a successful moon using the active hand value and scoring policy. Refuse a worthless moon or one that ends the match without a share of the win. Subtracting from the shooter can keep a target match alive where adding to everyone else would end it.

Before passing require the same controls and length, six or more aces and kings combined, and at most one extra loser beyond the current limits. Offer cards below the jack, preferring side suits with losers and preserving the long suit. Check that some distribution of incoming suits could repair the hand using the highest missing ranks. A `try_moon` pass makes no promise about what comes back.

After forced plays, apply these rules in order before any tracker choice.

* **Shoot.** Rebuild the post-exchange hand from held cards and this seat’s settled plays. With the conditions met, follow high to win, or discard a low non-penalty when unable to win and legally able to spare the penalties. Cash sure side winners, long suit first, then lead hearts from the top. Explain the aim with `keep_control`. Once another seat captures a penalty, choose the ordinary defence or tracker card immediately. Explain the change with `abandon_moon` if the next play offers a choice. All three reasons use the open table’s full commentary gate.

* **Block a moon.** Keep the last penalty if playing it must give every penalty to one opponent. This includes following under K♠ or A♠ with Q♠ as well as discarding off suit. The winner is certain when playing last or when no higher card of the led suit remains in other hands.
* **Pay to stop.** One opponent has all penalties so far, including Q♠ and five hearts or at least eight hearts. That opponent must still be winning or able to overtake. Play over the current winner for at most one sixth of the hand value (four points by default), counting the chosen card. Take the queen only from ten captured hearts, even if that exceeds the usual cap. Never risk the entire hand value. Later seats can still overtake or add points.
* **Keep a stopper.** From Q♠ and three hearts or six hearts with one opponent, preserve the last heart with at least as many lower hearts held as higher hearts outstanding. Discard a legal non-heart when possible. If the collector has already lost the trick or someone else is certain to win, let the tracker shed penalties.

The [arena results](verification.md#strategist-trials) explain which preferences survived.

### Shared teacher rules

The [arena](tooling.md#comparing-hearts-strategies) favoured different tests for deciding whether to keep the queen. Both teachers now preserve her lower spades when she stays. For example, with 9♠ J♠ Q♠ A♠, positional counts four spades and keeps the queen. The tracker counts only two guards and passes the ace and queen. A required pass takes precedence over keeping spades. With all ten lower spades and the queen, only two other cards exist, so the tracker gives up the jack to keep the queen.

An exit is a remaining card with a higher card of its suit in another hand.

`CardMemory` uses the seat's hand, settled and open plays. Counts require complete history. The [arena](tooling.md#comparing-hearts-strategies) tested using the recipient of a passed queen. Neither profile showed a clear gain, so the teachers do not track the recipient.

A decision carries the card, the reason and the supporting cards, for plays and for passes. A reason never grants permission: the profile chooses among the allowed cards of the shared evaluation. A seat with one legal card reports `forced_play` and nothing else.

`HandSetup.profiles` seats the profiles. The default is `ProfileAssignment.all_casual()`, the v0.2 bots, so existing matches play as before. `ProfileAssignment.teaching()` gives William the positional profile, Emily the card-tracking one and James and the learner's stand-in the casual one. The assignment travels in the hand-boundary snapshot.

Selected positions from `tests/strategy/strategy_profile_test.gd` illustrate the choices and reasons.

| Position | Casual | Positional | Card-tracking |
|---|---|---|---|
| On lead after the queen is gone | 3♠ `lowest_legal` | 7♦ `create_void` | 5♥ `safe_low_lead` |
| On lead with the queen unplayed | 3♣ `lowest_legal` | 6♦ `shorten_suit` | 4♠ `flush_queen` |
| Void in the suit led | 9♥ `discard_heart` | K♦ `create_void` | A♠ `shed_high_spade` |
| Last to play, no points on the table | 8♣ `duck_under` | K♣ `take_safe_trick` | K♣ `take_safe_trick` |
| Following 2♣ with 3♣ K♣ under the standard opening restriction | 3♣ `lowest_legal` | K♣ `opening_club` | K♣ `opening_club` |
| Last with J♠ Q♠ A♠ after 5♠ 9♥ 10♠ | J♠ `keep_queen` | A♠ `costly_win` | A♠ `costly_win` |
| On lead with 6♦ 8♦ A♠ and the queen out | 6♦ `lowest_legal` | 6♦ `shorten_suit` | 6♦ `avoid_high_spade` |
| Void in clubs with 6♦ 4♥ 9♥ | 9♥ `discard_heart` | 9♥ `discard_heart` | 9♥ `discard_heart` |
| Trick nine with J♦ A♦ and no exit, K♦ winning | J♦ `duck_under` | J♦ `duck_under` | J♦ `duck_under` |

## The teaching planner as built • v0.3

`ReasonCatalogue` gives every rule reason and every strategy reason one entry: a stable key, the concept it teaches, how readily it is voiced and what its claims rest on (a rule, an observation, a deduction or a preference). `HeartsReasonText` words each from typed evidence, so the table teaches with no authored line. The [content bill](content-bill.md) counts the lines an author could replace.

`TeachingPlanner` is side-effect free. After an action is chosen or committed it returns the lines that may be said. `HandSession` delivers them with the lesson's discipline: raise the evidence, present the line, wait for the learner, then go on. A bot's reason comes after its card is chosen and before it is played, so it cannot change the choice.

- **Level.** The learner chooses `Commentary.Level`: `OFF`, `RULES` or `FULL`. `OFF` is the default and makes exactly the port calls of v0.2, step IDs included. `tests/play/v02_trace_test.gd` holds today's calls against `tests/fixtures/v02_port_trace.json`, a record written from the v0.2 code by `tools/record_port_trace.gd`, for single hands and a three-hand match. The same record pins the casual profile's passes and plays. `RULES` adds the table's explanations and the weightier score cues. `FULL` adds public remarks, praise, the bots’ visible reasons and the routine score cues. `set_commentary` changes it at any moment: the line on screen still waits for its advance, and a line planned behind it is said only if the new level would have planned it. It never changes legality, a decision, a score, a cue or the rules reference.
- **Once per concept.** The session keeps the set of introduced concepts. A table explanation is planned only while its concept is new: the objective, passing, the opening lead, discarding when void, breaking hearts, who wins a trick and what points cost. A concept counts as introduced when the learner advances past its line, or acts on the prompt that states it. The set travels in the snapshot.
- **Restrictions on demand.** A restriction is explained again only when the learner tries the card it bars. That is the refusal line of v0.2.
- **Repetition.** A forced play and the plain lowest card are never voiced. A routine reason is voiced only while its concept is new. A notable reason is voiced while its concept is new, and after that once per hand for the same seat, reason and subject, where the subject is the suit or the seat the reason is about. A new suit or a new seat is a meaningful change. A new hand clears what was said.
- **Visibility.** The example project’s menu and table call a concealed hand a normal hand with the hands face down, and an open one a hand with hands face up. With hands concealed no bot reason, no private evidence and no private highlight is planned at any level. A void is explained only after an off-suit card has shown it, and the one card raised is that card. With hands open a line raises only cards on the table or in the speaker's face-up hand.
- **Evidence.** `tests/teaching/claim_trace_test.gd` checks every claim of every decision against all four hands over 60 played hands, with checks that call no strategy rule.
- **The pass.** The first explanation names this hand’s direction. Only a multi-hand match with a changing direction adds the next three steps of the cycle, starting from the current hand number. Full commentary adds the same advice on every deal about passing high spades and other high cards and keeping low ones. Each prompt names its own direction. In a rotating match a hold hand gets a reminder once. A bot explains a pass after the exchange, in the past tense. The raised cards are now in the recipient’s hand.
- **Skip and speed.** `HandSession.skip_to_learner()` plans nothing until the learner must act and drops lines still queued. Nothing skipped counts as taught, so it comes at its next occasion. A line already on screen still waits. The score and the line about the hand that follows it are never skipped: once a hand is scored the request is ignored, since no turn is left in it to hurry to. Animation speed is the table's business and does not touch commentary.

In 1,600 sampled hands at `FULL` with the teaching assignment a bot voiced a reason about 6.8 times in a hand of 39 bot plays. The remaining plays had no voiced reason.

## Praise as built • v0.3

A character praises the learner only when the [standout judge](narrative-events.md#the-standout-judge--v03) has given a verdict. Nothing else earns praise: not a score, not a trick avoided by luck, not a forced card.

`TeachingPlanner.after_trick(context, beat)` is asked once a trick has settled and its cues are released. It returns one request when all of these hold, and none otherwise:

- The level is `FULL`. `OFF` and `RULES` say no praise. The cue is raised at every level.
- The beat holds a `standout_play` about the learner that is fresh. A hand played again or a match resumed does not praise the same play twice.
- The hand has not had its share. `PraiseVoices.per_hand` is 1 by default.
- The learner is not skipping ahead.

The line is a `LessonLine` of kind `PRAISE`:

| Field | Value |
|---|---|
| `key` | `praise_standout_<n>`, where n is the variation from 1. A presenter that looks up `<key>_<speaker>` finds `praise_standout_2_emily`. |
| `speaker` | William, Emily or James, in turn through the session. A bot with no variation is passed over. |
| `variant` | The same n as a number. A bot takes its variations in order and starts again after the last, so it never says the one it said last time. |
| `standout` | The `StandoutVerdict`: the case, the objective, the points and the cards. With hands concealed it is the copy that names no card the learner still holds: `alternative` is null, `alternatives` is empty and `compared_count` says how many there were. |
| `card` | The card the learner played. |
| `cards` | The card it was compared with, to raise. Empty with hands concealed, since that card is still in the learner's hand. |
| `cues` | The cues of the trick's beat, so a line can also react to the queen landing. With hands concealed the standout's cue is the copy from `for_audience()`. |
| `rule_text` | The factual fallback, with no adjective. For example: “You played the five of clubs under the jack of clubs. The king of clubs would have taken the trick and the 13 points already in it.” With hands concealed the held card is not named: “A higher club in your hand would have taken the trick and the 13 points already in it.” |

`PraiseVoices` on `HandSetup.praise_voices` holds the number of variations per bot, three each by default. Each is 0 or from 2 to 4, so one bot can be given more lines than another, or none. Whose turn it is and each bot's last variation are counted when the learner advances past the line, and they travel in the hand-boundary snapshot, so a resumed match goes on with the next bot. A praise line dropped by a skip is not counted. The limit of a hand holds for the hand the audience saw, however often it is dealt: a restart keeps the count, a snapshot taken in the middle of a hand carries it as `praise_in_hand`, and only the next hand starts from zero.

The line follows the trick result. The four cards stay on the table and the factual sentence appears under the praise until the learner advances. Only then does the sweep begin. With the queen taken on the same trick there is still one beat and one praise line.

In 1,600 sampled hands with the casual stand-in in the learner's seat, 13% of hands earned a standout at the default threshold. See the [content bill](content-bill.md#how-often-a-play-stands-out).

## On the table as built • v0.3

The example project shows all of the above at the full-hand table, `examples/play/`.

- **Where a line goes.** `HandLinePresenter` sends a line that waits for the learner to a low balloon between the trick and the learner's cards. A prompt, a refusal and a trick's short result stay in the status strip, and the score keeps its panel. The balloon holds two lines of text at 1280×720. Longer words are set smaller, and the scripted runs check at every line that the balloon covers no card of the trick and none of the learner's.
- **Who says it.** `CharacterLines` looks up the cue `<key>_<speaker>` in `examples/play/character_lines.dialogue` and fills its slots from the typed line. A cue is used only when the line supplies every slot it asks for. A bot's reason with no cue of its own is said by the table in the factual words of `rule_text`, which are in the third person. Every balloon names its speaker and carries the speaker's mark from `SpeakerStyle`: a circle for William, a diamond for Emily, a triangle for James and a square for the table, each in its own colour.
- **What is authored.** The 76 lines of the [content bill](content-bill.md#the-authored-set): 43 reasons and reactions, nine of praise and 24 public remarks, in three tones. `tests/examples/character_lines_test.gd` checks the authored keys against the content bill, resolves the 18 optional strategist lines with a supplied card, plays 48 seeded matches and requires each line to resolve wherever it comes up with no brace left, no article or plural wrong, and no word of judgment outside praise.
- **The level.** The chooser sets it before the deal. At the table C, or the button that shows the level, steps it: full, off, rules only. It takes effect from the next line and moves no card (H02). A match made from the settings keeps the level for the next one.
- **Skip.** S, or its button, calls `skip_to_learner()` and plays the other seats' cards at once.
- **The last trick.** T, or its button, opens `TrickPanel`: the four cards where their seats played them, the order, who took the trick, what it cost and the rule's sentence about it. It is drawn from `previous_trick()` alone, so it is the same with hands open and concealed.
- **The rules.** H at the table, or “Rules reference” in the menu, opens `RulesScreen`, built from `rules_reference()` for the match in play or from the settings chosen in the menu. Each rule has its worked example drawn with card faces: what is on the table, what a seat holds, which cards it may play and which card wins.
- **A new project talks.** `PlaySettings` now starts at full commentary with the teaching bots. `PlaySettings.plain()` is the quiet table of v0.2, and a `HandSetup` nobody touches is as quiet as before.

### Public remarks

At full commentary in either visibility mode, `PublicRemarks.plan` reads settled tricks, the level and the trick numbers already spoken this hand. Each settlement contains the public plays and the penalty cards under the active rules. No hand or decision crosses that boundary.

At most one fact is voiced per settlement and three per hand. In order of priority, the queen has landed on the winner, the second spade lead has settled with the queen still out, a single winner has reached four penalty cards while nobody else has any, or a seat has just shown a void for the first time in that suit. Scenarios lack a complete history and get no remarks. The final trick gets no void remark. Four cards count even when all cost zero. The queen alone counts as one. The trick number rotates William, Emily and James, skipping the subject, and selects one of two wordings.

A `LessonLine.Kind.REMARK` raises no cards and needs no advance. It accompanies collection unless a cue line takes the beat. The speaker’s bubble has a three-second timer, a colour and mark, and a polite accessibility announcement. Prompts and strip updates leave it up. A bot’s waiting reason appears after the bubble expires. Other waiting lines, new remarks, commentary changes, skip, restart and close clear it and any pending text. Reduced motion keeps the words still.

`examples/host/host_hand.tscn` is the host's side of it: a story beat, a hand started with the teaching bots, a beat chosen from the cues of the hand, the `HandBoundary` kept as plain data and the match resumed from it on a second table. See [narrative events](narrative-events.md).

## Four small fixtures

- **Hearts.** Clubs led, J♣ currently high, last seat holds 3♣ and 9♣. Both lose this trick. A teacher can justify preserving the three. An evaluator looking only at the winner must report a tie.
- **Cassino.** Play 8♥ onto 8♠, 3♥, 5♦ and 2♣. Under the chosen additive-capture rule, take the eight and the three-plus-five together. The two remains. Reject double use of any card.
- **Cribbage.** For a two-player six-card deal, evaluate 15 keeps over 46 possible starters each. Report exact hand scores under the uniform unknown-cut assumption. Label crib contributions as estimates unless the discard policy is specified and enumerated. Pegging and match position are separate objectives.
- **Gin Rummy.** With 4♥ 5♥ 6♥ 6♣ 6♦, display the competing run and set. Do not assign the 6♥ twice. A future draw can change the preferred arrangement.

The simple teacher can omit advanced considerations. Every teacher must obey rules, qualify uncertain claims and distinguish personal preferences from deductions.
