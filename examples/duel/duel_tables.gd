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
		_:
			stage = CassinoStage.new()
	stage.name = "Table"
	stage.setup = setup
	return stage
