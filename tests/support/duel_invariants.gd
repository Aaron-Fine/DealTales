# SPDX-License-Identifier: MPL-2.0
class_name DuelInvariants
extends RefCounted
## Plays one generated match of a two-player game and checks at every
## step what must hold whatever was dealt. A run is named by its number:
## the number picks the game, its rules, the players and the moves.

const MOST_MOVES: int = 5000
## A seat with no character seldom melds, so its gin deals run out unfinished
## for ever. Such a run stops here with every step checked.
const AIMLESS_GIN_MOVES: int = 600


## Empty when the run held, else what broke with the moves that led there.
static func check_run(run: int) -> String:
	var random: DealRandom = DealRandom.from_seed(run * 7919 + 11)
	for _index: int in range(5):
		random.next_below(2)
	var id: Duel.GameId = Duel.games()[run % Duel.games().size()]
	var rules: DuelRules = DuelKit.rules(id)
	for option: DuelOption in rules.options():
		rules.choose(option.id, option.values[random.next_below(option.values.size())])
	var game: DuelGame = DuelKit.game_for(rules, run)
	# A seat with no character plays any legal move.
	var players: Array[DuelStrategy] = [null, null]
	for side: Duel.Seat in Duel.sides():
		var pick: int = random.next_below(4)
		if pick > 0:
			players[side] = DuelKit.strategy(id, pick as Duel.Character)
	var told: PackedStringArray = PackedStringArray()
	game.deal_next()
	var moves: int = 0
	while not game.is_match_over():
		moves += 1
		if id == Duel.GameId.GIN and players.has(null) and moves > AIMLESS_GIN_MOVES:
			return ""
		if moves > MOST_MOVES:
			return _failed(run, id, rules, "the match does not end", told)
		if game.is_deal_over():
			game.deal_next()
			told.append("deal %d" % game.deal_number)
		var commits: int = told.size()
		var problem: String = _step(game, players[game.to_act()], random, told)
		if problem.is_empty() and told.size() == commits:
			problem = "the step stopped on an engine error"
		if not problem.is_empty():
			return _failed(run, id, rules, problem, told)
	var best: int = maxi(game.scores[0], game.scores[1])
	var target: int = rules.value(&"target")
	if best < target or (id == Duel.GameId.CRIBBAGE and best != target):
		return _failed(run, id, rules, "ended at %s" % str(game.scores), told)
	return ""


static func _step(
	game: DuelGame, player: DuelStrategy, random: DealRandom, told: PackedStringArray
) -> String:
	var side: Duel.Seat = game.to_act()
	var legal: Array[DuelMove] = game.legal_moves()
	var problem: String = _listed_problem(game, legal)
	if not problem.is_empty():
		return problem
	var move: DuelMove = legal[random.next_below(legal.size())]
	if player != null:
		var earlier: String = game.view(side).fingerprint()
		var choice: DuelChoice = player.choose(game.view(side))
		move = choice.move
		if choice.reason == &"" or choice.why.is_empty():
			return "a character gave no reason for %s" % move.fingerprint()
		if not game.check(side, move).allowed or game.view(side).fingerprint() != earlier:
			return "an illegal choice, or one that changed the table: %s" % move.fingerprint()
	return _commit_problem(game, side, move, told)


static func _listed_problem(game: DuelGame, legal: Array[DuelMove]) -> String:
	if legal.is_empty():
		return "no legal move in phase %s" % game.phase
	for each: DuelMove in legal:
		if not game.check(game.to_act(), each).allowed:
			return "a listed move is refused: %s" % each.fingerprint()
		if game.check(Duel.other(game.to_act()), each).allowed:
			return "the other side may move out of turn"
	return ""


static func _commit_problem(
	game: DuelGame, side: Duel.Seat, move: DuelMove, told: PackedStringArray
) -> String:
	var scores: Array[int] = game.scores.duplicate()
	told.append("%d %s" % [side, move.fingerprint()])
	var events: Array[DuelEvent] = game.commit(side, move)
	if events.is_empty():
		return "a legal move told of nothing"
	for each: Duel.Seat in Duel.sides():
		if game.scores[each] < scores[each]:
			return "a score went down"
	return cards_problem(game)


## Every card is somewhere and none is in two places.
static func cards_problem(game: DuelGame) -> String:
	var cards: Array[PlayingCard] = game.all_cards()
	var seen: Dictionary[StringName, bool] = {}
	for card: PlayingCard in cards:
		seen[card.id] = true
	if cards.size() != 52 or seen.size() != 52:
		return "%d cards, %d different" % [cards.size(), seen.size()]
	return ""


static func _failed(
	run: int, id: Duel.GameId, rules: DuelRules, problem: String, told: PackedStringArray
) -> String:
	return (
		"DUEL RUN %d FAILED: %s\n  game %s rules %s\n  %s"
		% [run, problem, Duel.GAME_KEYS[id], str(rules.to_data()), "\n  ".join(told.slice(-24))]
	)
