# SPDX-License-Identifier: MPL-2.0
class_name CassinoState
extends RefCounted
## Full round position. Only the active hand and table enter legality.

var rules: CassinoRulesSnapshot
var hands: Array[CardList] = [CardList.new(), CardList.new()]
var loose: Array[PlayingCard] = []
var builds: Array[CassinoBuild] = []
var stock: Array[PlayingCard] = []
var taken: Array[CardList] = [CardList.new(), CardList.new()]
var sweeps: Array[int] = [0, 0]
var last_capturer: int = -1
var turn: int = 0
var deal: int = 0


func _init(settings: CassinoRulesSnapshot = CassinoRuleset.new().snapshot()) -> void:
	rules = settings


func build_at(target: int) -> CassinoBuild:
	for item: CassinoBuild in builds:
		if item.value == target:
			return item
	return null
