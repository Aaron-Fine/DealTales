# SPDX-License-Identifier: MPL-2.0
class_name RuleExample
extends RefCounted
## One small worked example of a rule, as typed data a rules page can
## draw: the cards, the seats and what happens. Every outcome was worked
## out by the rules of the match it belongs to, not written by hand.
##
## Only the fields an example needs are filled. An example about one
## seat's choice sets [member hand], [member legal] and [member illegal].
## One about a trick sets [member trick], [member winner] and
## [member points]. The passing example sets [member directions], the moon
## example [member taken] and [member charged], the match end
## [member totals] and [member winners]. The two-player games show rows of
## cards, each with what it is worth, in [member rows].


## A row of cards with a heading above it and what it comes to beside it.
class Row:
	extends RefCounted
	var heading: String = ""
	var cards: Array[PlayingCard] = []
	var result: String = ""

	func _init(row_heading: String, ids: String, row_result: String = "") -> void:
		heading = row_heading
		result = row_result
		for id: String in ids.split(" ", false):
			cards.append(PlayingCard.from_id(StringName(id)))


## What the example shows, in a sentence.
var caption: String = "":
	set(value):
		caption = CastNames.put_in(value)
## What happens, in a sentence that reads the active values.
var outcome: String = "":
	set(value):
		outcome = CastNames.put_in(value)
## The seat that has to choose. Meaningful when [member has_seat].
var seat: Hearts.Seat = Hearts.Seat.EMILY
var has_seat: bool = false
## The cards that seat holds.
var hand: Array[PlayingCard] = []
## The cards on the table, in play order.
var trick: Array[TrickPlay] = []
## The cards of [member hand] that may be played, and those that may not.
var legal: Array[PlayingCard] = []
var illegal: Array[PlayingCard] = []
## The seat that takes [member trick]. Meaningful when
## [member has_winner].
var winner: Hearts.Seat = Hearts.Seat.WILLIAM
var has_winner: bool = false
## What the trick costs its winner.
var points: int = 0
## The pass before hands 1 to 4.
var directions: Array[Hearts.PassDirection] = []
## Points taken in a hand and points charged for it, by seat.
var taken: Array[int] = []
var charged: Array[int] = []
## Totals at the end of a match and the seats that win it.
var totals: Array[int] = []
var winners: Array[Hearts.Seat] = []
var rows: Array[Row] = []
