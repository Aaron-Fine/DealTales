# DealTales

Created 2026-12-17 · Revised 2026-12-23 · Draft 0.5

DealTales is a Godot add-on for learning traditional card games through play, built to run as a mini-game inside a host story. The games are played with the other hands face down, as at a real table. In a short face-up Hearts lesson, opponents explain their own choices, the table shows which rules apply, and the characters react to the result.

## Project status

Four games can be played: Hearts, Cassino, Cribbage and Gin Rummy. The last three are new in v0.4, each a whole match against one of three characters, with [their conventions](docs/duel-games.md), checked against Pagat. Hearts is a full hand or match against three bots who play in three different ways and say why, with the rules explained as they come up, the other hands face down as at a real table or face up, and every rule policy selectable. Start with the [delivery plan](docs/plan.md). A throwaway spike came first, to find out whether one taught trick is worth playing. The rules, strategies and lesson session are typed GDScript under `addons/dealtales/` and run headlessly against fake ports. The first table uses Simple Cards v2 and the first lines use Dialogue Manager 4, both behind ports so the add-on depends on neither. See [Run it](#run-it) and the [development guide](docs/tooling.md). The [native desktop jobs](docs/tooling.md#native-windows-and-macos) produce Windows and macOS test packages as Actions artifacts. Watching a new learner play is still to do.

## Run it

For the Linux recipes you need Linux x86_64, Git, Python 3.11 or later, [just](https://github.com/casey/just) and Godot 4.7.2 on `PATH` as `godot-4.7.2`. `python3 tools/dev.py fetch-godot DIR` downloads and checks that build. `just setup` fetches the pinned add-ons and imports the project.

```sh
just setup        # once per checkout
just verify       # lint, load every script and scene, run the headless tests
just play         # the four games
just play-hand    # straight to a full hand of Hearts under the standard rules, the other hands face down
just play-lesson  # the lesson: one face-up Hearts trick
just play-host    # a short host story that starts the lesson and reacts to its result
just play-story   # a snowed-in evening around a match of Cribbage
```

**The first screen** shows the four games with your results. Left and Right choose, Enter opens, and Esc goes back one step. Press L or click the highlighted shortcut to learn one Hearts trick. When a match is waiting, that shortcut resumes a saved game from the start of the deal or the next Hearts hand. The lesson is always available in the Hearts menu. At a table it pauses first. Results, settings, the lessons you have had and a match you left are kept in one file in Godot's user folder.

**Practice & progress** on the first screen offers Hearts passing, Cassino captures, Cribbage discards and pegging, and Gin knock decisions. The existing counting and Gin discard exercises remain in their lobbies. Practice has no effect on match statistics. Choose Your progress for a per-game view of solo and assisted play, a suggested next goal and a direct link to the relevant drill.

**Before you commit**, the table can preview which suits you would empty in Hearts, points in a Cassino capture, the estimated hand and crib value of your Cribbage discard, and unseen cards that could complete gin. The estimates use only information available to you. Clean mode hides the previews.

**At a table** press G for a hint. Ask again for the idea, then for the recommendation. A still gives the answer immediately. N opens a notebook of public plays. After scoring, open it for a turning point with the information available at the time and the subsequent outcome. These are teaching suggestions, not proof of an optimal play. The pause menu also offers the notebook and, on eligible turns, hints.

**Writing a visual novel?** Run `python3 tools/dev.py host-kit ../dealtales.zip` to prepare the rules, tables and assets for another Godot project. Duplicate the [encounter resource](examples/host/station_game.tres) and follow the [chapter integration guide](docs/visual-novel.md). The same host works with all four games.

**Pause.** Esc at any table stops the game and offers Resume, Settings, Rules and Leave. It also says whether the match is kept when you leave. After the last deal of a match, and in the one-trick lesson, Esc leaves at once. R asks before it deals again once you have played or passed a card.

**Settings for every game.** Open them from the first screen, from the page of a two-player game or with O at any table. “How much help” sets the whole table: Guided shows everything, Standard leaves out the map of the cards and the rules in the corners, and Clean leaves the cards, the scores and whose turn it is, with the buttons folded into one (press ?). Each helper also has a row of its own. Sound, motion and speed are beside them. A change shows at once.

**Cassino, Cribbage and Gin Rummy.** Pick an opponent, the length and the rules, then “New match”. The buttons at the side name the moves you can make and take the keys 1 to 9. A asks what Emily would do with your cards, H opens the rules, C sets how much is said, F the speed, R deals the hand again after asking. Cribbage also has practice in counting hands and a story, “The last train”: a match against William on his grandfather’s board, which you can put away and take out another day. Gin Rummy has practice in discarding: a turn out of a real deal, a hint if you want one, and what Emily would let go and why.

**Hearts** has a menu of its own. It takes Up, Down and Enter or the pointer. When a longer match was left between two hands, its first entry goes on with it. The next two entries start a hand. “Play a normal hand” is the ordinary game: the other hands are face down and you see only your own cards. “Play with hands face up” shows every hand, so the table can explain each play. Both use the rules and the sitting chosen in the settings and differ in nothing else. The code and the other documents call the two modes concealed and open.

**A full hand.** You play one seat against three bots. Left and Right or the pointer choose a card. Home and End jump to the ends of the hand. Enter, Space or a click plays it. Cards you may play stand up with a gold edge and a pointer mark. The rest are veiled, and choosing one says which rule stops it. When the hand opens with a pass, Enter or a click chooses a card or puts it back, and P or the button passes the three you chose. S skips the other seats’ cards until your next turn. F switches between normal and fast. R deals the same hand again. Enter on the score goes on to the next hand, or plays again after the last. The table shows the hand number, the pass, whether hearts are broken, the seed of the deal and every rule that differs from the standard.

**The table talks.** A rule is explained the first time it matters, the bots say why they play a card, and now and then one of them praises a play of yours. Such a line stands in a balloon between the trick and your cards with its speaker named: William the patient teacher, Emily the card counter, James the easygoing one, or the table itself. The cards a line is about are raised. Enter, Space or a click goes on. The small buttons along the top, each with its key, are yours at any moment: A says what Emily would do with your cards and why, T shows the last trick again, or all thirteen once the hand is scored, H opens the rules of this match with a worked example for each, O opens the settings, C steps how much is said (full, off, rules only) and S skips the talk and the other seats’ cards until your next turn. In a normal hand, with the other hands face down, no bot explains a play, since that would speak of cards you cannot see.

**Hearts settings.** One row per setting of `HeartsSettings.catalog()`: Up and Down choose a row, Left and Right change it, Shift or Page Up and Page Down step a number by ten. The other column sets the length of the match, the speed, how much the table says, whether the bots play in three ways or all alike, how many points a play must save to be praised, and the seed. “Rules reference” in the menu shows the rules as these settings make them. Leave the seed empty for a random deal, or type the seed a table showed to play that deal again. Whether the other hands are face down or face up is not a setting: the menu entry decides it, and so do the two play buttons at the foot of this screen. A combination the rules cannot play says why and cannot be started. Three buttons under the rules fill in a named set: a short match, no passing, or hearts at any time. The first screen keeps your choices, all but the seed.

**Your own look.** One `TableSkin` resource changes the cards, the characters, the room and the names. See [using it](docs/using-it.md#give-it-your-own-look).

**Two host stories.** “One trick” starts the lesson and reacts to its result. “A whole hand” plays a match of two hands: after the first it frees the table, keeps the score sheet as plain data, chooses its next line from what happened in the hand, and resumes the match from the data when you choose to play on.

In the lesson, Space, Enter or a click advances a line. Arrow keys or the pointer choose a card and Enter or a click plays it. Every visit deals another trick. R starts the same one again. M mutes the sound. V reduces motion: cards move at once and the flight, deal, sparks and shake are left out. Both settings carry between the host story and the lesson.

Cards fly to the trick, the taker’s count runs up and the table plays card and chip sounds. All of it is presentation under `examples/shared/fx/`. The rules, the session and what a test reads do not depend on it. The sounds are six CC0 clips from Kenney’s Casino Audio in `examples/shared/casino/`. See [provenance](docs/provenance.md#example-sounds).

`just screenshot` plays the menu, the lesson, both host stories, six full hands and a match of each other game by script on a virtual display and saves checkpoints to `build/screenshots/`. `just test-scenes` runs the scene tests on the same kind of display. `just export-play` plays the same scripts in the exported build. `just export-linux` builds `build/linux/DealTales.x86_64` once the export templates are installed with `python3 tools/dev.py fetch-templates`.

## Three pillars

- **Gameplay** — Hearts, Cassino, Cribbage and Gin Rummy under documented rules with reproducible deals.
- **Teaching** — A casual player saves a low card. An experienced player plans for the next trick. Each speaks from their own perspective while the learner sees the whole table.
- **Narrative** — Give writers separate cues for a strong decision, a lucky break and a reversal. A character can recognize a lesson that the player later puts to use.

## Reading guide

- [Scope and acceptance](docs/requirements.md) defines what a player should experience.
- [Architecture decisions](docs/architecture.md) outlines ownership of rules, knowledge and save data, and the two ports a host plugs into.
- [Hearts rules](docs/rules.md) connects typed settings to legality, scoring and explanations.
- [Cassino, Cribbage and Gin Rummy](docs/duel-games.md) lists their conventions, sources and code.
- [Teaching profiles](docs/teaching.md) maps capabilities to the four games.
- [Narrative events](docs/narrative-events.md) defines cues a writer can use safely.
- [Use it in your own game](docs/using-it.md) says what to copy, how to start a match and how to add a rule or a game.
- [Content bill](docs/content-bill.md) counts the lines the teaching MVP can say and proposes how many to author.
- [Development environment](docs/tooling.md) describes the CLI, CI and optional tools. See [AGENTS.md](AGENTS.md) for coding agent guidance.
- [Verification and risks](docs/verification.md) lists experiments in implementation order.
- [Sources and reuse](docs/provenance.md) records references, dependencies and release checks.

## First scene

William leads a club. Emily has two ways to duck the trick. She plays the higher club and explains why she keeps the three. You have two clubs too. Can you tell who will take the queen of spades before James acts? [Play through the fixture on paper](docs/teaching.md).

Success means the learner can transfer that reasoning to a fresh deal. A win on the practice hand is weak evidence of learning.

## License

DealTales is licensed under the [Mozilla Public License 2.0](LICENSE). See [contribution and licensing notes](CONTRIBUTING.md).
