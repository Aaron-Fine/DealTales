# SPDX-License-Identifier: MPL-2.0
class_name FrontStore
extends RefCounted
## What the front door keeps between visits: the table chosen for each
## game, matches won, lessons had, a match to go on with and the sound and
## motion switches. One small JSON file. Only the front door reads or
## writes it, and the add-on never knows it exists.
##
## A file that is missing, damaged or from another version counts as
## empty, part by part: a bad match does not cost the record. A file that
## cannot be read at all is copied beside itself as [code].old[/code] first. An empty
## [member path] keeps everything in memory, for tests and scripted runs.

signal save_finished(success: bool)

const PATH: String = "user://dealtales.json"
const SCHEMA: int = 1

const METRICS: Array[String] = [
	"Hands",
	"Penalty points taken",
	"Queens taken",
	"Sweeps",
	"Majorities by count",
	"Cards captured",
	"Counts attempted",
	"Correct counts",
	"Pegging points",
	"Knocks",
	"Deadwood at knock",
	"Gins",
	"Undercuts against you"
]

var path: String = PATH
var muted: bool = false
var reduced_motion: bool = false
var fast: bool = false
## What the tables show to help. The tables change this very object.
var aids: TableAids = TableAids.new()
## The longest run of hands counted right in the practice.
var best_streak: int = 0
## The longest run of good discards in the other one.
var best_discards: int = 0
## The choices of the Hearts settings, and a Hearts match to go on with.
var hearts: PlaySettings = PlaySettings.new()
var hearts_match: HandBoundary
## The match of the cribbage story, as the story hands it over. The story
## checks it itself when it reads it back.
var story: Dictionary = {}
var hearts_played: int = 0
var hearts_won: int = 0
var recent: StringName = &"hearts"
var _needs_backup: bool = false
var _progress: Dictionary = {}
var _tables: Dictionary[Duel.GameId, DuelSetup] = {}
var _matches: Dictionary[Duel.GameId, Dictionary] = {}
var _played: Dictionary[Duel.GameId, int] = {}
var _won: Dictionary[Duel.GameId, int] = {}
var _lessons: Dictionary[Duel.GameId, Array] = {}
## Wins against each character, and the most scored at once.
var _beaten: Dictionary[Duel.GameId, Dictionary] = {}
var _best: Dictionary[Duel.GameId, int] = {}


func _init(file: String = PATH) -> void:
	path = file
	for game: Duel.GameId in Duel.games():
		_tables[game] = DuelSetup.of(game, 1)
		_played[game] = 0
		_won[game] = 0
		_lessons[game] = []
		_beaten[game] = {}
		_best[game] = 0
	if not path.is_empty() and FileAccess.file_exists(path):
		var reader: JSON = JSON.new()
		var data: Dictionary = {}
		if reader.parse(FileAccess.get_file_as_string(path)) == OK and reader.data is Dictionary:
			data = reader.data
		if _count(data.get("schema")) == SCHEMA:
			_read(data)
		else:
			# Not ours to read, so not ours to write over either.
			_needs_backup = DirAccess.copy_absolute(path, path + ".old") != OK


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


## Counts a match. Returns what was special about it, or nothing.
func record(result: DuelResult) -> String:
	var remark: String = ""
	var most: int = result.best[Duel.Seat.LEARNER]
	if most > _best[result.game]:
		if _best[result.game] > 0:
			remark = "A personal best"
		_best[result.game] = most
	_played[result.game] += 1
	if result.learner_won():
		_won[result.game] += 1
		var who: String = Duel.CHARACTER_KEYS[result.opponent]
		var before: int = wins_against(result.game, result.opponent)
		_beaten[result.game][who] = before + 1
		if before == 0:
			remark = "Your first win against %s" % result.opponent_name
	_matches.erase(result.game)
	return remark


func wins_against(game: Duel.GameId, who: Duel.Character) -> int:
	return _count(_beaten[game].get(String(Duel.CHARACTER_KEYS[who])))


## The most the learner scored at once in a game.
func best_of(game: Duel.GameId) -> int:
	return _best[game]


func record_text(game: Duel.GameId) -> String:
	if _played[game] == 0:
		return "Not played yet"
	return "Won %d of %d" % [_won[game], _played[game]]


func hearts_text() -> String:
	if hearts_played == 0:
		return "Not played yet"
	return "Won %d of %d" % [hearts_won, hearts_played]


## A Hearts match is won by the lowest score. A shared one counts too.
func record_hearts(result: MatchResult) -> void:
	hearts_played += 1
	if result.winners.has(Hearts.Seat.LEARNER):
		hearts_won += 1


## Writes the file whole beside the old one and then puts it in its place,
## so a crash in between leaves the old one.
func save() -> bool:
	var success: bool = path.is_empty() or _write_file()
	save_finished.emit(success)
	return success


func _write_file() -> bool:
	if _needs_backup:
		_needs_backup = DirAccess.copy_absolute(path, path + ".old") != OK
		if _needs_backup:
			return false
	var fresh: String = path + ".new"
	var file: FileAccess = FileAccess.open(fresh, FileAccess.WRITE)
	if file == null:
		return false
	var bytes: PackedByteArray = JSON.stringify(to_data(), "\t").to_utf8_buffer()
	file.store_buffer(bytes)
	file.close()
	# Read back this small file to catch short writes, including a failed final flush.
	if (
		FileAccess.get_file_as_bytes(fresh) == bytes
		and DirAccess.rename_absolute(fresh, path) == OK
	):
		return true
	DirAccess.remove_absolute(fresh)
	return false


func to_data() -> Dictionary:
	var games: Dictionary = {}
	for game: Duel.GameId in Duel.games():
		var part: Dictionary = {
			"table": _tables[game].to_data(),
			"played": _played[game],
			"won": _won[game],
			"beaten": _beaten[game].duplicate(),
			"best": _best[game],
			"lessons": _lessons[game].map(func(key: StringName) -> String: return String(key)),
		}
		if _matches.has(game):
			part["match"] = _matches[game]
		games[String(Duel.GAME_KEYS[game])] = part
	return {
		"schema": SCHEMA,
		"recent": String(recent),
		"progress": _progress.duplicate(true),
		"muted": muted,
		"reduced_motion": reduced_motion,
		"fast": fast,
		"aids_off": aids.to_data(),
		"best_streak": best_streak,
		"best_discards": best_discards,
		"games": games,
		"story": story,
		"hearts":
		{
			"played": hearts_played,
			"won": hearts_won,
			# See [WholeNumbers]: the random state needs all of its 64 bits.
			"settings": WholeNumbers.pack(PlaySettingsData.write(hearts)),
			"match": WholeNumbers.pack(hearts_match.to_data() if hearts_match != null else {}),
		},
	}


func _read(data: Dictionary) -> void:
	var last: Variant = data.get("recent")
	if last is String and last in ["hearts", "cassino", "cribbage", "gin"]:
		recent = StringName(str(last))
	var saved: Variant = data.get("progress")
	if saved is Dictionary:
		var rows: Dictionary = saved
		for game: String in ["hearts", "gin", "cribbage", "cassino"]:
			for suffix: String in ["_help", "_solo"]:
				var key: String = game + suffix
				var raw: Variant = rows.get(key)
				if raw is Dictionary:
					var row: Dictionary = raw
					var clean: Dictionary = {}
					for metric: String in METRICS:
						if row.has(metric):
							clean[metric] = _count(row[metric])
					_progress[key] = clean
	muted = data.get("muted") == true
	reduced_motion = data.get("reduced_motion") == true
	fast = data.get("fast") == true
	aids.read(data.get("aids_off"))
	best_streak = _count(data.get("best_streak"))
	best_discards = _count(data.get("best_discards"))
	var told: Variant = data.get("story")
	if told is Dictionary:
		story = told
	var part_of_hearts: Variant = data.get("hearts")
	if part_of_hearts is Dictionary:
		var part: Dictionary = part_of_hearts
		_read_hearts(part)
	var stored: Variant = data.get("games")
	if not stored is Dictionary:
		return
	var games: Dictionary = stored
	for game: Duel.GameId in Duel.games():
		var found: Variant = games.get(String(Duel.GAME_KEYS[game]))
		if found is Dictionary:
			var part: Dictionary = found
			_read_game(game, part)


func _read_hearts(part: Dictionary) -> void:
	hearts_played = _count(part.get("played"))
	hearts_won = mini(_count(part.get("won")), hearts_played)
	var chosen: Variant = WholeNumbers.unpack(part.get("settings"))
	if chosen is Dictionary:
		var choices: Dictionary = chosen
		PlaySettingsData.read(hearts, choices)
	var stored: Variant = WholeNumbers.unpack(part.get("match"))
	if stored is Dictionary:
		var data: Dictionary = stored
		if data.is_empty():
			return
		var mark: HandBoundary = HandBoundary.from_data(data)
		if HandSetup.resuming(mark).validate().is_ok():
			hearts_match = mark


func _read_game(game: Duel.GameId, part: Dictionary) -> void:
	var chosen: DuelSetup = _setup_in(part.get("table"), game)
	if chosen != null:
		chosen.mark = null
		_tables[game] = chosen
	_played[game] = _count(part.get("played"))
	_won[game] = mini(_count(part.get("won")), _played[game])
	_best[game] = _count(part.get("best"))
	var beaten: Variant = part.get("beaten")
	if beaten is Dictionary:
		var wins: Dictionary = beaten
		for who: Duel.Character in Duel.characters():
			var key: String = Duel.CHARACTER_KEYS[who]
			_beaten[game][key] = _count(wins.get(key))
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


func track(journal: TableJournal, open: bool) -> void:
	var key: String = String(journal.game) + ("_help" if open or journal.assisted else "_solo")
	var row: Dictionary = _progress.get(key, {})
	row["Hands"] = _count(row.get("Hands")) + 1
	for metric: String in journal.measures:
		row[metric] = _count(row.get(metric)) + journal.measures[metric]
	_progress[key] = row
	save()


func progress_text(game: String, help: bool) -> String:
	var row: Dictionary = _progress.get(game + ("_help" if help else "_solo"), {})
	var parts: Array[String] = ["With help" if help else "Solo"]
	for metric: String in METRICS:
		if row.has(metric):
			parts.append("%s %d" % [metric, _count(row[metric])])
	if row.is_empty():
		parts.append("No completed hands yet")
	return "   ·   ".join(parts)


## Read one recorded figure without exposing the saved dictionary to the UI.
func progress_count(game: String, help: bool, metric: String) -> int:
	var row: Dictionary = _progress.get(game + ("_help" if help else "_solo"), {})
	return _count(row.get(metric))
