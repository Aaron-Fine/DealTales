# SPDX-License-Identifier: MPL-2.0
class_name GinRow
extends RefCounted
## The learner's hand at Gin Rummy, in the order of its melds with brackets
## under them. The table and the discard practice hold it the same way.

const GAP: float = 20.0


static func spots(
	hand: Array[PlayingCard],
	just_taken: PlayingCard,
	chosen: PlayingCard,
	marks: MeldMarks,
	aids: TableAids = TableAids.new()
) -> Array[DuelSpot]:
	var best: GinHand = GinHand.best(hand)
	var groups: Array[Array] = best.melds.duplicate()
	if not best.loose.is_empty():
		groups.append(DuelGame.by_rank(best.loose))
	var gaps: float = GAP * maxf(0.0, groups.size() - 1.0)
	var room: float = DuelStage.HAND_RIGHT - DuelStage.HAND_LEFT
	var wide: float = room - DuelCard.SIZE.x - gaps
	var step: float = minf(72.0, wide / maxf(1.0, hand.size() - 1.0))
	var x: float = DuelStage.HAND_LEFT + (wide - step * (hand.size() - 1)) * 0.5
	var made: Array[DuelSpot] = []
	for index: int in range(groups.size()):
		var left: float = x
		for each: PlayingCard in groups[index]:
			var spot: DuelSpot = DuelSpot.of(each, Vector2(x, DuelStage.HAND_TOP))
			if each == chosen:
				spot.at.y -= DuelStage.RAISE
				spot.note = "chosen"
			if each == just_taken:
				spot.tag = "NEW"
			made.append(spot)
			x += step
		x += GAP
		var is_meld: bool = index < best.melds.size()
		var last: bool = index == groups.size() - 1
		var right: float = x - GAP - (step if last else 0.0) + (DuelCard.SIZE.x if last else -4.0)
		var words: String = "loose"
		if aids.shows(TableAids.DEADWOOD):
			words = "deadwood %d" % best.deadwood
		if is_meld:
			words = "run" if GinHand.is_run(groups[index]) else "set"
		var under: float = DuelStage.HAND_TOP + DuelCard.SIZE.y + 2.0
		if aids.shows(TableAids.MELDS):
			marks.add(left, right, under, words, is_meld)
	return made
