# SPDX-License-Identifier: MPL-2.0
class_name CassinoMatch
extends RefCounted

enum Length { ONE_ROUND, TO_21 }

var current: CassinoRound
var totals: Array[int] = [0, 0]
var winner: int = -1
var _random: DealRandom
var _length: Length


static func start(
	seed_value: int,
	length: Length = Length.ONE_ROUND,
	settings: CassinoRuleset = CassinoRuleset.new()
) -> CassinoMatch:
	if settings == null or not Length.values().has(length):
		return null
	var rules: CassinoRulesSnapshot = settings.snapshot()
	if rules == null:
		return null
	var game: CassinoMatch = CassinoMatch.new()
	game._random = DealRandom.from_seed(seed_value)
	game._length = length
	game.current = CassinoRound.new(game._random, 1, rules)
	return game


## Score exactly once and deal the next round if needed.
func advance() -> CassinoScore:
	if winner != -1 or not current.finished:
		return null
	var score: CassinoScore = CassinoScore.new(current.state)
	for seat: int in 2:
		totals[seat] += score.points[seat]
	if totals[0] != totals[1] and (_length == Length.ONE_ROUND or maxi(totals[0], totals[1]) >= 21):
		winner = 0 if totals[0] > totals[1] else 1
	else:
		current = CassinoRound.new(_random, 1 - current.dealer, current.state.rules)
	return score
