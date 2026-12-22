# SPDX-License-Identifier: MPL-2.0
class_name PublicRemarks
extends RefCounted
## Sample once at settlement. TrickResult already contains every public
## play and the penalty cards under the hand's rules, even zero-cost ones.
## The caller records a trick number only if the port gets the line.

const VOICES: Array[Hearts.Seat] = [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]
const LIMIT: int = 3


static func plan(
	tricks: Array[TrickResult], level: Commentary.Level, said: Array[int]
) -> LessonLine:
	var number: int = tricks.size()
	if level != Commentary.Level.FULL or number == 0 or said.size() >= LIMIT or said.has(number):
		return null
	var last: TrickResult = tricks.back()
	var winner: Hearts.Seat = last.winner
	var who: String = HandText.seat_name(winner)
	if last.queen_of_spades_taken():
		return _line(number, "landed", winner, "%s took the queen of spades." % who)
	var spades: int = 0
	var queen_out: bool = true
	var held: int = 0
	var alone: bool = true
	for trick: TrickResult in tricks:
		if trick.led_suit == PlayingCard.Suit.SPADES:
			spades += 1
		queen_out = queen_out and not trick.queen_of_spades_taken()
		if trick.winner == winner:
			held += trick.penalty_cards.size()
		elif not trick.penalty_cards.is_empty():
			alone = false
	if queen_out and spades == 2 and last.led_suit == PlayingCard.Suit.SPADES:
		return _line(number, "out", -1, "Spades led twice. The spade queen is still out.")
	if alone and held >= 4 and held - last.penalty_cards.size() < 4:
		return _line(number, "alone", winner, "%s took every penalty card so far." % who)
	return _new_void(tricks, last) if number < HeartsDeal.HAND_SIZE else null


static func _new_void(tricks: Array[TrickResult], last: TrickResult) -> LessonLine:
	for play: TrickPlay in last.plays:
		if play.card.suit == last.led_suit or _known(tricks, play.seat, last.led_suit):
			continue
		var name_text: String = HandText.seat_name(play.seat)
		var verb: String = "have" if Hearts.is_learner(play.seat) else "has"
		var suit: String = HeartsRuleText.suit_name(last.led_suit)
		var words: String = "%s %s no %s left." % [name_text, verb, suit]
		return _line(tricks.size(), "void", play.seat, words).with_led_suit(last.led_suit)
	return null


static func _known(tricks: Array[TrickResult], seat: Hearts.Seat, suit: PlayingCard.Suit) -> bool:
	for index: int in range(tricks.size() - 1):
		var trick: TrickResult = tricks[index]
		if trick.led_suit == suit:
			for play: TrickPlay in trick.plays:
				if play.seat == seat and play.card.suit != suit:
					return true
	return false


static func _line(number: int, occasion: String, subject: int, words: String) -> LessonLine:
	var index: int = (number - 1) % VOICES.size()
	if VOICES[index] == subject:
		index = (index + 1) % VOICES.size()
	var variation: int = 1 + number % 2
	var key: StringName = StringName("remark_%s_%d" % [occasion, variation])
	var line: LessonLine = LessonLine.new(key, Hearts.speaker_for(VOICES[index]), false, [])
	line.kind = LessonLine.Kind.REMARK
	line.rule_text = words
	if subject >= 0:
		line.about_seat(subject as Hearts.Seat)
	return line
