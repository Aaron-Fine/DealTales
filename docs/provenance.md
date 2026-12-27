# Sources, names and reuse decisions

Created 2026-12-17 · Revised 2026-12-19 · Draft 0.3

## Project identity

[Aaron-Fine/DealTales](https://github.com/Aaron-Fine/DealTales) adopted the name DealTales and MPL-2.0 on 2026-12-17.

## Design references

| Source | Question for this project |
|---|---|
| [Trickster Hearts](https://www.trickstercards.com/help/hearts-rules/) | Can review and assistance vary independently? |
| [Cassino Card Game](https://apps.apple.com/us/app/cassino-card-game/id6831315341) | Can legal highlighting explain a multi-card capture? |
| [Cribbage Pro](https://www.cribbagepro.net/help/hand-grade-analysis.html) | Which score components are measured and which are estimates? |
| [AI Factory Gin Rummy](https://www.aifactory.co.uk/AIF_Games_GinRummy.htm) | Can two similarly skilled opponents prefer different lines? |
| [TricksterBots](https://github.com/TricksterCards/TricksterBots) and [RLCard](https://github.com/datamllab/rlcard) | Would offline comparisons justify maintaining an adapter? |
| [Simple Cards v2](https://github.com/twdoor/simple-cards-v-2) | Can four hands of `Card` buttons stay readable, keep keyboard focus sane and refuse a play without moving? |
| [Dialogue Manager 4](https://github.com/nathanhoad/godot_dialogue_manager) | Can a balloon we own show one keyed line and return input cleanly? |
| [Card3D](https://github.com/tdecker91/card3d) and [Dialogic](https://github.com/dialogic-godot/dialogic) | Passed over on 2026-12-19. See the [dependency decisions](plan.md#dependency-decisions--2026-12-19). Revisit Card3D if a 3D table is wanted. |

Reviewed at Simple Cards 2.15, commit `d931fdc`, and Dialogue Manager 4.3.0, commit `48d7f71`. Both are MIT. The standard deck art and font sit in Simple Cards' `examples/` folder, outside the add-on. Confirm the art's license before shipping it or draw replacements. See [Fonts](#fonts) for the font.

The first two are spike and v0.1 integration candidates. Pin and test exact revisions together, retain upstream notices and document asset licenses separately. The [dependency manifest](../dependencies.toml) records the pinned commits and licenses of both, and of GdUnit4 v6.2.3 and GDScript Toolkit 4.8.0, which are MIT development tools. None of them is committed to this repository. `just setup` copies each add-on with its upstream `LICENSE` file.

## Fonts

Reviewed 2026-12-19 from each upstream repository. All five use the SIL Open Font License 1.1, which permits bundling with software under another license. Atkinson Hyperlegible Next (Regular and Bold) and Source Serif 4 (Regular) are in `examples/fonts/`, unmodified, each beside its upstream license text. The [manifest](../dependencies.toml) records the commits and SHA-256 hashes. Source Serif 4 is the provisional dialogue font. The choice among the three dialogue candidates is still open, and `DIALOGUE_FONT` in `examples/shared/example_style.gd` is the one line to change.

| Role | Family | Upstream, revision reviewed | Reserved Font Name |
|---|---|---|---|
| Card indices, table and interface text | Atkinson Hyperlegible Next | [googlefonts/atkinson-hyperlegible-next](https://github.com/googlefonts/atkinson-hyperlegible-next), `7925f50` | None declared in `OFL.txt` |
| Dialogue and rules reference | Source Serif 4 | [adobe-fonts/source-serif](https://github.com/adobe-fonts/source-serif), tag `4.005R` | Source |
| Dialogue candidate, sans | Source Sans 3 | [adobe-fonts/source-sans](https://github.com/adobe-fonts/source-sans), `6ff242b` | Source |
| Dialogue candidate, sans | Lexend | [googlefonts/lexend](https://github.com/googlefonts/lexend), `7894f02` | RevReading Lexend |
| Scores, debug overlays, developer views | Intel One Mono | [intel/intel-one-mono](https://github.com/intel/intel-one-mono), tag `V1.5.0` | Intel |

- Dialogue has three candidates. Source Serif 4, Source Sans 3 and Lexend. Try each in the spike's balloon at the real box size and line length, then ship one.
- Keep each family in its own folder with the unmodified font files and the upstream license text. Record the exact release in the dependency manifest.
- Ship original files under their original names. Do not subset, rename or convert them. That keeps the Reserved Font Name condition out of play.
- Never offer the fonts for sale separately from the game.
- The original Atkinson Hyperlegible is also OFL 1.1 and is an acceptable substitute. Next adds weights and wider language coverage.
- Draw the four suit symbols as project-owned art. Do not rely on font glyphs for them. Done in `examples/shared/cards/suit_art.gd`, which draws the suits as polygons. The whole card face is drawn in the engine by `card_face.gd`, so the examples ship no deck image. Kenney’s CC0 Playing Cards Pack was considered and not used. Its faces are 64 pixel art with small indices, which read worse at the 96 by 134 card size.
- Do not ship `KarenFat.ttf` from Simple Cards' `examples/` folder. Its metadata names an author and carries no license, and no source was found.

## Traditional rules

Use [Pagat Hearts](https://www.pagat.com/reverse/hearts.html) as the preferred starting reference. Record the access date, variant choices and test IDs when specifying the game. Follow [Pagat’s policy](https://www.pagat.com/policy.html). Link to references and independently write mechanics, fixtures and teaching prose. Do not import source pages or illustrations.

Product descriptions are design references. No third-party code or art is included. For each rule variant record the source, access date, independent summary, variant choices and fixture IDs before implementing it.

Cassino, Cribbage and Gin Rummy were written from general knowledge and search excerpts, then held row by row against Pagat's pages on 2026-12-23. [Their page](duel-games.md#conventions) says for each rule whether it is Pagat's main text, a variation or a choice of ours. No page, printout or passage is kept in this repository.

## Hearts reference register

Reviewed 2026-12-18 via [Pagat’s Hearts index](https://www.pagat.com/reverse/hearts.html). These are design leads, not runtime dependencies. The stage indicates when to revisit each idea. Product descriptions do not establish that an implementation passes our tests.

| Stage | Reference | Technique or question |
|---|---|---|
| POC | [World of Card Games tutorial](https://worldofcardgames.com/how-to-play-hearts) | Time the explanation to the visible play. Keep the winning card visible while Emily compares clubs. |
| POC | [Pips practice hand](https://pips.club/hearts) | Let the learner advance. Reuse a fixed lesson for scene and tests. Restart is enough for now. |
| POC | [Trickster HeartsBot source](https://github.com/TricksterCards/TricksterBots/blob/HEAD/TricksterBots/Bots/Hearts/HeartsBot.cs) | Study tactical conditions and ordering. Write independent rules that emit reasons. |
| POC | [CardCouch](https://cardcouch.com/hearts) | Test named card controls and accessible play feedback independently of meshes. |
| MVP | [Hearts Online](https://hearts-game.online/) | Assign skill per opponent while keeping the same information limits. |
| MVP | [CardzMania](https://www.cardzmania.com/Hearts) and [Alan Hoyle](https://www.alanhoyle.com/hearts.html) | Document a single policy for first-trick points, breaking hearts, moon scoring and ties. Record alternate conventions separately. |
| MVP | [Trickster settings](https://www.trickstercards.com/help/hearts-rules/) | Separate review from suggestions. Start with the last trick only. |
| MVP | [Hardwood Hearts replay notes](https://www.hardwoodgames.com/blog/2026/10/23/b644/) | Preserve the initial deal and action order. Later, reconstruct a seat’s view without re-running today’s AI. |
| MVP | [CardGames.io](https://cardgames.io/hearts/) and [Hearts JD](https://cardsjd.com/hearts/) | Compare pacing and how players reach rules versus strategy guidance. |
| Later | [HeartsGame.com](https://www.heartsgame.com/) and [CardGames.club](https://www.cardgames.club/hearts/) | Test spade leads and defensive passing as preferences with counterexamples. |
| Later | Joe Andrews, *Win at Hearts* (1998 edition), cited by Pagat | Investigate moon defense, strip plays and endgames. Book not yet reviewed. |
| Later | [Ricketts House variant](https://www.alanhoyle.com/hearts-caltech.html) | Consider household conventions as narrative material after standard Hearts works. |
| Later | Hearts Wizard, listed by Pagat | Investigate review and statistics if accessible. Direct review unavailable. |

Keep seat switching, replay sharing, statistics and variant menus outside the MVP. Online multiplayer stays out of scope.

## Strategy of the two-player games

Read for the techniques of v0.4 on 2026-12-23. All pages below were read except two: HowStuffWorks answered with an empty page and the Cribbage Forum did not answer, so of those only the excerpts a search returned were read. The card-games.nz address now leads to its rules page. No text was copied. The techniques and their wording are ours. The form of Emily’s knock at gin and the first guess at its numbers come from “Knocking in the Game of Gin Rummy” by Maravich, Neller and Neller, the second paper, which also has the fading of helpful cards.

- **Cassino** — [Pagat](https://www.pagat.com/fishing/casino.html), [Nordic Card Games](https://nordiccardgames.com/fishing), [HowStuffWorks](https://entertainment.howstuffworks.com/how-to-play-casino.htm), [Wikipedia](https://en.wikipedia.org/wiki/Cassino_(card_game))
- **Cribbage** — American Cribbage Congress on [average hands and the board](https://cribbage.org/newsite/tips/chambers7.asp) and [positions](https://www.cribbage.org/NewSite/tips/chambers6.asp), [Cribbage Forum](http://www.cribbageforum.com/Mailbag5.htm), [Nobs](https://www.nobscribbage.com/strategy/board-position/), [Rare Pike on the play](https://rarepike.com/cribbage/pegging-strategy/), [Solitaired](https://solitaired.com/guides/cribbage-strategy)
- **Gin Rummy** — [GameColony](https://www.gamecolony.com/andr/gin/gin_strategies.html), Rare Pike on [discards](https://rarepike.com/gin-rummy/discard-strategy/) and [knocking](https://rarepike.com/gin-rummy/knocking-strategy/), [card-games.nz](https://card-games.nz/gin-rummy-strategy/), and two papers of the EAAI 2021 gin rummy challenge, [one](https://cdn.aaai.org/ojs/17827/17827-13-21321-1-2-20210518.pdf) and [two](https://cdn.aaai.org/ojs/17837/17837-13-21331-1-2-20210518.pdf)

Baiting the other side into a discard at gin was read about and is not built. What was tried and left out is in [the three games](duel-games.md#who-you-play-against).

## Release questions

Before importing or porting code, record upstream revision, file license, notices, modifications and distribution obligations. Track art, fonts, sound and dialogue separately. Write original instructions and dialogue.

The [US Copyright Office overview](https://www.copyright.gov/register/tx-games.html) is a starting point for distinguishing methods of play from authored expression. Earlier searches of coaching-related publications did not establish freedom to operate. Revisit applicable live claims for the actual shipping implementation through [USPTO search](https://www.uspto.gov/patents/search/patent-public-search), especially if introducing networked coaching or learned profiles. No legal clearance is claimed.

## Example sounds

Six unmodified Ogg clips from Kenney Vleugels’ Casino Audio 1.1 in Kenney Game Assets All-in-1 3.8.0 are [CC0](../examples/shared/casino/License.txt). The [manifest](../dependencies.toml) lists filenames and hashes. The Linux distribution includes the pack notice alongside the font notices. Pitch and volume changes happen at playback.
