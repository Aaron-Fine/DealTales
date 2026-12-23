# SPDX-License-Identifier: MPL-2.0
class_name CassinoMoves
extends RefCounted
## Asks the rules themselves what a side could do from what it sees. A
## private game is set up from the view alone, so a strategy and the
## session can never disagree about what is legal and no hidden card is
## needed to answer.


static func of(seen: CassinoView) -> Array[DuelMove]:
	return _table(seen).legal_moves()


## The table as this side would see it after the move.
static func after(seen: CassinoView, move: DuelMove) -> CassinoView:
	var game: CassinoGame = _table(seen)
	game.play_out(move)
	return game.view(seen.side) as CassinoView


static func _table(seen: CassinoView) -> CassinoGame:
	var rules: DuelRules = CassinoGame.default_rules()
	rules.choose(CassinoGame.PICTURES, 1 if seen.takes_all_pictures else 0)
	rules.choose(CassinoGame.SWEEPS, 1 if seen.counts_sweeps else 0)
	var game: CassinoGame = CassinoGame.new(rules, 0)
	game.set_table(seen)
	return game
