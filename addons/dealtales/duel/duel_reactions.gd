# SPDX-License-Identifier: MPL-2.0
class_name DuelReactions
extends RefCounted
## Which moments of a match a character has something to say about. A key
## names what happened and to whom: "gin_learner" when the learner goes
## gin, "gin_self" when the character does. The words are the host's.

const BIG_HAND: int = 12
## A loser with this share of the winner's score was close, and one with
## that share was far behind.
const CLOSE: float = 0.9
const FAR: float = 0.6

## Every key there is, for whoever writes the lines.
const KEYS: Array[StringName] = [
	&"greet",
	&"win",
	&"win_close",
	&"win_easily",
	&"lose",
	&"lose_close",
	&"lose_badly",
	&"big_hand_learner",
	&"big_hand_self",
	&"empty_hand_self",
	&"gin_learner",
	&"gin_self",
	&"undercut_learner",
	&"undercut_self",
	&"sweep_learner",
	&"sweep_self",
	&"big_cassino_learner",
	&"big_cassino_self",
]


static func key_for(event: DuelEvent) -> StringName:
	var key: StringName = &""
	match event.kind:
		&"match_over":
			return _ending_key(event)
		&"show":
			if event.points == 0 and event.side == Duel.Seat.OPPONENT:
				return &"empty_hand_self"
			if event.points >= BIG_HAND:
				key = &"big_hand"
		&"gin", &"sweep":
			key = event.kind
		&"ending":
			var end: GinEnding = event as GinEnding
			if end != null and end.is_undercut:
				key = &"undercut"
		&"take":
			if event.cards.size() > 1 and event.cards.has(PlayingCard.from_id(&"TD")):
				key = &"big_cassino"
	if key == &"":
		return key
	return StringName("%s_%s" % [key, "learner" if event.side == Duel.Seat.LEARNER else "self"])


## How the match ended for the character, so that nobody calls a rout a
## near thing.
static func _ending_key(event: DuelEvent) -> StringName:
	var lost: bool = event.side == Duel.Seat.LEARNER
	var share: float = -1.0
	if event.view != null and event.view.scores[event.side] > 0:
		var behind: int = event.view.scores[Duel.other(event.side)]
		share = behind / float(event.view.scores[event.side])
	if share >= CLOSE:
		return &"lose_close" if lost else &"win_close"
	if share >= 0.0 and share <= FAR:
		return &"lose_badly" if lost else &"win_easily"
	return &"lose" if lost else &"win"
