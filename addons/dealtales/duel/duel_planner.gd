# SPDX-License-Identifier: MPL-2.0
class_name DuelPlanner
extends DuelStrategy
## Plays by a [DuelProfile]: adds up what every technique makes of every
## move and takes the one worth the most.
##
## The reason it gives is the one that decided. A technique decides when
## the choice would have been another without it. Where several do, the
## topmost layer speaks, since the ones below it were not enough. Where none
## does, they all agree and the lowest layer with something to say speaks.

## Moves closer together than this count as equal, and the first one stands.
const EQUAL: float = 0.0001

var profile: DuelProfile


func _init(by: DuelProfile) -> void:
	profile = by


func choose(view: DuelView) -> DuelChoice:
	var outlook: DuelOutlook = DuelKit.outlook(profile.game, view)
	var settled: DuelChoice = outlook.settled()
	if settled != null:
		return settled
	var layers: Array[DuelTechnique] = profile.techniques()
	var parts: Array[PackedFloat64Array] = _parts(outlook)
	var totals: PackedFloat64Array = _total(parts, outlook.moves.size())
	var best: int = _first_best(totals)
	var move: DuelMove = outlook.moves[best]
	for layer: int in range(layers.size() - 1, -1, -1):
		var others: PackedFloat64Array = totals.duplicate()
		for index: int in range(others.size()):
			others[index] -= parts[layer][index]
		var instead: int = _first_best(others)
		if instead != best:
			var said: DuelChoice = layers[layer].explain(outlook, move, outlook.moves[instead])
			if said != null:
				return _finished(outlook, said)
	for layer: DuelTechnique in layers:
		var said: DuelChoice = layer.explain(outlook, move, null)
		if said != null:
			return _finished(outlook, said)
	return _finished(outlook, DuelChoice.of(move, &"judgment", "It looks worth the most here."))


## What every move is worth, all techniques added up. Empty when there is
## nothing to decide.
func worth(view: DuelView) -> Dictionary[DuelMove, float]:
	var found: Dictionary[DuelMove, float] = {}
	var outlook: DuelOutlook = DuelKit.outlook(profile.game, view)
	if outlook.settled() != null:
		return found
	var totals: PackedFloat64Array = _total(_parts(outlook), outlook.moves.size())
	for index: int in range(totals.size()):
		found[outlook.moves[index]] = totals[index]
	return found


## Why [param better] and not [param worse]: the reason of the technique
## that tells them furthest apart and has something to say.
func compare(view: DuelView, better: DuelMove, worse: DuelMove) -> DuelChoice:
	var outlook: DuelOutlook = DuelKit.outlook(profile.game, view)
	var first: DuelMove = _same_move(outlook, better)
	var second: DuelMove = _same_move(outlook, worse)
	var layers: Array[DuelTechnique] = profile.techniques()
	var gains: Dictionary[DuelTechnique, float] = {}
	for layer: DuelTechnique in layers:
		var factor: float = profile.weight_of(layer.key) * layer.matters(outlook)
		var gain: float = layer.value(outlook, first) - layer.value(outlook, second)
		gains[layer] = gain * factor
	layers.sort_custom(
		func(left: DuelTechnique, right: DuelTechnique) -> bool: return gains[left] > gains[right]
	)
	for layer: DuelTechnique in layers:
		if gains[layer] <= EQUAL:
			break
		var said: DuelChoice = layer.explain(outlook, first, second)
		if said != null:
			return _finished(outlook, said)
	return _finished(outlook, DuelChoice.of(first, &"judgment", "It looks worth more here."))


## The outlook's own copy of a move, since it knows its moves by identity.
static func _same_move(outlook: DuelOutlook, wanted: DuelMove) -> DuelMove:
	for move: DuelMove in outlook.moves:
		if move.fingerprint() == wanted.fingerprint():
			return move
	return wanted


func _parts(outlook: DuelOutlook) -> Array[PackedFloat64Array]:
	var parts: Array[PackedFloat64Array] = []
	for layer: DuelTechnique in profile.techniques():
		parts.append(_weighed(layer, outlook))
	return parts


static func _total(parts: Array[PackedFloat64Array], count: int) -> PackedFloat64Array:
	var totals: PackedFloat64Array = PackedFloat64Array()
	totals.resize(count)
	for part: PackedFloat64Array in parts:
		for index: int in range(count):
			totals[index] += part[index]
	return totals


func _weighed(layer: DuelTechnique, outlook: DuelOutlook) -> PackedFloat64Array:
	var part: PackedFloat64Array = PackedFloat64Array()
	part.resize(outlook.moves.size())
	var factor: float = profile.weight_of(layer.key) * layer.matters(outlook)
	if is_zero_approx(factor):
		return part
	for index: int in range(part.size()):
		part[index] = layer.value(outlook, outlook.moves[index]) * factor
	return part


static func _first_best(values: PackedFloat64Array) -> int:
	var best: int = 0
	for index: int in range(1, values.size()):
		if values[index] > values[best] + EQUAL:
			best = index
	return best


static func _finished(outlook: DuelOutlook, said: DuelChoice) -> DuelChoice:
	if said.cards.is_empty():
		said.cards = outlook.cards_of(said.move)
	return said
