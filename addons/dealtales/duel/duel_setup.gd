# SPDX-License-Identifier: MPL-2.0
class_name DuelSetup
extends RefCounted
## What a host chooses before a match: the game and its rules, who sits
## opposite, what is shown and how much is said.

var rules: DuelRules
var seed_value: int = 1
var opponent: Duel.Character = Duel.Character.JAMES
## What the host calls that character, or nothing for the usual name. The
## play and the lines stay the character's own.
var opponent_name: String = ""
## How the opponent plays, or null for the character's own way. It is not
## part of [method to_data], since it may hold a host's own code: a host
## that sets one sets it again after reading a setup back.
var opponent_profile: DuelProfile
## True to show both hands, so the other side can explain itself.
var face_up: bool = false
var commentary: Commentary.Level = Commentary.Level.FULL
## Lessons the learner has already had. They are not given again.
var introduced: Array[StringName] = []
## Where to go on from, or null for a new match.
var mark: DuelMark


static func of(game: Duel.GameId, seed_number: int) -> DuelSetup:
	var setup: DuelSetup = DuelSetup.new()
	setup.rules = DuelKit.rules(game)
	setup.seed_value = seed_number
	return setup


func name_of_opponent() -> String:
	return opponent_name if not opponent_name.is_empty() else Duel.character_name(opponent)


## The setup that goes on from here, as plain data a host can store.
func to_data() -> Dictionary:
	var data: Dictionary = {
		"schema": 1,
		"game": int(rules.game),
		"rules": rules.to_data(),
		"seed": str(seed_value),
		"opponent": int(opponent),
		"face_up": face_up,
		"commentary": int(commentary),
		"introduced": introduced.map(func(key: StringName) -> String: return String(key)),
	}
	if not opponent_name.is_empty():
		data["opponent_name"] = opponent_name
	if mark != null:
		data["mark"] = {
			"state": mark.random_state,
			"scores": mark.scores.duplicate(),
			"dealer": int(mark.dealer),
			"deal": mark.deal_number,
		}
	return data


## Reads stored data back. Returns null when any of it is of the wrong kind
## or outside what the rules allow. Nothing is repaired. A rule option the
## data does not name was added later and takes its usual value, so an older
## match can still be played on.
static func from_data(data: Dictionary) -> DuelSetup:
	var game: int = _whole(data.get("game"))
	if _whole(data.get("schema")) != 1 or not Duel.GAME_KEYS.has(game):
		return null
	var setup: DuelSetup = DuelSetup.of(game as Duel.GameId, 1)
	if not setup._read_rules(data.get("rules")) or not setup._read_choices(data):
		return null
	if data.has("mark"):
		setup.mark = _read_mark(data.get("mark"))
		if setup.mark == null or setup.mark.scores.max() >= setup.rules.value(&"target"):
			return null
	return setup


func _read_rules(stored: Variant) -> bool:
	if not stored is Dictionary:
		return false
	var values: Dictionary = stored
	for option: DuelOption in rules.options():
		var key: String = String(option.id)
		if values.has(key) and not rules.choose(option.id, _whole(values.get(key))):
			return false
	return true


func _read_choices(data: Dictionary) -> bool:
	var seed_text: String = str(data.get("seed", ""))
	var character: int = _whole(data.get("opponent"))
	var level: int = _whole(data.get("commentary"))
	if not seed_text.is_valid_int() or not Duel.CHARACTER_KEYS.has(character):
		return false
	if not Commentary.is_level(level) or not data.get("face_up") is bool:
		return false
	seed_value = seed_text.to_int()
	opponent = character as Duel.Character
	commentary = level as Commentary.Level
	face_up = data.get("face_up") == true
	opponent_name = str(data.get("opponent_name", ""))
	return _read_lessons(data.get("introduced", []))


func _read_lessons(stored: Variant) -> bool:
	if not stored is Array:
		return false
	var keys: Array = stored
	for key: Variant in keys:
		if not key is String:
			return false
		introduced.append(StringName(str(key)))
	return true


static func _read_mark(stored: Variant) -> DuelMark:
	if not stored is Dictionary:
		return null
	var values: Dictionary = stored
	var made: DuelMark = DuelMark.new()
	made.random_state = _whole(values.get("state"))
	made.deal_number = _whole(values.get("deal"))
	var side: int = _whole(values.get("dealer"))
	var totals: Variant = values.get("scores")
	if not DealRandom.is_state(made.random_state) or made.deal_number < 1:
		return null
	if side < 0 or side >= Duel.SIDE_COUNT or not totals is Array:
		return null
	var list: Array = totals
	if list.size() != Duel.SIDE_COUNT or _whole(list[0]) < 0 or _whole(list[1]) < 0:
		return null
	made.dealer = side as Duel.Seat
	made.scores = [_whole(list[0]), _whole(list[1])]
	return made


## A whole number, whether a text format kept it as an integer or a float.
## -1 for anything else.
static func _whole(value: Variant) -> int:
	if value is int:
		var number: int = value
		return number
	if value is float:
		var real: float = value
		if real == floorf(real) and absf(real) < 2147483648.0:
			return int(real)
	return -1
