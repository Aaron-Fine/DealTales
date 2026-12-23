# Teaching profiles and game boundaries

Created 2026-12-17 · Revised 2026-12-21 · Draft 0.6

A player’s strategic knowledge, memory, calculation budget, risk preference and teaching style vary independently. Start with named presets and explicit capabilities. Add numeric sliders only when their behavioral effects are measurable.

| Game | Simple teacher | Experienced teacher | Specialist capability |
|---|---|---|---|
| Hearts | Duck a trick already led high | Preserve low cards and plan a void | Infer missing suits from observed failures to follow |
| Cassino | Find a matching capture | Combine disjoint groups and preserve builds | Track outstanding capture values and sweep exposure |
| Cribbage | Keep pairs and fifteens | Account for crib ownership and pegging | Enumerate cuts and account for distance to 121 |
| Gin Rummy | Reduce current deadwood | Keep flexible runs and sets | Weigh opponent pickups and undercut risk |

## First lesson • One trick, four perspectives

**Every visit deals another trick.** `LessonDeals` draws random cards and a random leader until the trick teaches. The learner must follow suit, holds another suit that is refused, and has a choice in which one card costs points and another does not. The queen of spades is in two tricks of three. “Another trick” deals again and R plays the same one again, to compare choices. A test reads 80 of them.

The rest of this section describes the arranged trick `hearts.last_club`. The tests and the scripted runs use it, and a host may ask for it. The lines of a random trick are in `trick_lines.dialogue` and have slots for its cards.

Start mid-hand with hearts already broken, William leading and four cards per seat. This is a partial fixture. Score only this trick. Seat order is clockwise as listed.

| Seat | Hand | Decision and reason |
|---|---|---|
| William | J♣ 4♦ 7♦ K♥ | Lead a non-penalty singleton to create a void. Only J♣ qualifies. K♥ costs a point and there are two diamonds. |
| Emily | 3♣ 9♣ 8♦ 5♥ | Play the highest club below the winning jack, preserving the three. |
| Learner | 5♣ K♣ 4♠ 8♥ | Choose either club. |
| James | Q♠ A♦ 6♦ 2♥ | Void in clubs. Prefer discarding Q♠ when another seat will take it. |

Only the acting seat's hand and public state inform selection. The characters teach through their own actions. Face-up observations can explain the cost of a tactic without changing it.

0. **Table** — “In Hearts, points are bad. Every heart you take costs 1 and the queen of spades costs 13. Lowest score wins, so try not to win a trick that holds them.” Highlight every penalty card the audience may see, here K♥, 5♥, 8♥, 2♥ and Q♠, until the learner advances. The two costs come from the ruleset in play. Nobody has played yet. The table keeps a one-line reminder in view for the rest of the lesson: “Lowest score wins. Hearts cost 1, the queen of spades costs 13.”
1. **William** — “I’d normally lead my last club so I could throw a heart away next time clubs come around.” Highlight J♣. In open play only, he adds “But look at James. That hand has no clubs, and it holds the queen of spades. Let’s see who takes it.” Keep J♣ marked and highlight James’s Q♠. Use the second line only after checking both claims against the whole table. James is void in clubs, and James holds Q♠. If either fails, omit the line and the highlight.
2. **Emily** — “Both clubs lose to the jack. I’ll keep the three for later.” Keep the led J♣ marked alongside 3♣ and 9♣ until the learner advances, then play 9♣.
3. **Table** — “Clubs were led. You still have clubs, so you must play one.” Highlight 5♣ and K♣. Repeat the explanation if the learner tries 4♠ or 8♥. An illegal attempt never forfeits the turn.
4. **James** — “No clubs here. I can discard any card, and I want to get rid of the queen.” Highlight the queen, then commit it.
5. **Resolution** — Identify the winning club and show the queen’s 13 penalty points. State that points count against whoever takes them. This is the scoring rule and passes no judgment on the learner’s choice. With 5♣, William takes them and says “There goes my jack, and I get the queen with it.” With K♣, the learner takes them and William says “Your king beat my jack, so the queen landed with you.”

Restart the whole scene to compare choices. The objective is a concept explained once. After the learner has advanced past it, a restart in the same session opens on William and the reminder stays in view. A new session, such as a host starting the lesson again, states it again. For the optional concealed run, hide opponents from the start and omit private commentary. Keep public rules and scoring feedback.

## How the lesson runs

Use one read-only Godot scenario resource, `hearts.last_club`, for the table and the headless tests. Store the stable ID, four ordered hands, leader, broken-hearts flag, concept IDs and a typed [HeartsRuleset](rules.md) reference. Start each run from a fresh copy. Expected plays and scores belong in test assertions. Keep the resource free of scripted moves.

The rules evaluator explains every held card. The strategy considers only allowed cards. The first applicable rule supplies both the move and the reason ID. Check for a forced play first, then the tactics in order, then fall back to the lowest legal card with a stable suit order for ties.

In this lesson all three share one list, since any of them may hold any problem. After the forced play:

| Order | Tactic | Reason ID |
|---|---|---|
| 1 | On lead, shed a non-penalty singleton. | `create_void` |
| 2 | When void, discard the queen of spades. | `discard_queen` |
| 3 | When void without her, discard the highest heart, then the highest card. | `discard_heart`, `discard_high` |
| 4 | When following with two or more cards that lose to the current winner, play the highest of them and keep the lower ones. | `preserve_low` |
| 5 | When following with one such card, play it. | `duck_under` |
| 6 | Keep the queen back when another card will do. | `keep_queen` |

Keep exposed-hand remarks separate from the ordinary reasons. Verify the entire table observation before using William’s remark about James. It makes two claims, that James is void in clubs and that he holds Q♠. If either fails, omit it. The remark never changes William’s lead. James can choose another legal discard. The queen is his preference.

## Scaling to a full hand

Use authored reason templates and card references. Explain new concepts once, repeat violations on demand through play, and reserve repeated dialogue for meaningful changes. Keep a set of introduced concepts per session. The first lesson already does this for `hearts.objective`, which its fixture lists among its concept IDs. No free-form questions, reveal switch or generated dialogue. The tactical specialists below are future examples.

## Profiles as built • v0.3

Three named profiles are built from ordered rules over the seat's own observation. The first rule that applies supplies the card and the reason. Every profile checks for a forced play first and ends on the lowest legal card. `StrategyProfile.strategy(kind)` returns one and `ProfileAssignment` seats them.

| Profile | Rules in order, after the forced play | Pass |
|---|---|---|
| Casual | Discard the queen when void. Discard the highest heart when void. Discard the highest card when void. Duck under the winning card. Last to play with no points on the table, take the trick. Keep the queen back. | The three most dangerous cards: `pass_danger`. |
| Positional | Discard the queen when void. Empty a suit by discarding its last card. Discard hearts, then high cards. Follow under a higher spade with the queen. Last to play with no points on the table, take the trick with the highest card. Preserve low cards. Duck. Lead a singleton. Lead from a suit of two or three. Keep the queen back. | With three spades or fewer, the queen, king and ace of spades. Then the shorter of clubs and diamonds whole when it fits: `pass_short_suit`. The rest as casual, except that four spades or more keep their high spades: `pass_danger`. |
| Card-tracking | The positional rules without the short-suit lead, and from the public history alone: when void and the queen is unplayed, discard the ace or king of spades. Lead a low spade while the queen is unplayed. Lead a card that cannot win because every lower card of its suit is played or held. Stay out of a suit another seat failed to follow. | As positional. |

`CardMemory` is the tracker's whole memory. It is rebuilt for every decision from the settled tricks and the open trick in the seat's observation, so it holds only cards played face up and voids shown by a failure to follow. It refuses to count when the history is partial, as in a mid-hand scenario.

A decision carries the card, the reason and the supporting cards, for plays and for passes. A reason never grants permission: the profile chooses among the allowed cards of the shared evaluation. A seat with one legal card reports `forced_play` and nothing else.

`HandSetup.profiles` seats the profiles. The default is `ProfileAssignment.all_casual()`, the v0.2 bots, so existing matches play as before. `ProfileAssignment.teaching()` gives William the positional profile, Emily the card-tracking one and James and the learner's stand-in the casual one. The assignment travels in the hand-boundary snapshot.

Four positions in `tests/strategy/strategy_profile_test.gd` show the three choosing differently, each with its reason asserted:

| Position | Casual | Positional | Card-tracking |
|---|---|---|---|
| On lead after the queen is gone | 3♠ `lowest_legal` | 7♦ `create_void` | 5♥ `safe_low_lead` |
| On lead with the queen unplayed | 3♣ `lowest_legal` | 6♦ `shorten_suit` | 4♠ `flush_queen` |
| Void in the suit led | 9♥ `discard_heart` | K♦ `create_void` | A♠ `shed_high_spade` |
| Last to play, no points on the table | 8♣ `duck_under` | K♣ `take_safe_trick` | K♣ `take_safe_trick` |

## The teaching planner as built • v0.3

`ReasonCatalogue` gives every rule reason and every strategy reason one entry: a stable key, the concept it teaches, how readily it is voiced and what its claims rest on (a rule, an observation, a deduction or a preference). `HeartsReasonText` words each from typed evidence, so the table teaches with no authored line. The [content bill](content-bill.md) counts the lines an author could replace.

`TeachingPlanner` is side-effect free. After an action is chosen or committed it returns the lines that may be said. `HandSession` delivers them with the lesson's discipline: raise the evidence, present the line, wait for the learner, then go on. A bot's reason comes after its card is chosen and before it is played, so it cannot change the choice.

- **Level.** The learner chooses `Commentary.Level`: `OFF`, `RULES` or `FULL`. `OFF` is the default and makes exactly the port calls of v0.2, step IDs included. `tests/play/v02_trace_test.gd` holds today's calls against `tests/fixtures/v02_port_trace.json`, a record written from the v0.2 code by `tools/record_port_trace.gd`, for single hands and a three-hand match. The same record pins the casual profile's passes and plays. `RULES` adds the table's explanations and the weightier score cues. `FULL` adds the bots' reasons and the routine score cues. `set_commentary` changes it at any moment: the line on screen still waits for its advance, and a line planned behind it is said only if the new level would have planned it. It never changes legality, a decision, a score, a cue or the rules reference.
- **Once per concept.** The session keeps the set of introduced concepts. A table explanation is planned only while its concept is new: the objective, passing, the opening lead, discarding when void, breaking hearts, who wins a trick and what points cost. A concept counts as introduced when the learner advances past its line, or acts on the prompt that states it. The set travels in the snapshot.
- **Restrictions on demand.** A restriction is explained again only when the learner tries the card it bars. That is the refusal line of v0.2.
- **Repetition.** A forced play and the plain lowest card are never voiced. A routine reason is voiced only while its concept is new. A notable reason is voiced while its concept is new, and after that once per hand for the same seat, reason and subject, where the subject is the suit or the seat the reason is about. A new suit or a new seat is a meaningful change. A new hand clears what was said.
- **Visibility.** The example project’s menu and table call a concealed hand a normal hand with the hands face down, and an open one a hand with hands face up. With hands concealed no bot reason, no private evidence and no private highlight is planned at any level. A void is explained only after an off-suit card has shown it, and the one card raised is that card. With hands open a line raises only cards on the table or in the speaker's face-up hand.
- **Evidence.** `tests/teaching/claim_trace_test.gd` checks every claim of every decision against all four hands over 60 played hands, with checks that call no strategy rule.
- **The pass.** `explain_passing` names this hand's direction and, when the rules change it from hand to hand, the three hands that follow, read from the cycle in play and the hand's number. So it is right for a match that starts or resumes at a later hand. Each passing hand's prompt names its own direction at every level. A hand with no pass has no prompt, so at the rules level and above it gets `note_no_pass` once, also when it is the first hand the learner sees. A match in which the direction never changes, or nobody passes, gets neither addition.
- **Skip and speed.** `HandSession.skip_to_learner()` plans nothing until the learner must act and drops lines still queued. Nothing skipped counts as taught, so it comes at its next occasion. A line already on screen still waits. The score and the line about the hand that follows it are never skipped: once a hand is scored the request is ignored, since no turn is left in it to hurry to. Animation speed is the table's business and does not touch commentary.

In 1,600 sampled hands at `FULL` with the teaching assignment a bot voiced a reason about 6.8 times in a hand of 39 bot plays. The rest stay line-free.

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

The line comes after the trick's result line and before the next card. It waits for the learner like any teaching line. With the queen taken on the same trick there is still one beat and one praise line.

In 1,600 sampled hands with the casual stand-in in the learner's seat, 13% of hands earned a standout at the default threshold. See the [content bill](content-bill.md#how-often-a-play-stands-out).

## On the table as built • v0.3

The example project shows all of the above at the full-hand table, `examples/play/`.

- **Where a line goes.** `HandLinePresenter` sends a line that waits for the learner to a low balloon between the trick and the learner's cards. A prompt, a refusal and a trick's short result stay in the status strip, and the score keeps its panel. The balloon holds two lines of text at 1280×720. Longer words are set smaller, and the scripted runs check at every line that the balloon covers no card of the trick and none of the learner's.
- **Who says it.** `CharacterLines` looks up the cue `<key>_<speaker>` in `examples/play/character_lines.dialogue` and fills its slots from the typed line. A cue is used only when the line supplies every slot it asks for. A bot's reason with no cue of its own is said by the table in the factual words of `rule_text`, which are in the third person. Every balloon names its speaker and carries the speaker's mark from `SpeakerStyle`: a circle for William, a diamond for Emily, a triangle for James and a square for the table, each in its own colour.
- **What is authored.** The 32 lines of the [content bill](content-bill.md#the-authored-set): 23 reasons and reactions and nine of praise, in three tones. `tests/examples/character_lines_test.gd` holds the file to the planner's catalogue, plays 48 seeded matches and requires each of the 32 to resolve wherever it comes up with no brace left, no article or plural wrong, and no word of judgment outside praise.
- **The level.** The chooser sets it before the deal. At the table C, or the button that shows the level, steps it: full, off, rules only. It takes effect from the next line and moves no card (H02). A match made from the settings keeps the level for the next one.
- **Skip.** S, or its button, calls `skip_to_learner()` and plays the other seats' cards at once.
- **The last trick.** T, or its button, opens `TrickPanel`: the four cards where their seats played them, the order, who took the trick, what it cost and the rule's sentence about it. It is drawn from `previous_trick()` alone, so it is the same with hands open and concealed.
- **The rules.** H at the table, or “Rules reference” in the menu, opens `RulesScreen`, built from `rules_reference()` for the match in play or from the settings chosen in the menu. Each rule has its worked example drawn with card faces: what is on the table, what a seat holds, which cards it may play and which card wins.
- **A new project talks.** `PlaySettings` now starts at full commentary with the teaching bots. `PlaySettings.plain()` is the quiet table of v0.2, and a `HandSetup` nobody touches is as quiet as before.

With hands concealed the characters say little by design: no bot explains a play from a hand nobody sees, so the table explains the rules and a character speaks only to praise.

`examples/host/host_hand.tscn` is the host's side of it: a story beat, a hand started with the teaching bots, a beat chosen from the cues of the hand, the `HandBoundary` kept as plain data and the match resumed from it on a second table. See [narrative events](narrative-events.md).

## Advice in Hearts as built • v0.4

`HandSession.advise()` returns a `HandAdvice` for the learner's pass or play: what the card-tracking profile would do with the learner's ordinary observation, in both visibility modes, and its catalogued reason. It returns null when it is not the learner's turn. Asking changes no state digest and no bot decision. When the advised card is then played, the standout judge is not asked, so nobody is praised for following advice. The table shows it in the strip above the hand, where the reason a card is refused also stands, and lights the card. It is one player's preference and is worded as Emily's, never as the best play.

The other three games do the same. See [the three games](duel-games.md#who-you-play-against).

## Looking back as built • v0.4

Once a hand is scored, `Hindsight` looks for a trick in which the learner took points and a lower card of theirs was certain to lose: a card already on the table outranked it. The costliest one stands under the scores as one sentence. All cards have been played by then, so nothing hidden is told. A learner who led that trick, or who took every point, is told nothing. This is the one place where the table corrects a play with the hands face down.

With hands concealed the characters also talk about what everybody saw: `TableTalk` reacts to public cues at most three times a hand, at `FULL` only, and never waits for an answer.

The lessons a learner has had are kept between matches. “Lessons” in the settings brings them back.

## Spending high cards and stopping a moon • v0.4

The positional and the card-tracking profile gained three rules after an expert read-through. On the first trick, where no points can fall, they win with the highest card (`free_first_trick`). Last to play and unable to duck, they win with the highest card and keep the queen of spades back (`spend_high`). When one other seat has every point so far and at least six, they take a heart from it when they can and give it none (`stop_moon`). In 260 sampled hands the tracker let a moon run while last to play with a stopper 11 times instead of 57.

## Four small fixtures

- **Hearts.** Clubs led, J♣ currently high, last seat holds 3♣ and 9♣. Both lose this trick. A teacher can justify preserving the three. An evaluator looking only at the winner must report a tie.
- **Cassino.** Play 8♥ onto 8♠, 3♥, 5♦ and 2♣. Under the chosen additive-capture rule, take the eight and the three-plus-five together. The two remains. Reject double use of any card.
- **Cribbage.** For a two-player six-card deal, evaluate 15 keeps over 46 possible starters each. Report exact hand scores under the uniform unknown-cut assumption. Label crib contributions as estimates unless the discard policy is specified and enumerated. Pegging and match position are separate objectives.
- **Gin Rummy.** With 4♥ 5♥ 6♥ 6♣ 6♦, display the competing run and set. Do not assign the 6♥ twice. A future draw can change the preferred arrangement.

The simple teacher can omit advanced considerations. Every teacher must obey rules, qualify uncertain claims and distinguish personal preferences from deductions.
