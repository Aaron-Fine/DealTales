# SPDX-License-Identifier: MPL-2.0
class_name DuelKit
extends RefCounted
## Everything that belongs to one of the two-player games, by its ID: the
## one place that knows which classes play which game.


static func rules(game: Duel.GameId) -> DuelRules:
	match game:
		Duel.GameId.CASSINO:
			return CassinoGame.default_rules()
		Duel.GameId.GIN:
			return GinGame.default_rules()
		Duel.GameId.CRIBBAGE:
			return CribbageGame.default_rules()
	_unknown(game)
	return null


static func game_for(match_rules: DuelRules, seed_value: int) -> DuelGame:
	match match_rules.game:
		Duel.GameId.CASSINO:
			return CassinoGame.new(match_rules, seed_value)
		Duel.GameId.GIN:
			return GinGame.new(match_rules, seed_value)
		Duel.GameId.CRIBBAGE:
			return CribbageGame.new(match_rules, seed_value)
	_unknown(match_rules.game)
	return null


## How one of the three characters plays a game, for a host to change.
static func profile(game: Duel.GameId, character: Duel.Character) -> DuelProfile:
	match game:
		Duel.GameId.CASSINO:
			return CassinoTechniques.profile(character)
		Duel.GameId.GIN:
			return GinTechniques.profile(character)
		Duel.GameId.CRIBBAGE:
			return CribbageTechniques.profile(character)
	_unknown(game)
	return null


static func strategy(game: Duel.GameId, character: Duel.Character) -> DuelStrategy:
	return DuelPlanner.new(profile(game, character))


static func outlook(game: Duel.GameId, view: DuelView) -> DuelOutlook:
	match game:
		Duel.GameId.CASSINO:
			return CassinoOutlook.new(view as CassinoView)
		Duel.GameId.GIN:
			return GinOutlook.new(view as GinView)
		Duel.GameId.CRIBBAGE:
			return CribbageOutlook.new(view as CribbageView)
	_unknown(game)
	return null


static func judge(game: Duel.GameId) -> DuelJudge:
	match game:
		Duel.GameId.CASSINO:
			return CassinoJudge.new()
		Duel.GameId.GIN:
			return GinJudge.new()
		Duel.GameId.CRIBBAGE:
			return CribbageJudge.new()
	_unknown(game)
	return null


## A new game must be named in every function here. One that is missing says
## so and does not come up as another game.
static func _unknown(game: Duel.GameId) -> void:
	push_error("DuelKit has no classes for game %d." % game)


## What this side would do, as a sentence about [param who]: "Lay away the
## two of clubs and the nine of hearts."
static func advice_text(choice: DuelChoice) -> String:
	var move: DuelMove = choice.move
	var card: String = HeartsRuleText.card_phrase(move.card) if move.card != null else ""
	var words: String = ""
	match move.kind:
		CribbageGame.LAY_AWAY:
			words = "Lay away %s." % DuelText.list(move.cards)
		CribbageGame.PLAY:
			words = "Play %s." % card
		CribbageGame.COUNT:
			words = "It is worth %d." % move.amount
		GinGame.PASS:
			words = "Pass."
		GinGame.STOCK:
			words = "Draw from the stock."
		GinGame.DISCARD:
			words = "Discard %s." % card
		GinGame.KNOCK:
			words = "Knock, and discard %s." % card
		CassinoGame.TRAIL:
			words = "Leave %s on the table." % card
		CassinoGame.BUILD:
			words = "Build %d with %s." % [move.amount, card]
	if not words.is_empty():
		return words
	# Gin takes the card on the pile, Cassino takes cards with one.
	if move.card == null:
		return "Take the card on the pile."
	if move.cards.is_empty():
		return "Take the build with %s." % card
	return (
		"Take %s%s with %s."
		% [DuelText.list(move.cards), " and the build" if not move.builds.is_empty() else "", card]
	)
