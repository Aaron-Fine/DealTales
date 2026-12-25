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


## What the pause at a table says about leaving it, where the host keeps
## the match as [method DuelSession.to_resume] gives it.
static func kept_note(stage: DuelStage) -> String:
	if stage.session.result() != null:
		return ""
	if stage.session.is_deal_over():
		return "If you leave, the match is kept. You go on with the next deal."
	return "If you leave, the match is kept. You go on from the start of this deal."
