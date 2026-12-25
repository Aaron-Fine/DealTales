# SPDX-License-Identifier: MPL-2.0
class_name DuelCharacterLines
extends RefCounted
## What William, Emily and James say when something happens at a
## two-player table: one cue of duel_lines.dialogue, read through Dialogue
## Manager 4. A cue is named [code]<key>_<character>_<number>[/code], and
## a match goes through the numbers so the same words do not come twice in
## a row.

const PATH: String = "res://examples/duel/duel_lines.dialogue"

var _resource: DialogueResource = _lines()
var _said: Dictionary[String, int] = {}


static func _lines() -> DialogueResource:
	var own: DialogueResource = TableSkin.worn().duel_lines
	return own if own != null else load(PATH) as DialogueResource


## The words for a key of [constant DuelReactions.KEYS], or nothing when
## nobody wrote any. [param start] picks where a match begins.
func resolve(key: StringName, who: Duel.Character, start: int) -> String:
	var stem: String = "%s_%s" % [key, Duel.CHARACTER_KEYS[who]]
	var choices: PackedStringArray = cues_for(stem)
	if choices.is_empty():
		return ""
	var turn: int = _said.get(stem, start % choices.size())
	_said[stem] = turn + 1
	var line: DialogueLine = await DialogueManager.get_next_dialogue_line(
		_resource, choices[turn % choices.size()]
	)
	return CastNames.put_in(line.text) if line != null else ""


## Every cue with this key and character.
func cues_for(stem: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for cue: String in _resource.get_cues():
		if cue.begins_with(stem + "_"):
			found.append(cue)
	return found
