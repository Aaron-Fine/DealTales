# SPDX-License-Identifier: MPL-2.0
class_name CribbagePeg
extends RefCounted
## What a card scores in the play, from the cards laid since the count
## last started again.

const LIMIT: int = 31

var points: int = 0
## What it was for, "fifteen for 2" and so on.
var words: PackedStringArray = PackedStringArray()
## The cards that made the score.
var cards: Array[PlayingCard] = []


## The score for the last card of [param laid].
static func of(laid: Array[PlayingCard]) -> CribbagePeg:
	var peg: CribbagePeg = CribbagePeg.new()
	var sum: int = total(laid)
	if sum == 15:
		peg._add(2, "fifteen for 2", laid)
	if sum == LIMIT:
		peg._add(2, "thirty-one for 2", laid)
	var same: int = _same_at_end(laid)
	if same >= 2:
		var worth: int = same * (same - 1)
		var name: String = ["a pair", "three of a kind", "four of a kind"][same - 2]
		peg._add(worth, "%s for %d" % [name, worth], laid.slice(-same))
	var run: int = _run_at_end(laid)
	if run >= 3:
		peg._add(run, "a run of %s for %d" % [DuelText.number(run), run], laid.slice(-run))
	return peg


static func total(laid: Array[PlayingCard]) -> int:
	var sum: int = 0
	for card: PlayingCard in laid:
		sum += DuelGame.pips(card)
	return sum


func text() -> String:
	return " and ".join(words)


func _add(worth: int, name: String, from: Array[PlayingCard]) -> void:
	points += worth
	words.append(name)
	for card: PlayingCard in from:
		if not cards.has(card):
			cards.append(card)


static func _same_at_end(laid: Array[PlayingCard]) -> int:
	var same: int = 0
	for index: int in range(laid.size() - 1, -1, -1):
		if laid[index].rank != laid[-1].rank:
			break
		same += 1
	return same


## The longest run made by the last cards in whatever order they came.
static func _run_at_end(laid: Array[PlayingCard]) -> int:
	for length: int in range(mini(laid.size(), 7), 2, -1):
		var orders: PackedInt32Array = PackedInt32Array()
		for card: PlayingCard in laid.slice(-length):
			orders.append(DuelGame.order(card))
		orders.sort()
		var unbroken: bool = true
		for index: int in range(1, length):
			unbroken = unbroken and orders[index] == orders[index - 1] + 1
		if unbroken:
			return length
	return 0
