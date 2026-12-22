# Beyond the MVP: Hearts finished, then the other games

Created 2026-12-22 · Revised the same day with the panel's rulings

Owner's direction, 2026-12-22: polish the MVP, then add features one at a time. Finish Hearts with full open and hidden playthroughs and every strategy defined in [teaching](../../teaching.md). Add a few strategies from the literature. Then add the other games, one stage at a time. Keep the full unit run under five minutes, prune the worst fifth of the tests at each milestone, and use a judging panel to unblock decisions and to keep playability and overall quality in view.

## Stage A · Cycle time
Run the headless suites in parallel shards. Baseline: 707 tests, 5 min 1 s, one process. Prune about a fifth, guarded by a mutation probe: a set of deliberate rule breaks that must be caught both before and after.

## Stage B · Polish
Chosen by the panel from the running game.

## Stage C · Hearts strategy
Gaps today: no bot tries for the moon, none notices or stops one, none reads the match score, and passing ignores the queen's guards below four spades.

| Tactic | Condition the seat can know | Action |
|---|---|---|
| Shoot the moon | Whole-hand estimate: long suit headed by top honours, top hearts, queen covered. Abandon once another seat takes a penalty card. | Pass losers, win tricks on purpose, keep hearts from the top. |
| Stop the moon | One seat has taken every penalty card so far and at least a set number of points. | Keep a heart stopper, win a heart trick cheaply, or put a heart on another seat's trick. |
| Guard the queen | Queen held with three or more lower spades. | Keep her and pass no spade below her. |
| Read the score | One seat has the clear low total in a match. | Prefer giving points to that seat when a discard can choose. |
| High cards early | Suit first led, few cards of it seen, no void shown. | Win the first round of a side suit with the high card. |

Each is a preference stated with its reason, from the seat's own view only. A fourth profile, the strategist, carries them. The three existing profiles stay as they are.

## Stage D–F · Cassino, Cribbage, Gin Rummy
Each game goes through the same steps: written convention with sources, headless rules with fixtures and generated games, bots with reasons, a table for open and hidden play, rules page and teaching lines, menu entry. Nothing is shared between games until two of them need the same thing.

## Rules that hold throughout
No code under `addons/dealtales/` references a plug-in. No concealed card reaches a port. A bot decides from its own observation. Legality comes from the one evaluation. Every reason voiced is true of the position.

## Panel rulings · 2026-12-22

Three seats judged the running game separately: a new player and designer, a strong card player and teacher, and Astra. Fun scored 4, 5 and 7 of 10.

| Question | Ruling | Why |
|---|---|---|
| Hidden play is nearly silent | Public remarks during play, and a review the learner opens after scoring | Two seats of three. The third wanted the review deferred until N02 said so, so N02 is amended first. |
| Freeze the teachers? | No. Correct positional and tracking, keep casual pinned | They pass low hearts and keep high clubs. A true reason for a poor play still teaches it. |
| Which strategies stay | Only those that win in duplicate matches | All three seats asked for this proof. |
| Order of games | Cassino, Cribbage, Gin Rummy, as planned | Two seats leaned to Cribbage, mildly. The owner's plan has a reason for Cassino. |
| Watch a learner first | Still open | All three asked for it. It needs a person. |

### Conditions for the strategist

"Loser" means: of a suit's top three held, a higher card is outstanding.

| Tactic | Condition |
|---|---|
| Try the moon | After the exchange: a suit of six or more headed by A K, or seven or more by A Q J. The ace of hearts with at most one heart loser. The queen held with the ace, the king or three lower spades, or both the ace and king without her. At most one other loser. |
| Abandon | Another seat has won a trick with a penalty card in it. |
| Moon alert | One seat holds every penalty taken: the queen and three hearts, or six hearts. Keep the last heart stopper. |
| Pay to stop | The queen and five hearts, or eight hearts. Pay up to four points. Take the queen only at ten hearts. |
| Heart stopper | Lower hearts held at least equal the higher hearts outstanding. |
| Never complete a moon | The trick must go to the sole holder and the card is the last penalty. |
| High card early | Clubs or diamonds, first round, no penalty in the trick, no void shown, eight or more of the suit outstanding. |
| Read the score | Totals differ by ten or more. The trick fixes who receives, so the choice is only whether to discard the penalty now. |
| Do not end the match | The discard would take its recipient to the target while this seat is not lowest. |

These are starting values. The arena decides.

Sources: [Wikibooks](https://en.wikibooks.org/wiki/Card_Games/Hearts/Strategy), [World of Card Games](https://worldofcardgames.com/hearts-card-game-strategy-tips), its [low-man passing page](https://worldofcardgames.com/hearts-card-game-passing-strategy-low-man), [cardsjd strategy](https://cardsjd.com/hearts/strategy/) and [moon](https://cardsjd.com/blog/hearts-shoot-the-moon.html) pages, [larrylean99’s general strategy](https://www.oocities.org/larrylean99/hearts/generalstrategy.html), a [Board Game Arena thread](https://forum.boardgamearena.com/viewtopic.php?p=30500), and N. Sturtevant's [Hearts page](https://webdocs.cs.ualberta.ca/~nathanst/hearts.html). Read 2026-12-22. They disagree on moon length, on when to drop the queen and on whether to try the moon at all.
