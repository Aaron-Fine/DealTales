# Sources, names and reuse decisions

Created 2026-12-17 · Revised 2026-12-18 · Draft 0.2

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
| [Card3D](https://github.com/tdecker91/card3d) | Can the table display four readable hands and restore rejected actions? |
| [Dialogic](https://github.com/dialogic-godot/dialogic) | Can authored lines control highlights and return focus safely? |

Both are POC integration candidates. Pin and test exact revisions together, retain upstream notices and document asset licenses separately.

## Traditional rules

Use [Pagat Hearts](https://www.pagat.com/reverse/hearts.html) as the preferred starting reference. Record the access date, variant choices and test IDs when specifying the game. Follow [Pagat’s policy](https://www.pagat.com/policy.html). Link to references and independently write mechanics, fixtures and teaching prose. Do not import source pages or illustrations.

Product descriptions are design references. No third-party code or art is included. For each rule variant record the source, access date, independent summary, variant choices and fixture IDs before implementing it.

## Release questions

Before importing or porting code, record upstream revision, file license, notices, modifications and distribution obligations. Track art, fonts, sound and dialogue separately. Write original instructions and dialogue.

The [US Copyright Office overview](https://www.copyright.gov/register/tx-games.html) is a starting point for distinguishing methods of play from authored expression. Earlier searches of coaching-related publications did not establish freedom to operate. Revisit applicable live claims for the actual shipping implementation through [USPTO search](https://www.uspto.gov/patents/search/patent-public-search), especially if introducing networked coaching or learned profiles. No legal clearance is claimed.
