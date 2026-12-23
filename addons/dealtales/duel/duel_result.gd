# SPDX-License-Identifier: MPL-2.0
class_name DuelResult
extends RefCounted
## How a match ended, for the host that started it.

var game: Duel.GameId = Duel.GameId.CRIBBAGE
var opponent: Duel.Character = Duel.Character.JAMES
var winner: Duel.Seat = Duel.Seat.LEARNER
var scores: Array[int] = [0, 0]
var deals: int = 0
var seed_value: int = 0
## Every reaction key of the match, in order: what a story can build on.
var cues: Array[StringName] = []


func learner_won() -> bool:
	return winner == Duel.Seat.LEARNER
