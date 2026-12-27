# SPDX-License-Identifier: MPL-2.0
class_name GinDrill
extends RefCounted
## One discard to practice: a turn out of a real deal, what Emily would let
## go there and the idea that decides it. It knows the learner's own
## [GinView] and nothing of the other hand.

enum Answer {
	## The card Emily would discard.
	BEST = 0,
	## Another card worth nearly as much to her.
	CLOSE = 1,
	WORSE = 2,
}

## A discard within this many points of the best one is as good as right.
const NEAR: float = 0.5
## With more right answers than this there is little to find.
const MOST_RIGHT: int = 3

var seen: GinView
## The technique that decides here. Its [member DuelTechnique.idea] is the
## hint.
var idea: DuelTechnique
var best: DuelChoice

var _planner: DuelPlanner
var _worth: Dictionary[PlayingCard, float] = {}
var _by_card: Dictionary[PlayingCard, GinDiscard] = {}


## The drill in this position, or null when it would make a poor question:
## a hand that may knock, one where nearly any card will do, or one whose
## idea makes no real difference. With [param wanted] only a drill about
## that idea will do.
static func from_view(view: GinView, profile: DuelProfile, wanted: StringName = &"") -> GinDrill:
	if view.phase != GinGame.DISCARD:
		return null
	# The cheapest hand comes first. Its cost is quick to find.
	var options: Array[GinDiscard] = GinDiscard.all_of(view)
	if options[0].deadwood <= view.limit:
		return null
	var made: GinDrill = GinDrill.new()
	made.seen = view
	made._planner = DuelPlanner.new(profile)
	made.best = made._planner.choose(view)
	for technique: DuelTechnique in profile.techniques():
		if technique.key == made.best.reason:
			made.idea = technique
	if made.idea == null or (wanted != &"" and made.idea.key != wanted):
		return null
	for each: GinDiscard in options:
		made._by_card[each.card] = each
	var worth: Dictionary[DuelMove, float] = made._planner.worth(view)
	for move: DuelMove in worth:
		made._worth[move.card] = worth[move]
	return made if made._is_worth_asking(profile) else null


func _is_worth_asking(profile: DuelProfile) -> bool:
	if right_cards().size() > MOST_RIGHT:
		return false
	if idea.key == &"dearest_loose":
		return _is_plainly_dearest()
	# Whoever misses the idea has to end up with a card that is wrong.
	var without: DuelChoice = DuelPlanner.new(profile.without(idea.key)).choose(seen)
	return answer(without.move.card) == Answer.WORSE


## “It costs the most” has to be true of the best card alone. Where another
## loose card costs as much and is still worse, the reason would mislead.
func _is_plainly_dearest() -> bool:
	for card: PlayingCard in _worth:
		var each: GinDiscard = discard(card)
		if answer(card) == Answer.WORSE and not each.in_meld:
			if each.pips() >= discard(best_card()).pips():
				return false
	return true


func best_card() -> PlayingCard:
	return best.move.card


## The cards that count as right.
func right_cards() -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	for card: PlayingCard in _worth:
		if answer(card) != Answer.WORSE:
			found.append(card)
	return found


func answer(card: PlayingCard) -> Answer:
	if card == best_card():
		return Answer.BEST
	return Answer.CLOSE if _worth[card] >= _worth[best_card()] - NEAR else Answer.WORSE


## What letting a card go leaves. Null for the one just taken from the
## pile, which may not go back.
func discard(card: PlayingCard) -> GinDiscard:
	return _by_card.get(card)


## Why Emily's card goes and not this one, by the idea that speaks loudest
## between the two.
func reason_against(card: PlayingCard) -> String:
	if card == best_card():
		return best.why
	var mine: GinDiscard = discard(card)
	if mine.in_meld and mine.deadwood > discard(best_card()).deadwood:
		return (
			"%s is part of a meld, and without it your loose cards cost %d."
			% [DuelText.capital(HeartsRuleText.card_phrase(card)), mine.deadwood]
		)
	var told: DuelChoice = _planner.compare(seen, best.move, DuelMove.of(GinGame.DISCARD, card))
	var side_by_side: String = _side_by_side(told.reason, discard(best_card()), mine)
	return told.why if side_by_side.is_empty() else side_by_side


## The ideas that count something can say both numbers. Empty when this
## one does not, or when its number does not speak for the best card.
func _side_by_side(reason: StringName, theirs: GinDiscard, mine: GinDiscard) -> String:
	var better: String = DuelText.capital(HeartsRuleText.card_phrase(theirs.card))
	var worse: String = HeartsRuleText.card_phrase(mine.card)
	match reason:
		&"dearest_loose":
			if mine.pips() < theirs.pips():
				return (
					"%s costs %d if it stays loose, and %s only %d."
					% [better, theirs.pips(), worse, mine.pips()]
				)
		&"no_partner":
			var few: int = theirs.partners(seen.hand)
			var many: int = mine.partners(seen.hand)
			if few < many:
				return (
					"%s has %s in your hand, and %s has %s."
					% [better, DuelText.count_of(few, "partner"), worse, DuelText.number(many)]
				)
		&"most_helped":
			var more: int = theirs.helpers(seen).size()
			var fewer: int = mine.helpers(seen).size()
			if more > fewer:
				return (
					"Without %s, %s would still help your hand. Without %s, only %s would."
					% [
						HeartsRuleText.card_phrase(theirs.card),
						DuelText.count_of(more, "unseen card"),
						worse,
						DuelText.number(fewer) if fewer > 0 else "none"
					]
				)
	return ""
