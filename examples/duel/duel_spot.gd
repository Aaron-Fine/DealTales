# SPDX-License-Identifier: MPL-2.0
class_name DuelSpot
extends RefCounted
## Where one card belongs on a two-player table and how it looks there. A
## stage describes the whole table as a list of these and [DuelField]
## moves the cards to match.

## The card's ID, or a name such as "other 3" for a card whose face the
## learner has not seen. An unseen card's spot says nothing else about it.
var key: StringName = &""
## Null for a card face down.
var card: PlayingCard
var at: Vector2
var scale: float = 1.0
## How far the card is turned, around its middle.
var turn: float = 0.0
## A card that is new on the table starts here, at this size and after
## this many seconds. It lies face down until it arrives.
var from: Vector2 = Vector2.INF
var from_scale: float = 0.0
var delay: float = 0.0
var enabled: bool = false
var dimmed: bool = false
var lit: bool = false
var tag: String = ""
## What a screen reader says besides the card's name.
var note: String = ""


static func of(shown: PlayingCard, where: Vector2, scaled: float = 1.0) -> DuelSpot:
	var spot: DuelSpot = DuelSpot.new()
	spot.key = shown.id
	spot.card = shown
	spot.at = where
	spot.scale = scaled
	return spot


static func back(name_of: String, where: Vector2, scaled: float = 1.0) -> DuelSpot:
	var spot: DuelSpot = DuelSpot.new()
	spot.key = StringName(name_of)
	spot.at = where
	spot.scale = scaled
	return spot
