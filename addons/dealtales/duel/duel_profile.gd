# SPDX-License-Identifier: MPL-2.0
class_name DuelProfile
extends RefCounted
## How somebody plays one game: techniques in layers, the basic ones first,
## each with a weight. The usual three come from [method DuelKit.profile].
##
## Every change returns a new profile, so the shipped ones cannot be spoilt:
## [codeblock]
## var careful: DuelProfile = (
##     DuelKit.profile(Duel.GameId.GIN, Duel.Character.JAMES)
##     .with_technique(GinTechniques.LiveCards.new(), 0.5)
##     .without(&"knock_at_once")
## )
## setup.opponent_profile = careful
## [/codeblock]

var game: Duel.GameId = Duel.GameId.CASSINO
var _techniques: Array[DuelTechnique] = []
var _weights: Array[float] = []


func _init(which: Duel.GameId) -> void:
	game = which


## The layers, the basic one first.
func techniques() -> Array[DuelTechnique]:
	return _techniques.duplicate()


func has(key: StringName) -> bool:
	return _index_of(key) >= 0


## The weight of a layer, or zero for one that is not here.
func weight_of(key: StringName) -> float:
	var index: int = _index_of(key)
	return _weights[index] if index >= 0 else 0.0


## This profile with one more layer on top. A technique of the same key is
## replaced where it stands.
func with_technique(technique: DuelTechnique, weight: float = 1.0) -> DuelProfile:
	var made: DuelProfile = _copy()
	var index: int = _index_of(technique.key)
	if index < 0:
		made._techniques.append(technique)
		made._weights.append(weight)
	else:
		made._techniques[index] = technique
		made._weights[index] = weight
	return made


## This profile without one layer.
func without(key: StringName) -> DuelProfile:
	var made: DuelProfile = _copy()
	var index: int = _index_of(key)
	if index >= 0:
		made._techniques.remove_at(index)
		made._weights.remove_at(index)
	return made


func _index_of(key: StringName) -> int:
	for index: int in range(_techniques.size()):
		if _techniques[index].key == key:
			return index
	return -1


func _copy() -> DuelProfile:
	var made: DuelProfile = DuelProfile.new(game)
	made._techniques = _techniques.duplicate()
	made._weights = _weights.duplicate()
	return made
