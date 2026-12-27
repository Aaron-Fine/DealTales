# SPDX-License-Identifier: MPL-2.0
class_name TableAids
extends RefCounted
## What a table shows beside the cards to help: the map of the cards, the
## deadwood, the dimming and so on, each to be switched off. Every table of
## the examples reads one of these and follows it at once when it changes.
##
## Three levels set all of them. A host picks one for a scene:
## [codeblock]
## stage.aids = TableAids.of(TableAids.Level.CLEAN)
## [/codeblock]
## The score, whose turn it is and what the learner may do now are no aids.
## They are always there.

signal changed

enum Level {
	## Anything that is none of the three.
	OWN = 0,
	## Everything there is.
	GUIDED = 1,
	STANDARD = 2,
	## The cards and little else.
	CLEAN = 3,
}

const CARD_MAP: StringName = &"card_map"
const DEADWOOD: StringName = &"deadwood"
const MELDS: StringName = &"melds"
const DIMMING: StringName = &"dimming"
const TALLY: StringName = &"tally"
const REMINDERS: StringName = &"reminders"
const ADVICE: StringName = &"advice"
const BUTTONS: StringName = &"buttons"

const LEVEL_NAMES: Dictionary[Level, String] = {
	Level.OWN: "Your own mix",
	Level.GUIDED: "Guided",
	Level.STANDARD: "Standard",
	Level.CLEAN: "Clean",
}
const LEVEL_TEXTS: Dictionary[Level, String] = {
	Level.OWN: "Your own choice of helpers. Change the level to go back to one of the three.",
	Level.GUIDED: "Everything is shown. Best for a game you are still learning.",
	Level.STANDARD: "You keep track of the cards and the rules yourself. The rest stays.",
	Level.CLEAN: "The cards, the score and whose turn it is. The buttons fold into one.",
}
const TITLES: Dictionary[StringName, String] = {
	CARD_MAP: "Where the cards are",
	DEADWOOD: "Deadwood count",
	MELDS: "Sets and runs",
	DIMMING: "Cards that do not fit",
	TALLY: "Cards taken so far",
	REMINDERS: "Rules in the corners",
	ADVICE: "Advice",
	BUTTONS: "Buttons along the top",
}
const TEXTS: Dictionary[StringName, String] = {
	CARD_MAP: "Cassino and Gin Rummy: a map of the cards you have seen.",
	DEADWOOD: "Gin Rummy: what your loose cards cost, before and after a discard.",
	MELDS: "Gin Rummy: brackets under the sets and runs in your hand.",
	DIMMING: "Hearts, Cassino and Cribbage: cards you cannot use now turn gray.",
	TALLY: "Cassino: a running count. The points are always shown at the end.",
	REMINDERS: "Hearts: the goal and the rules in play.",
	ADVICE: "All games: ask what a strong player would do. The key is A.",
	BUTTONS: "All games: when off, one Menu button opens them. The keys still work.",
}
## What each level leaves out.
const LEFT_OUT: Dictionary[Level, Array] = {
	Level.GUIDED: [],
	Level.STANDARD: [CARD_MAP, REMINDERS],
	Level.CLEAN: [CARD_MAP, DEADWOOD, TALLY, REMINDERS, ADVICE, BUTTONS],
}

var _off: Array[StringName] = []


static func of(chosen: Level) -> TableAids:
	var made: TableAids = TableAids.new()
	made.use(chosen)
	return made


## Every aid by its key, in the order a page lists them.
static func keys() -> Array[StringName]:
	return TITLES.keys()


static func levels() -> Array[Level]:
	return [Level.GUIDED, Level.STANDARD, Level.CLEAN]


func shows(key: StringName) -> bool:
	return not _off.has(key)


func switch(key: StringName, on: bool) -> void:
	if not TITLES.has(key) or shows(key) == on:
		return
	if on:
		_off.erase(key)
	else:
		_off.append(key)
	changed.emit()


## Sets every aid as [param chosen] has it. There is nothing to set for
## [constant OWN].
func use(chosen: Level) -> void:
	if chosen == Level.OWN or chosen == level():
		return
	_off.assign(LEFT_OUT[chosen])
	changed.emit()


## The level the aids add up to now.
func level() -> Level:
	for each: Level in levels():
		var left_out: Array = LEFT_OUT[each]
		if left_out.size() == _off.size() and _off.all(left_out.has):
			return each
	return Level.OWN


## The aids that are off, for a save. An aid added later starts out on.
func to_data() -> Array[String]:
	var found: Array[String] = []
	for key: StringName in _off:
		found.append(String(key))
	return found


## Takes over what [method to_data] wrote. Unknown entries are left out.
func read(data: Variant) -> void:
	_off.clear()
	if data is Array:
		var entries: Array = data
		for entry: Variant in entries:
			var key: StringName = StringName(str(entry))
			if TITLES.has(key) and not _off.has(key):
				_off.append(key)
	changed.emit()
