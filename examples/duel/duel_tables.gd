# SPDX-License-Identifier: MPL-2.0
class_name DuelTables
extends RefCounted
## The table for each two-player game.


## A table for a match, not yet in the tree.
static func make(setup: DuelSetup) -> DuelStage:
	var stage: DuelStage = null
	match setup.rules.game:
		Duel.GameId.CRIBBAGE:
			stage = CribbageStage.new()
		Duel.GameId.GIN:
			stage = GinStage.new()
		Duel.GameId.CASSINO:
			stage = CassinoStage.new()
		_:
			push_error("There is no table for game %d." % setup.rules.game)
			return null
	stage.name = "Table"
	stage.setup = setup
	return stage
