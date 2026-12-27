# SPDX-License-Identifier: MPL-2.0
class_name DuelText
extends RefCounted
## Words the three two-player games share. A side is written "You" or by
## the character's placeholder [constant OPPONENT], which the session
## replaces with a name, so no rule knows who sits opposite.

const OPPONENT: String = "%opponent%"
const NUMBERS: Array[String] = [
	"no",
	"one",
	"two",
	"three",
	"four",
	"five",
	"six",
	"seven",
	"eight",
	"nine",
	"ten",
	"eleven",
	"twelve",
	"thirteen"
]


## "You take" or "Emily takes".
static func does(side: Duel.Seat, plain: String, third_person: String = "") -> String:
	if side == Duel.Seat.LEARNER:
		return "You %s" % plain
	return "%s %s" % [OPPONENT, third_person if not third_person.is_empty() else plain + "s"]


static func number(value: int) -> String:
	return NUMBERS[value] if value >= 0 and value < NUMBERS.size() else str(value)


static func points(value: int) -> String:
	return "1 point" if value == 1 else "%d points" % value


static func count_of(value: int, singular: String) -> String:
	return "%s %s%s" % [number(value), singular, "" if value == 1 else "s"]


## "the five of clubs, the six of hearts and the seven of spades"
static func list(cards: Array[PlayingCard]) -> String:
	var words: Array[String] = []
	for card: PlayingCard in cards:
		words.append(HeartsRuleText.card_phrase(card))
	return join(words)


static func join(words: Array[String]) -> String:
	if words.is_empty():
		return ""
	if words.size() == 1:
		return words[0]
	return "%s and %s" % [", ".join(words.slice(0, -1)), words[-1]]


## "5♣ 6♥" would need suit glyphs the font may lack, so ranks alone.
static func ranks(cards: Array[PlayingCard]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for card: PlayingCard in cards:
		parts.append(rank_label(card))
	return "-".join(parts)


static func rank_label(card: PlayingCard) -> String:
	var label: String = HeartsRuleText.card_label(card)
	return label.left(label.length() - 1)


static func an(card: PlayingCard) -> String:
	var word: String = HeartsRuleText.rank_name(card.rank).to_lower()
	return "%s %s" % ["an" if word in ["ace", "eight"] else "a", word]


static func capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## One decimal, for an average.
static func average(value: float) -> String:
	return "%.1f" % value
