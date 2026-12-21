# Content bill for the teaching MVP

Created 2026-12-20 · Draft 0.1 · For the owner to decide

The [plan](plan.md) asks for the authored lines to be counted before any is written. This is that count for v0.3.0. It lists every line the [teaching planner](teaching.md) can request, the factual text that already ships for each, and three sizes of authored set. **No character line has been authored.** The drafts at the end are proposals for the owner to edit or discard. The authored `.dialogue` files are the next phase's work once a size is chosen.

## What the product says with nothing authored

Every key below already has factual fallback text, built from typed evidence by `HeartsReasonText`, `HeartsCueText`, `HeartsRuleText` and `HandText`. A table with no authored line teaches every rule and voices every reason. An authored line replaces the fallback for one key and one speaker. Where none exists the presenter shows the fallback.

One weakness of shipping fallback alone: a bot's reason is worded in the third person, as in "William leads the seven of clubs from a short suit." When William is the speaker that reads as narration, so a presenter should attribute an unauthored line to the table.

## How the count was made

The keys come from the [reason catalogue](../addons/dealtales/teaching/reason_catalogue.gd) and the planner. Which bot can say which reason depends on its profile. The counts of use come from 1,600 hands (400 four-hand matches, seeds 0 to 399, standard rules, hands open, commentary full, the planner's memory carried through each match) under the teaching assignment: William positional, Emily card-tracking, James casual. They show how often a line would be heard, not how good it is.

## Table lines

The table speaks these. Each is said once per session and waits for the learner. All twelve already read correctly as fallback, since the table has no voice of its own.

| Key | When | Fallback text, as shipped |
|---|---|---|
| `intro_objective` | Start of the first hand | Lowest score wins. Each heart costs 1 point. The queen of spades costs 13 points. |
| `explain_passing` | Start of the first hand with a pass | Before play, each seat passes 3 cards to the left. Every seat chooses before any passed card arrives. |
| `explain_opening_lead` | A bot has led the two of clubs | The two of clubs starts every hand. William held it and led. |
| `explain_void_discard` | A seat has played off suit for the first time | James has no clubs, so James may play another suit. A card of another suit cannot win the trick. |
| `explain_hearts_broken` | The play that opens hearts | A heart has been played, so a heart may now be led. |
| `result_trick_taken`, first trick | The first settled trick waits to be read | The king of clubs was the highest club. No penalty cards were played. |
| `result_trick_taken`, first points | The first trick that costs points waits | The ace of spades was the highest spade. The queen of spades adds 13 points. Points count against whoever takes them. |
| `cue_moon_shot` | After the score, rules level and above | Emily took every penalty card, 26 points. That is shooting the moon: Emily scores 0 for the hand and every other seat scores 26. |
| `cue_major_reversal` | After the score, when a threshold is set | James trailed by 7 points before this hand and now leads by 10 points. |
| `cue_comeback_win` | After the last score, when a threshold is set | William once trailed by 30 points and wins the match. |
| `cue_lead_change` | After the score, full level, about the learner | You now lead by 1 point. |
| `cue_tie` | After the score, full level | William and you now share the lead. |

Numbers, names, suits and directions come from the event. The values read the active ruleset.

Prompts, refusals, the trick result and the score lines of v0.1 and v0.2 are outside the planner. They are thirteen more table keys with shipped factual text and need no authoring.

## Bot lines

A bot speaks these at the full commentary level. Its reasons are voiced only with every hand face up. Its reaction to the score is voiced in both modes, since scores are public.

Sixteen reasons can be voiced: fourteen for a play and two for a pass. `forced_play` and `lowest_legal` are never voiced. The count column is the number of times the line was requested in the 1,600 sample hands.

| Reason key | William | Emily | James | Fallback text, as shipped |
|---|---|---|---|---|
| `reason_create_void` | 2,143 | 1,209 | · | Emily plays the jack of diamonds, the only diamond in that hand. With none left, Emily may discard when diamonds are led. |
| `reason_shorten_suit` | 1,257 | · | · | William leads the seven of clubs from a short suit, one of 3 clubs held. An empty suit lets a seat discard when it is led. |
| `reason_safe_low_lead` | · | 1,220 | · | Emily leads the two of spades. No lower spade is in another hand and a higher one is, so it cannot win the trick. |
| `reason_pass_short_suit` | 880 | 57 | · | Emily passes the king of spades, the king of clubs and the two of clubs to William. That is every club Emily held: the plan is a void in clubs. |
| `reason_discard_queen` | 395 | 404 | 167 | James has no clubs and may discard. James discards the queen of spades, which cannot win a trick in another suit. |
| `reason_flush_queen` | · | 511 | · | The queen of spades has not been played. Emily leads the two of spades, a spade below her, which cannot win a trick she is played to. |
| `reason_avoid_shown_void` | · | 465 | · | William played the seven of hearts when diamonds were led, so William has no diamonds. James leads the six of clubs instead of a diamond. |
| `reason_preserve_low` | 229 | 171 | · | William plays the seven of hearts, the highest card held that loses to the eight of hearts, and keeps the lower heart. |
| `reason_duck_under` | 77 | 69 | 254 | James plays the nine of clubs under the king of clubs. A lower card of the suit led cannot win the trick. |
| `reason_take_safe_trick` | 140 | 182 | 77 | William plays last and no heart or queen of spades is in the trick, so William takes it with the king of spades at no cost. |
| `reason_shed_high_spade` | · | 273 | · | The queen of spades has not been played. Emily has no clubs and discards the ace of spades, a spade she could be played under. |
| `reason_pass_danger` | 244 | · | · | William passes the ace of spades, the ace of clubs and the king of clubs to Emily. High cards and penalty cards are the ones a seat usually wants to give away. |
| `reason_discard_high` | 133 | 62 | 4 | James has no clubs and discards the ace of diamonds, the highest card that may be played. A discard cannot win the trick. |
| `reason_keep_queen` | 55 | 36 | 49 | James holds the queen of spades and plays the two of diamonds instead. |
| `reason_discard_heart` | 22 | 10 | 26 | William has no spades and discards the jack of hearts, the highest heart in that hand. A discard cannot win the trick. |
| `reason_unload_queen` | 30 | 14 | · | Emily plays the queen of spades under the king of spades. The higher spade is winning, so the queen cannot take this trick. |

A dot means the bot's profile never gives that reason, or, for a pass, that William is always asked first. Under the teaching assignment that is 12 combinations for William, 14 for Emily and 6 for James: **32**.

The requests add up to 10,865, about 6.8 bot reasons in a hand of 39 bot plays. That rate is the planner's repetition rule at work and is the first thing to tune if the table feels talkative.

| Cue key | William | Emily | James | Fallback text, as shipped |
|---|---|---|---|---|
| `cue_lead_change` | 149 | 215 | 101 | William now leads by 10 points. |
| `cue_major_reversal` | 11 | 19 | 17 | James trailed by 7 points before this hand and now leads by 10 points. |
| `cue_comeback_win` | 10 | 7 | 5 | William once trailed by 30 points and wins the match. |
| `cue_moon_shot` | 3 | 1 | 9 | Emily took every penalty card, 26 points. That is shooting the moon: Emily scores 0 for the hand and every other seat scores 26. |

That is **12** cue combinations. The reversal and the comeback need a threshold, which is off by default. The sample used 15 points for both.

## The bill

| Scope | Combinations |
|---|---|
| Table lines the planner requests | 12 |
| Bot reasons under the teaching assignment | 32 |
| Bot reactions to the score | 12 |
| **Everything the planner can request as shipped** | **56** |
| Bot reasons under any assignment of profiles (16 reasons × 3 bots, less the two pass lines only William can reach) | 46 |
| **Everything under any assignment** | **70** |

The table's twelve need no voice. The authoring question is the bot lines: 44 as shipped, 58 under any assignment.

## Three sizes of authored set

Each line is one sentence or two with slots for cards and suits. Coverage is the share of the 10,865 sampled bot reasons that would be heard in character.

| Option | Lines to write | What is in it | Coverage of bot reasons |
|---|---|---|---|
| None | 0 | Fallback only, attributed to the table. | 0% |
| Minimal | 9 | Three signature reasons per character. | 64% |
| **Moderate, proposed** | **23** | Minimal, plus eleven more reasons and each bot's lead change. | 96% |
| Full | 44 | Every combination under the teaching assignment. 58 if profiles may be reassigned and still speak in character. | 100% |

Moderate is the proposal. It covers nearly every reason heard, gives each character a voice for the tactic the [profiles table](teaching.md) assigns it, and leaves the rare lines to the factual fallback. Changing which profile plays which seat keeps working: a combination with no authored line falls back.

## Drafts for the proposed set

**These are drafts. Nothing below is final and nothing has been put into a dialogue file.** Each is written to be true in every position where its key can fire, and claims only what the key's evidence carries. A slot in braces is filled from the typed line: `{card}` the card played, `{suit}` and `{a_suit}` its suit in the plural and singular, `{led}` the suit led, `{winning}` the card now winning the trick, `{count}` the size of the suit, `{seat}` and `{shown}` the seat that showed a void and the card that showed it, `{margin}` the lead in points.

The first nine are the minimal set.

| # | Speaker | Key | Draft |
|---|---|---|---|
| 1 | William | `reason_create_void` | “That’s my only {a_suit}. With none left, I’m free to discard the next time {suit} are led.” |
| 2 | William | `reason_shorten_suit` | “I only hold {count} {suit}. I’ll lead one now and work toward having none.” |
| 3 | William | `reason_pass_short_suit` | “Every {a_suit} I was dealt goes in this pass. I’d like to be rid of the suit.” |
| 4 | Emily | `reason_safe_low_lead` | “Every {a_suit} below this one has been played or is in my hand, and a higher one is still out. This lead can’t win the trick.” |
| 5 | Emily | `reason_flush_queen` | “Nobody has played the queen of spades yet. I’ll lead a low spade. It can’t take a trick she lands in.” |
| 6 | Emily | `reason_avoid_shown_void` | “{seat} played {shown} when {suit} were led, so {seat} has none. I’ll lead something else.” |
| 7 | James | `reason_duck_under` | “{winning} beats this. I can’t win the trick with it, which suits me fine.” |
| 8 | James | `reason_discard_queen` | “No {led} here, so I can throw a card away. The queen of spades is the one I want gone.” |
| 9 | James | `reason_take_safe_trick` | “I’m last, and nobody has played a heart or the queen. I may as well take this one.” |
| 10 | William | `reason_discard_queen` | “I have no {led}, so I may discard. Out goes the queen of spades. She can’t win a trick in another suit.” |
| 11 | William | `reason_preserve_low` | “{winning} is winning. I’ll play my highest card under it and keep my lower {suit} for later.” |
| 12 | William | `reason_pass_danger` | “These three are the cards I’d least like to be holding.” |
| 13 | William | `reason_take_safe_trick` | “I play last and there are no points on the table, so taking this trick costs me nothing.” |
| 14 | William | `reason_discard_high` | “No {led} in my hand. I’ll let go of the highest card I may play while it can’t win anything.” |
| 15 | Emily | `reason_create_void` | “My only {a_suit}. Once it’s gone I can discard when {suit} are led.” |
| 16 | Emily | `reason_discard_queen` | “I have no {led}, so the queen of spades can go. She can’t win this trick.” |
| 17 | Emily | `reason_shed_high_spade` | “The queen of spades hasn’t been played, and {card} could end up taking her. I have no {led}, so it goes now.” |
| 18 | Emily | `reason_take_safe_trick` | “Last to play, and no heart or queen on the table. This trick is free.” |
| 19 | Emily | `reason_preserve_low` | “I hold more than one card under {winning}. I’ll play the highest of them and keep the rest.” |
| 20 | James | `reason_keep_queen` | “I’m holding the queen of spades. I’ll play something else and hang on to her for now.” |
| 21 | William | `cue_lead_change` | “That puts me in front by {margin}. The lowest score leads, remember.” |
| 22 | Emily | `cue_lead_change` | “I’m ahead by {margin} now.” |
| 23 | James | `cue_lead_change` | “Hey, I’m in the lead. By {margin}.” |

Notes on safety, for whoever edits these:

- **No praise and no ranking.** No line says a play is good, best or clever. A reason is a preference or a fact. The [narrative rules](narrative-events.md) forbid skill credit, and the cue lines state the score only.
- **Line 1 and 15** say “free to discard”, not “free to play anything”: the first-trick rule can still bar a penalty card.
- **Line 3** says what was passed. It does not promise a void, because the cards that arrive in the pass may hold that suit.
- **Line 4** is the card tracker’s deduction. It holds because every card of the suit not played and not in her hand is in another hand.
- **Line 5** says the queen has not been played. It does not say who holds her.
- **Line 19** avoids “both”, since three or more cards may lose.
- **Line 14** says “the highest card I may play”: on the first trick a higher heart may be barred.
- **Lines 21 to 23** fire only when the speaker leads alone and no weightier cue shares the beat.
- A reason line is planned only with every hand face up. With hands concealed no bot reason is requested at all, so no draft can leak a hidden card.

## What the owner decides

1. The size: none, minimal, moderate or full.
2. Whether unauthored bot lines are shown as table narration, as proposed above.
3. Whether a lead change and a tie stay at the full level only.
4. The thresholds for a major reversal and a comeback win, which are off until someone sets them from real matches.
