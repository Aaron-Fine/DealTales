# SPDX-License-Identifier: MPL-2.0
class_name Hindsight
extends RefCounted
## One trick worth looking back at once a hand is scored: the learner took
## points and a lower card of theirs would certainly have let the trick go.
## Read-only.
##
## Every card of the hand has been played by then, so nothing here was
## hidden from anybody at the table. It is certain and not a guess: a card
## that already lay on the table when the learner played outranks the lower
## one, whatever came after.

## The trick's number in its hand, from 1.
var trick: int
var points: int
## What the learner played, what would have ducked and what it ducks under.
var played: PlayingCard
var instead: PlayingCard
var above: TrickPlay


## The costliest such trick of a scored hand, or null when there is none.
## A learner who took every point has nothing to regret.
static func find(tricks: Array[TrickView]) -> Hindsight:
	var found: Hindsight = null
	var others_took: int = 0
	for index: int in range(tricks.size()):
		if not Hearts.is_learner(tricks[index].winner):
			others_took += tricks[index].result.points
			continue
		var each: Hindsight = _in_trick(tricks, index)
		if each != null and (found == null or each.points > found.points):
			found = each
	return found if others_took > 0 else null


func text() -> String:
	return (
		"Looking back: trick %d cost you %s. %s would have stayed under %s’s %s."
		% [
			trick,
			HeartsRuleText.points_text(points),
			_capital(HeartsRuleText.card_phrase(instead)),
			HandText.seat_name(above.seat),
			HeartsRuleText.rank_name(above.card.rank).to_lower()
		]
	)


static func _in_trick(tricks: Array[TrickView], index: int) -> Hindsight:
	var result: TrickResult = tricks[index].result
	if result.points <= 0:
		return null
	var highest: TrickPlay = null
	for play: TrickPlay in result.plays:
		if Hearts.is_learner(play.seat):
			break
		if play.card.suit == result.led_suit:
			if highest == null or play.card.rank > highest.card.rank:
				highest = play
	if highest == null:
		return null
	var lower: PlayingCard = null
	for later: TrickView in tricks.slice(index + 1):
		var held: PlayingCard = _learners_card(later)
		if held.suit != result.led_suit or held.rank > highest.card.rank:
			continue
		# Of several the highest: it is the one worth spending. The queen of
		# spades would have carried her own points away.
		if lower == null or held.rank > lower.rank:
			lower = held
	if lower == null:
		return null
	var made: Hindsight = Hindsight.new()
	made.trick = tricks[index].number
	made.points = result.points
	made.played = result.winning_card
	made.instead = lower
	made.above = highest
	return made


static func _learners_card(view: TrickView) -> PlayingCard:
	for play: TrickPlay in view.plays:
		if Hearts.is_learner(play.seat):
			return play.card
	return null


static func _capital(text_of: String) -> String:
	return text_of.left(1).to_upper() + text_of.substr(1)
