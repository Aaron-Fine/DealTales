# SPDX-License-Identifier: MPL-2.0
class_name Duel
extends RefCounted
## The words every two-player game shares: who sits where, who the
## opponent is and which games there are.

## The two sides of the table. Also the index of a score.
enum Seat { LEARNER = 0, OPPONENT = 1 }

enum GameId { CASSINO = 1, CRIBBAGE = 2, GIN = 3 }

## Who sits opposite. The same three characters as at the Hearts table,
## playing with the same habits: James plays by feel, William plans ahead
## and Emily counts cards.
enum Character { JAMES = 1, WILLIAM = 2, EMILY = 3 }

const SIDE_COUNT: int = 2
const GAME_KEYS: Dictionary[GameId, StringName] = {
	GameId.CASSINO: &"cassino",
	GameId.CRIBBAGE: &"cribbage",
	GameId.GIN: &"gin",
}
const GAME_NAMES: Dictionary[GameId, String] = {
	GameId.CASSINO: "Cassino",
	GameId.CRIBBAGE: "Cribbage",
	GameId.GIN: "Gin Rummy",
}
## What a character's authored lines are filed under, whatever it is called.
const CHARACTER_KEYS: Dictionary[Character, StringName] = {
	Character.JAMES: &"james",
	Character.WILLIAM: &"william",
	Character.EMILY: &"emily",
}
const CHARACTER_NAMES: Dictionary[Character, String] = {
	Character.JAMES: "James",
	Character.WILLIAM: "William",
	Character.EMILY: "Emily",
}


static func sides() -> Array[Seat]:
	return [Seat.LEARNER, Seat.OPPONENT]


static func games() -> Array[GameId]:
	return [GameId.CASSINO, GameId.CRIBBAGE, GameId.GIN]


static func characters() -> Array[Character]:
	return [Character.JAMES, Character.WILLIAM, Character.EMILY]


static func other(side: Seat) -> Seat:
	return Seat.OPPONENT if side == Seat.LEARNER else Seat.LEARNER


static func character_name(character: Character) -> String:
	return CHARACTER_NAMES[character]
