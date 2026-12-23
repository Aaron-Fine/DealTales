# SPDX-License-Identifier: MPL-2.0
class_name DuelReactions
extends RefCounted
## Which moments of a match a character has something to say about. A key
## names what happened and to whom: "gin_learner" when the learner goes
## gin, "gin_self" when the character does. The words are the host's.

const BIG_HAND: int = 12

## Every key there is, for whoever writes the lines.
const KEYS: Array[StringName] = [
	&"greet",
	&"win",
	&"lose",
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
			return &"lose" if event.side == Duel.Seat.LEARNER else &"win"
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
