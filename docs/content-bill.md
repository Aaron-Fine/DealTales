# Content bill for the teaching MVP

Created 2026-12-20 · Revised 2026-12-22 · Draft 0.3 · 76 lines authored

The [plan](plan.md) asks for the authored lines to be counted before any is written. This is that count for v0.3.0. It lists every line the [teaching planner](teaching.md) can request, the factual text that already ships for each, and three sizes of authored set. **The original 34 lines, 24 public remarks and 18 strategist lines are authored** in [`examples/play/character_lines.dialogue`](../examples/play/character_lines.dialogue), and their final wording is recorded [below](#the-authored-set). The owner may still edit any of them: a line is one cue in that file.

## Decided by the owner • 2026-12-20

1. **Size: moderate.** Originally 23 reasons and reactions.
2. **Praise is added.** Nine lines, three for each bot. A bot may hold from two to four, and the count per bot is data on the setup.
3. **Praise only through the judge.** A character praises the learner only for a play the [standout judge](narrative-events.md#the-standout-judge--v03) accepts. No other line says a play is good.
4. **One tone per character,** each unlike the others. See [the character note](#three-tones).

That makes **32 lines**: 23 reasons and reactions, and 9 of praise. On 2026-12-22 the two teachers gained opening-club lines, bringing the total to 34.

## What the product says with nothing authored

Every key below already has factual fallback text, built from typed evidence by `HeartsReasonText`, `HeartsCueText`, `HeartsRuleText` and `HandText`. A table with no authored line teaches every rule and voices every reason. An authored line replaces the fallback for one key and one speaker. Where none exists the presenter shows the fallback.

One weakness of shipping fallback alone: a bot's reason is worded in the third person, as in "William leads the seven of clubs from a short suit." When William is the speaker that reads as narration, so a presenter attributes an unauthored line to the table. The example project does: `CharacterLines` finds no cue, and the balloon shows the fallback under the table's name. Decided by the project manager on 2026-12-21.

## How the count was made

The keys come from the [reason catalogue](../addons/dealtales/teaching/reason_catalogue.gd) and the planner. Which bot can say which reason depends on its profile. The counts of use come from 1,600 hands (400 four-hand matches, seeds 0 to 399, standard rules, hands open, commentary full, the planner's memory carried through each match) under the teaching assignment: William positional, Emily card-tracking, James casual. They show how often a line would be heard, not how good it is.

## Table lines

The table speaks these. Each is said once per session and waits for the learner. All thirteen already read correctly as fallback, since the table has no voice of its own.

| Key | When | Fallback text, as shipped |
|---|---|---|
| `intro_objective` | Start of the first hand | Lowest score wins. Each heart costs 1 point. The queen of spades costs 13 points. |
| `explain_passing` | First pass. Rotation only in a changing multi-hand match, last two sentences only at full commentary | Before play, each seat passes 3 cards to the left, then right, across, hold. Every seat chooses before any passed card arrives. Try passing high spades and other high cards. Keep low cards. |
| `note_no_pass` | Start of each hand with no pass, in a match whose direction changes. Said once per such hand, not once per session | Nobody passes cards this hand. The next hand passes to the left. |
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

Nineteen reasons can be voiced, seventeen for a play and two for a pass. The sample predates the three new fallback lines marked “new”. `forced_play` and `lowest_legal` are never voiced. The count column is the number of times the line was requested in the 1,600 sample hands.

| Reason key | William | Emily | James | Fallback text, as shipped |
|---|---|---|---|---|
| `reason_create_void` | 2,143 | 1,209 | · | Emily plays the jack of diamonds, the only diamond in that hand. With none left, Emily may discard when diamonds are led. |
| `reason_shorten_suit` | 1,257 | · | · | William leads the seven of clubs from a short suit, one of 3 clubs held. An empty suit lets a seat discard when it is led. |
| `reason_safe_low_lead` | · | 1,220 | · | Emily leads the two of spades. No lower spade is in another hand and a higher one is, so it cannot win the trick. |
| `reason_pass_short_suit` | 880 | 57 | · | Emily passed the king of spades, the king of clubs and the two of clubs to William. That is every club Emily held: the plan is a void in clubs. |
| `reason_discard_queen` | 395 | 404 | 167 | James has no clubs and may discard. James discards the queen of spades, which cannot win a trick in another suit. |
| `reason_flush_queen` | · | 511 | · | The queen of spades has not been played. Emily leads the two of spades, a spade below her, which cannot win a trick she is played to. |
| `reason_avoid_shown_void` | · | 465 | · | William played the seven of hearts when diamonds were led, so William has no diamonds. James leads the six of clubs instead of a diamond. |
| `reason_preserve_low` | 229 | 171 | · | William plays the seven of hearts, the highest card held that loses to the eight of hearts, and keeps the lower heart. |
| `reason_duck_under` | 77 | 69 | 254 | James plays the nine of clubs under the king of clubs. A lower card of the suit led cannot win the trick. |
| `reason_take_safe_trick` | 140 | 182 | 77 | William plays last and no heart or queen of spades is in the trick, so William takes it with the king of spades at no cost. |
| `reason_shed_high_spade` | · | 273 | · | The queen of spades has not been played. Emily has no clubs and discards the ace of spades, a spade she could be played under. |
| `reason_pass_danger` | 244 | · | · | William passed the ace of spades, the ace of clubs and the king of clubs to Emily. Lower cards in the same suit are easier to play under a winner. |
| `reason_discard_high` | 133 | 62 | 4 | James has no clubs and discards the ace of diamonds, the highest card that may be played. A discard cannot win the trick. |
| `reason_keep_queen` | 55 | 36 | 49 | James holds the queen of spades and plays the two of diamonds instead. |
| `reason_discard_heart` | 22 | 10 | 26 | William has no spades and discards the jack of hearts, the highest heart in that hand. A discard cannot win the trick. |
| `reason_unload_queen` | 30 | 14 | · | Emily plays the queen of spades under the king of spades. The higher spade is winning, so the queen cannot take this trick. |
| `reason_opening_club` | new | new | · | On the first trick, William plays the king of clubs, the highest club in hand. |
| `reason_costly_win` | new | new | · | With one play left, every legal card takes the points on the table. Emily plays the ace of spades. |
| `reason_avoid_high_spade` | new | new | · | The queen of spades is still out. William plays the six of diamonds to avoid leading a lone high spade. |

A dot means the bot's profile never gives that reason, or, for a pass, that William is always asked first. Under the teaching assignment that is 15 combinations for William, 17 for Emily and 6 for James, **38** in total.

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
| Bot reasons under the teaching assignment | 38 |
| Bot reactions to the score | 12 |
| Bot praise for a standout play (3 variations × 3 bots) | 9 |
| **Everything the planner can request as shipped** | **71** |
| Bot reasons under any assignment of profiles (19 reasons × 3 bots, less two pass_danger combinations unavailable to Emily and James) | 55 |
| **Everything under any assignment** | **88** |

The table's twelve need no voice. The authoring question is the bot lines: 50 reasons and reactions as shipped, 67 under any assignment, and 9 of praise either way.

## Three sizes of authored set

Each line is one sentence or two with slots for cards and suits. Coverage comes from the December 2026 v0.3 sample, before the teacher corrections and opening-club lines. Of 10,865 bot reasons, the minimal set covered 6,974 (64%) and the original moderate set covered 10,403 (96%). The line counts below include the two new lines.

| Option | Lines to write | What is in it | Historical coverage of bot reasons |
|---|---|---|---|
| None | 0 | Fallback only, attributed to the table. | 0% |
| Minimal | 9 | Three signature reasons per character. | 64% |
| **Moderate, chosen** | **25** | Minimal, plus thirteen more reasons and each bot's lead change. | 96% |
| Full | 50 | Every combination under the teaching assignment. 67 if profiles may be reassigned and still speak in character. | 100% |

Moderate was proposed and the owner chose it. It covered nearly every reason heard in that sample, gives each character a voice for the tactic the [profiles table](teaching.md) assigns it, and leaves the rare lines to the factual fallback. Changing which profile plays which seat keeps working: a combination with no authored line falls back.

## Praise lines

A bot speaks one of these at the full commentary level, after a trick in which the learner's play earned a `standout_play` cue. The planner asks for key `praise_standout_<n>` with a speaker, so a presenter finds `praise_standout_2_emily`. The bots take turns through the session and each takes its own variations in order.

The keys are `praise_standout_1`, `praise_standout_2` and `praise_standout_3` for each of William, Emily and James. The fallback text depends on what the judge found, not on the variation:

| Case | Fallback text, as shipped |
|---|---|
| `duck_under` | You played the five of clubs under the jack of clubs. The king of clubs would have taken the trick and the 13 points already in it. |
| `discard_penalty` | You had no hearts and discarded the queen of spades. A discard cannot win the trick, so its 13 points went to another seat. |
| `under_higher` | You played the queen of spades under the king of spades. The higher spade was winning, so your card and its 13 points went to another seat. |

With hands concealed the first reads “A higher club in your hand would have taken the trick and the 13 points already in it.”, since the card compared with is still held.

That is **9** combinations.

## How often a play stands out

The same 1,600 hands: 400 four-hand matches, seeds 0 to 399, standard rules, teaching assignment. **Nobody played the learner's seat.** The first table has the casual profile there, as the runner does. That stand-in ducks and discards the queen whenever its rules allow, so it is close to a learner who already plays well. The second has a seat that picks any legal card at random. A real learner is expected to fall between the two. `just sample-standout` prints both.

Each row counts the verdicts that meet a threshold: the fewest points a play must certainly avoid or shed. Each play is judged afresh at each threshold, because the cards the moon guard lets a play be compared with depend on it. “Hands with at least one” includes the hands with two or more.

Casual stand-in, 20,800 plays of which 4,861 were forced:

| At least | Standouts | Per hand | Hands with at least one | Hands with two or more | Most in a hand | Duck under | Discard | Under a higher card | Held back by the moon |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 1,528 | 0.95 | 874 (55%) | 408 (26%) | 6 | 426 | 1,100 | 2 | 900 |
| 2 | 297 | 0.19 | 268 (17%) | 27 (2%) | 3 | 198 | 97 | 2 | 193 |
| **3** | **227** | **0.14** | **215 (13%)** | **12 (1%)** | **2** | **128** | **97** | **2** | **175** |
| 4 | 136 | 0.09 | 136 (8%) | 0 | 1 | 37 | 97 | 2 | 159 |
| 5 | 136 | 0.09 | 136 (8%) | 0 | 1 | 37 | 97 | 2 | 159 |
| 13 | 121 | 0.08 | 121 (8%) | 0 | 1 | 37 | 82 | 2 | 167 |
| 14 | 5 | 0.00 | 5 (0%) | 0 | 1 | 5 | 0 | 0 | 7 |

Random legal card, 20,800 plays of which 4,498 were forced:

| At least | Standouts | Per hand | Hands with at least one | Hands with two or more | Most in a hand | Duck under | Discard | Under a higher card | Held back by the moon |
|---|---|---|---|---|---|---|---|---|---|
| 1 | 783 | 0.49 | 555 (35%) | 170 (11%) | 6 | 214 | 566 | 3 | 331 |
| 2 | 122 | 0.08 | 112 (7%) | 10 (1%) | 2 | 97 | 22 | 3 | 58 |
| **3** | **79** | **0.05** | **77 (5%)** | **2 (0%)** | **2** | **54** | **22** | **3** | **51** |
| 4 | 37 | 0.02 | 37 (2%) | 0 | 1 | 12 | 22 | 3 | 42 |
| 5 | 37 | 0.02 | 37 (2%) | 0 | 1 | 12 | 22 | 3 | 42 |
| 13 | 32 | 0.02 | 32 (2%) | 0 | 1 | 12 | 17 | 3 | 43 |
| 14 | 1 | 0.00 | 1 (0%) | 0 | 1 | 1 | 0 | 0 | 4 |

“Held back by the moon” counts plays that met every other test and were declined because, with the card played or with every card it could be compared with, one seat could still take every penalty card. At a threshold of 3 that guard removes about three plays for every four it lets through. The guard asks the question for each compared card and no longer needs the learner to play last, so these tables differ a little from the first sample: at 3 the casual count went from 217 to 227.

**Default threshold: 3 points.** `CueThresholds.DEFAULT_STANDOUT_POINTS`.

- At 1, more than half of all hands earn at least one and a quarter earn two or more. Most are a single heart discarded, which is routine.
- At 3, a play stands out about once in seven or eight hands for a learner who plays well, and once in twenty for one who plays at random. It is the queen of spades shed or ducked, or three hearts or more ducked.
- At 4 and above every standout in the sample involves the queen of spades, and the count barely moves up to 13. Choosing 4 would make praise mean “the queen” and nothing else, in 8% of hands.
- Zero switches the cue off, as for the other thresholds.

**Rate limit: one praise line a hand.** `PraiseVoices.per_hand`. At 3 only 12 hands in 1,600 held a second standout, so the limit drops 12 of 227 praise lines, about 5%, and guarantees that no hand hears two, also when the hand is restarted or resumed. A wider limit, such as one in every N tricks, would change nothing measurable at this threshold. The cue itself is not limited: a second standout in a hand is still raised and may still be rewarded by the host.

With three variations each and praise in about one hand in eight, a bot repeats a line after about seventy hands of good play.

## Public remarks

Each of William, Emily and James has two wordings for each of four observations. That adds 4 × 3 × 2 = 24 lines to the 25 reasons and reactions and nine praise lines, for 58 before the strategist. The [dialogue file](../examples/play/character_lines.dialogue) holds the wording in each voice. Keys take the form `remark_void_1_james`.

| Occasion | Evidence | Slots |
|---|---|---|
| `void` | First failure to follow that suit by this seat | Seat, verb and led suit |
| `out` | Two spade leads settled without the queen | None |
| `alone` | One seat takes the fourth penalty card and still has them all | Winner |
| `landed` | The settled trick contains the queen of spades | Winner |

## The authored set

**Authored 2026-12-21, extended 2026-12-22.** These first 25 reason and reaction lines are the cues of `examples/play/character_lines.dialogue`, named `<key>_<speaker>`. They replace the drafts this section used to hold: the drafts read too much alike, so each was reworded into its character's [tone](#three-tones). Each is true in every position where its key can fire, and claims only what the key's evidence carries.

A slot in double braces is filled from the typed line by `CharacterLines.slots`: `card` and `Card` the card played, `suit` and `a_suit` the suit the reason is about in the plural and singular, `led` the suit led, `winning` and `Winning` the card now winning the trick, `count` the size of the suit as a word, `seat`, `Seat` and `seat_has` the seat that showed a void, `shown` the card that showed it, `margin` the lead in points. A capital letter marks the form that starts a sentence. A card is always worded with its article, “the eight of clubs”, so no line needs “a” or “an” before a rank. `seat_has` reads “you have” when the learner is the seat that showed the void. `margin` reads “1 point” or “11 points”. A cue is used only when the line supplies every slot it asks for. Otherwise the table says the fallback.

The first nine are the minimal set.

| # | Speaker | Key | Line |
|---|---|---|---|
| 1 | William | `reason_create_void` | “This is my only {{a_suit}}, so I’ll let it go. Remember the rule: once I have none left, I’m free to discard whenever {{suit}} are led.” |
| 2 | William | `reason_shorten_suit` | “I hold just {{count}} {{suit}}, so I’ll lead one of them. An empty suit lets a seat discard when it is led, and that is what I’m working toward.” |
| 3 | William | `reason_pass_short_suit` | “I passed every {{a_suit}} I held. I hoped to be rid of the suit.” |
| 4 | Emily | `reason_safe_low_lead` | “Every lower {{a_suit}} is played or in my hand. A higher one is still out. This lead cannot win the trick.” |
| 5 | Emily | `reason_flush_queen` | “The queen of spades is unplayed. I lead a spade below her. It cannot take a trick she falls on.” |
| 6 | Emily | `reason_avoid_shown_void` | “{{Seat}} played {{shown}} on a {{a_suit}} lead, so {{seat_has}} no {{suit}}. I lead another suit.” |
| 7 | James | `reason_duck_under` | “{{Winning}} has me beat, and for once I’m glad to lose. This one can’t win the trick.” |
| 8 | James | `reason_discard_queen` | “No {{led}} over here, so I get to throw one away. Guess which lady I’ve been dying to lose? Off she goes, the queen of spades.” |
| 9 | James | `reason_take_safe_trick` | “I’m last, and there’s no heart or queen of spades in this trick. Zero points. Even I can count that high. Mine.” |
| 10 | William | `reason_discard_queen` | “I have no {{led}}, so the rules let me discard. I’ll use that to part with the queen of spades. She can’t win a trick in a suit that isn’t hers.” |
| 11 | William | `reason_preserve_low` | “{{Winning}} is winning this trick. I’ll play the highest card I hold beneath it and keep what is lower for later. Low cards are worth saving.” |
| 12 | William | `reason_pass_danger` | “I passed the raised cards to keep lower ones I can slip under a winner.” |
| 13 | William | `reason_take_safe_trick` | “I’m the last to play, and nobody has put a heart or the queen of spades on this trick. Taking it costs me nothing, so I will.” |
| 14 | William | `reason_discard_high` | “I have no {{led}}, so I may discard. I’ll let go of {{card}}, the highest card I’m allowed to play. A discard can’t win the trick, so a high card can leave quietly.” |
| 15 | Emily | `reason_create_void` | “My only {{a_suit}}. Once it is gone, I may discard when {{suit}} are led.” |
| 16 | Emily | `reason_discard_queen` | “No {{led}}. I may discard. The queen of spades goes. She cannot win this trick.” |
| 17 | Emily | `reason_shed_high_spade` | “The queen of spades is unplayed. {{Card}} could take her. I have no {{led}}, so it goes now.” |
| 18 | Emily | `reason_take_safe_trick` | “Last to play. No heart and no queen of spades in the trick. It costs nothing. I take it.” |
| 19 | Emily | `reason_preserve_low` | “More than one of my cards loses to {{winning}}. I play the highest of them. The rest I keep.” |
| 20 | James | `reason_keep_queen` | “Yes, I’m the one stuck with the queen of spades. She stays put for now, so here’s something else instead.” |
| 21 | William | `cue_lead_change` | “That puts me in front by {{margin}}. Remember, in Hearts the lowest score is the one that leads.” |
| 22 | Emily | `cue_lead_change` | “I lead by {{margin}}.” |
| 23 | James | `cue_lead_change` | “Wait, I’m in the lead? By {{margin}}? Somebody check the sums.” |
| 33 | William | `reason_opening_club` | “I’ll play {{card}}, my highest club. Anyone holding a club must follow, so I can save my lower clubs for later.” |
| 34 | Emily | `reason_opening_club` | “First trick. {{Card}} is my highest club. I keep the lower ones.” |

Notes on safety, for whoever edits these:

- **No praise except through the standout judge.** None of these 25 lines says a play is good, best or clever. A reason is a preference or a fact, and the cue lines state the score only. James’s jokes are at his own expense. Praise has its own nine lines below and is requested only on a verdict of the [standout judge](narrative-events.md#the-standout-judge--v03). `tests/examples/character_lines_test.gd` searches every resolved reason and cue line for a word of judgment.
- **Line 1 and 15** say “free to discard” and “may discard”, not “free to play anything”: the first-trick rule can still bar a penalty card.
- **Line 3** says what was passed. It does not promise a void, and says why: the cards that arrive in the pass may hold that suit.
- **Line 4** is the card tracker’s deduction. It holds because every card of the suit not played and not in her hand is in another hand.
- **Line 5** says the queen has not been played. It does not say who holds her.
- **Lines 11 and 19** avoid “both” and a plural: one card or several may be lower.
- **Line 12** names no number of cards, since the pass size is the ruleset’s.
- **Lines 9, 13 and 18** name the heart and the queen of spades, not “no points”: under a ruleset that prices the queen at 0 the trick would hold her and still cost nothing.
- **Line 14** says “the highest card I’m allowed to play”: on the first trick a higher heart may be barred.
- **Line 6** names only the seat that showed the void and the card that showed it, both public.
- **Lines 21 to 23** fire only when the speaker leads alone and no weightier cue shares the beat.
- A reason line is planned only with every hand face up. With hands concealed no bot reason is requested at all, so no line can leak a hidden card.

## Strategist lines

Six reasons in three voices add 18 lines. The moderate set now has 43 reasons and reactions, nine praise lines and 24 remarks, or 76 cues. William explains, Emily counts and James jokes. All use at most the played card. The [dialogue file](../examples/play/character_lines.dialogue) holds the wording. The default teaching lineup never asks for these cues.

| Reason key | Factual basis | Voices | Availability |
|---|---|---:|---|
| `reason_try_moon` | The pass kept A♥ and the other honours for a possible attempt | 3 | Strategist |
| `reason_keep_control` | The seat aims for all fourteen penalty cards and no other seat has taken one | 3 | Strategist |
| `reason_abandon_moon` | Another seat took a penalty on the last trick, ending the attempt | 3 | Strategist |
| `reason_keep_stopper` | A heart stays in reserve against a possible moon | 3 | Strategist |
| `reason_pay_to_stop` | The play takes the lead for now with points at stake | 3 | Strategist |
| `reason_block_moon` | The last penalty stays out of the sole collector’s trick | 3 | Strategist |

## Three tones

The owner asked that each character have one tone, unlike the other two. All 76 lines are written to these.

| Character | Role | Tone |
|---|---|---|
| William | Patient teacher | Warm and measured. Full sentences. Explains, encourages and ties a play back to the lesson. |
| Emily | Card counter | Dry, exact and sparing. Short statements of fact in the present tense. Rarely an adjective. |
| James | Easygoing | Breezy, teasing and self-deprecating. Jokes at his own expense. |

In the example project each speaker also has a mark of its own on the balloon's name plate, a shape and a colour: a circle for William, a diamond for Emily, a triangle for James and a square for the table.

## The praise lines

**Authored 2026-12-21, as drafted.** The nine are cues of the same file, `praise_standout_<n>_<speaker>`. A praise line can follow any of the three cases the judge accepts, so each must be true for all three: the learner ducked under a card and left points already on the table to another seat, discarded a penalty card when void, or followed with the queen of spades under a higher spade.

| # | Speaker | Key | Line | True in every case? |
|---|---|---|---|---|
| 24 | William | `praise_standout_1` | “Nicely played. Those points are someone else’s now.” | Yes. |
| 25 | William | `praise_standout_2` | “Well done. That’s the kind of play that keeps points off your score.” | Yes. |
| 26 | William | `praise_standout_3` | “Good. I like that play.” | Yes. |
| 27 | Emily | `praise_standout_1` | “No points for you on that trick. Good.” | Yes. |
| 28 | Emily | `praise_standout_2` | “That trick costs you nothing. Efficient.” | Yes. |
| 29 | Emily | `praise_standout_3` | “Good. Do that again.” | Yes. |
| 30 | James | `praise_standout_1` | “Ooh, nice one.” | Yes. |
| 31 | James | `praise_standout_2` | “Okay, who’s been teaching you? That was good.” | Yes. |
| 32 | James | `praise_standout_3` | “Hey, that was sharp. I’d clap, but I’m holding cards.” | Yes. |

Lines 24, 26, 27 and 28 replace earlier drafts that claimed more than the judge proves: “the card to choose”, “I’d have played the same”, “Correct card” and “I counted that one through”. Each of the nine was checked against the three cases and against a concealed table:

| # | `duck_under` | `discard_penalty` | `under_higher` | Hands concealed |
|---|---|---|---|---|
| 24 | True. The alternative would have taken points already on the table, and the trick went to another seat. | True. The discarded card's points went with the trick. | True. The queen's 13 points went with the trick. | States only who took the trick, which is public. |
| 25 | True of the trick. | True. | True. | No claim about the hand. |
| 26 | An opinion. | An opinion. | An opinion. | No claim about the hand. |
| 27 | True. Every case needs the learner certainly not to take the trick. | True. A discard cannot win. | True. A higher spade was winning. | Public. |
| 28 | True, for the same reason. | True. | True. | Public. |
| 29 | True while a moon is out of reach, which the judge requires. | True. | True. | No claim about the hand. |
| 30, 31, 32 | An opinion. | An opinion. | An opinion. | No claim about the hand. |

None of the nine fails a case. What is left for the owner:

- **With hands concealed, any praise after a duck presumes a choice nobody saw.** No draft now says a bot knew the learner's cards. But in a duck nothing public shows that the learner held a higher card, so “Nicely played” from a bot still implies it. In the discard and under-a-higher-spade cases the play itself shows the choice. Three ways out: voice praise only with hands open, give the concealed lines to the table, or accept it as the characters' convention. A presenter knows the visibility it was set up with, so it can already choose.
- **“No points for you” and “costs you nothing” (27 and 28) are about penalty points.** Under a rule that rewards a card, such as a jack of diamonds bonus, the lines would need a second look. No such policy exists yet.
- **“I’m holding cards” (32)** is always true. A verdict needs the learner to have held two legal cards, so every seat still holds at least one after the trick.
- **The speaker may be the seat that just took the points.** The bots take turns whoever won the trick, so James can say “Ooh, nice one” after the learner's queen landed on him. That reads as good-natured from James and less so from Emily. The line carries the trick's cues, so an author can branch on who took the queen.

## What the owner still decides

1. ~~Whether unauthored bot lines are shown as table narration.~~ Decided 2026-12-21: they are, and the example project does it.
2. Whether a lead change and a tie stay at the full level only.
3. The thresholds for a major reversal and a comeback win, which are off until someone sets them from real matches.
4. The points left open on the praise drafts above.
5. The standout threshold of 3 points and the limit of one praise line a hand, both proposed from the sample.
6. Whether praise is voiced with hands concealed. As built, the bot whose turn it is says its line in both modes, and the line raises no card when hands are concealed.
