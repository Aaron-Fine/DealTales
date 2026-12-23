# SPDX-License-Identifier: MPL-2.0
class_name FrontStore
extends RefCounted
## What the front door keeps between visits: the table chosen for each
## game, matches won, lessons had, a match to go on with and the sound and
## motion switches. One small JSON file. Only the front door reads or
## writes it, and the add-on never knows it exists.
##
## A file that is missing, damaged or from another version counts as
## empty, part by part: a bad match does not cost the record. An empty
## [member path] keeps everything in memory, for tests and scripted runs.

const PATH: String = "user://dealtales.json"
const SCHEMA: int = 1

var path: String = PATH
var muted: bool = false
var reduced_motion: bool = false
var fast: bool = false
## The longest run of hands counted right in the practice.
var best_streak: int = 0
var _tables: Dictionary[Duel.GameId, DuelSetup] = {}
var _matches: Dictionary[Duel.GameId, Dictionary] = {}
var _played: Dictionary[Duel.GameId, int] = {}
var _won: Dictionary[Duel.GameId, int] = {}
var _lessons: Dictionary[Duel.GameId, Array] = {}


func _init(file: String = PATH) -> void:
	path = file
	for game: Duel.GameId in Duel.games():
		_tables[game] = DuelSetup.of(game, 1)
		_played[game] = 0
		_won[game] = 0
		_lessons[game] = []
	if not path.is_empty() and FileAccess.file_exists(path):
		var reader: JSON = JSON.new()
		if reader.parse(FileAccess.get_file_as_string(path)) == OK and reader.data is Dictionary:
			var data: Dictionary = reader.data
			_read(data)


## The table last chosen for a game, to change in place.
func table(game: Duel.GameId) -> DuelSetup:
	return _tables[game]


## A fresh match at that table.
func new_match(game: Duel.GameId, seed_value: int) -> DuelSetup:
	var setup: DuelSetup = DuelSetup.from_data(_tables[game].to_data())
	setup.seed_value = seed_value
	setup.introduced = lessons(game)
	return setup


func lessons(game: Duel.GameId) -> Array[StringName]:
	var found: Array[StringName] = []
	found.assign(_lessons[game])
	return found


func keep_lessons(game: Duel.GameId, had: Array[StringName]) -> void:
	_lessons[game] = had.duplicate()


## The table explains everything from the start again.
func forget_lessons(game: Duel.GameId) -> void:
	_lessons[game] = []


## Stores a match to go on with, or removes it with null.
func keep_match(game: Duel.GameId, setup: DuelSetup) -> void:
	if setup == null:
		_matches.erase(game)
	else:
		_matches[game] = setup.to_data()


## The stored match of a game, or null.
func stored_match(game: Duel.GameId) -> DuelSetup:
	if not _matches.has(game):
		return null
	var setup: DuelSetup = DuelSetup.from_data(_matches[game])
	if setup != null:
		setup.introduced = lessons(game)
	return setup


func record(result: DuelResult) -> void:
	_played[result.game] += 1
	if result.learner_won():
		_won[result.game] += 1
	_matches.erase(result.game)


func record_text(game: Duel.GameId) -> String:
	if _played[game] == 0:
		return "Not played yet"
	return "Won %d of %d" % [_won[game], _played[game]]


## Writes the file whole beside the old one and then puts it in its place,
## so a crash in between leaves the old one.
func save() -> bool:
	if path.is_empty():
		return true
	var fresh: String = path + ".new"
	var file: FileAccess = FileAccess.open(fresh, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_data(), "\t"))
	file.close()
	return DirAccess.rename_absolute(fresh, path) == OK


func to_data() -> Dictionary:
	var games: Dictionary = {}
	for game: Duel.GameId in Duel.games():
		var part: Dictionary = {
			"table": _tables[game].to_data(),
			"played": _played[game],
			"won": _won[game],
			"lessons": _lessons[game].map(func(key: StringName) -> String: return String(key)),
		}
		if _matches.has(game):
			part["match"] = _matches[game]
		games[String(Duel.GAME_KEYS[game])] = part
	return {
		"schema": SCHEMA,
		"muted": muted,
		"reduced_motion": reduced_motion,
		"fast": fast,
		"best_streak": best_streak,
		"games": games,
	}


func _read(data: Dictionary) -> void:
	if _count(data.get("schema")) != SCHEMA:
		return
	muted = data.get("muted") == true
	reduced_motion = data.get("reduced_motion") == true
	fast = data.get("fast") == true
	best_streak = _count(data.get("best_streak"))
	var stored: Variant = data.get("games")
	if not stored is Dictionary:
		return
	var games: Dictionary = stored
	for game: Duel.GameId in Duel.games():
		var found: Variant = games.get(String(Duel.GAME_KEYS[game]))
		if found is Dictionary:
			var part: Dictionary = found
			_read_game(game, part)


func _read_game(game: Duel.GameId, part: Dictionary) -> void:
	var chosen: DuelSetup = _setup_in(part.get("table"), game)
	if chosen != null:
		chosen.mark = null
		_tables[game] = chosen
	_played[game] = _count(part.get("played"))
	_won[game] = mini(_count(part.get("won")), _played[game])
	var had: Variant = part.get("lessons")
	if had is Array:
		var keys: Array = had
		for key: Variant in keys:
			if key is String and DuelLessons.TEXTS.has(StringName(str(key))):
				_lessons[game].append(StringName(str(key)))
	var kept: DuelSetup = _setup_in(part.get("match"), game)
	if kept != null and kept.mark != null:
		_matches[game] = kept.to_data()


static func _setup_in(stored: Variant, game: Duel.GameId) -> DuelSetup:
	if not stored is Dictionary:
		return null
	var data: Dictionary = stored
	var setup: DuelSetup = DuelSetup.from_data(data)
	return setup if setup != null and setup.rules.game == game else null


static func _count(value: Variant) -> int:
	if value is float or value is int:
		return clampi(int(str(value)), 0, 1000000)
	return 0
