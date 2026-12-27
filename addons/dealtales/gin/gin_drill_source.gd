# SPDX-License-Identifier: MPL-2.0
class_name GinDrillSource
extends RefCounted
## Deals out [GinDrill]s. It plays whole deals between two bots and stops
## at a turn that turns on the idea wanted, so every hand, pile and pick-up
## could have happened at the table.
##
## Ideas come round in a shuffled order. One that was missed comes back
## after one other.
##
## A rare idea takes some looking for. A scene may call [method look] a few
## times a frame while the learner reads, and [method next] finishes it.

## Turns looked at before another idea will do.
const PATIENCE: int = 160

var _random: DealRandom
var _profile: DuelProfile = GinTechniques.profile(Duel.Character.EMILY)
var _player: DuelStrategy = DuelKit.strategy(Duel.GameId.GIN, Duel.Character.WILLIAM)
var _game: GinGame
var _round: Array[StringName] = []
var _missed: Array[StringName] = []
var _wanted: StringName = &""
var _found: GinDrill
var _looked: int = 0


func _init(seed_value: int) -> void:
	_random = DealRandom.from_seed(seed_value)
	# The first few states of a small seed are small too. Step past them.
	for _index: int in range(4):
		_random.next_below(2)
	# The first one is about the first idea there is, so nobody is thrown in
	# at the deep end, and it is quick to find.
	_wanted = ideas()[0]


## What a drill can be about: every idea on what to discard.
func ideas() -> Array[StringName]:
	var keys: Array[StringName] = []
	for technique: DuelTechnique in _profile.techniques():
		if not technique is GinTechniques.Knock and not technique is GinTechniques.TakeForAMeld:
			keys.append(technique.key)
	return keys


## The next drill. It never fails: when the wanted idea does not turn up
## in good time, one about another idea takes its place.
func next() -> GinDrill:
	while not look():
		pass
	var drill: GinDrill = _found
	_want_next()
	return drill


## The learner missed this idea.
func bring_back(key: StringName) -> void:
	if not _missed.has(key):
		_missed.append(key)


## Plays on by one turn. True once the next drill is ready.
func look() -> bool:
	if _found != null:
		return true
	if _game == null or _game.is_deal_over():
		_game = GinGame.new(GinGame.default_rules(), 1 + _random.next_below(999999999))
		_game.with_audience = false
		_game.deal_next()
	var side: Duel.Seat = _game.to_act()
	var view: GinView = _game.view(side) as GinView
	if side == Duel.Seat.LEARNER and view.phase == GinGame.DISCARD:
		_consider(view)
	_game.commit(side, _player.choose(view).move)
	if _found != null:
		# The next one comes from another deal.
		_game = null
	return _found != null


func _consider(view: GinView) -> void:
	_looked += 1
	_found = GinDrill.from_view(view, _profile, _wanted if _looked < PATIENCE else &"")


func _want_next() -> void:
	_found = null
	_looked = 0
	# A missed idea waits here while the one already sought is asked.
	if not _missed.is_empty():
		_wanted = _missed.pop_front()
		return
	if _round.is_empty():
		_round = ideas()
		for index: int in range(_round.size() - 1, 0, -1):
			var other: int = _random.next_below(index + 1)
			var held: StringName = _round[index]
			_round[index] = _round[other]
			_round[other] = held
	_wanted = _round.pop_back()
