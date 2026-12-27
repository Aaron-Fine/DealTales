# SPDX-License-Identifier: MPL-2.0
class_name CardExercise
extends RefCounted
## A standalone decision. Hosts can present these choices in their own dialogue UI.
enum Topic { PASS, CAPTURE, KEEP, PEG, KNOCK }
const TITLES: Array[String] = [
	"Hearts · Passing",
	"Cassino · Captures",
	"Cribbage · Discards",
	"Cribbage · Pegging",
	"Gin · Knock or wait"
]
## The public position as structured cards for hosts that draw their own table.
var hand: Array[PlayingCard] = []
var table: Array[PlayingCard] = []
var question: String
var options: Array[String] = []
var explanations: Array[String] = []
var values: Array[float] = []
var hints: Array[String] = []
var goal: String


static func make(topic: Topic, deal: int) -> CardExercise:
	var made: CardExercise = CardExercise.new()
	var rng: DealRandom = DealRandom.from_seed(deal)
	var deck: Array[PlayingCard] = rng.shuffled_deck()
	match topic:
		Topic.PASS:
			made._passing(deck.slice(0, 13))
		Topic.CAPTURE:
			made._capture(deck)
		Topic.KEEP:
			made._keep(deck.slice(0, 6), rng.next_below(2) == 0)
		Topic.PEG:
			made._peg(deck)
		Topic.KNOCK:
			made._knock(rng)
	for i: int in range(made.options.size() - 1, 0, -1):
		var j: int = rng.next_below(i + 1)
		for items: Array in [made.options, made.explanations, made.values]:
			var tmp: Variant = items[i]
			items[i] = items[j]
			items[j] = tmp
	return made


func best() -> int:
	return values.find(values.max())


func feedback(index: int) -> String:
	var top: int = best()
	var words: String = (
		"That fits the goal."
		if is_equal_approx(values[index], values[top])
		else "Compare with %s. %s" % [options[top], explanations[top]]
	)
	return "%s\n%s" % [explanations[index], words]


func _add(label: String, why: String, value: float) -> void:
	options.append(label)
	explanations.append(why)
	values.append(value)


func _passing(cards: Array[PlayingCard]) -> void:
	goal = "Which pass would the coach prefer? Other passes can be legal too."
	cards.sort_custom(PlayingCard.hand_order)
	hand = cards.duplicate()
	question = "Pass three to the left.   Your hand   %s" % DuelView.ids(cards)
	hints = [
		"How many spades protect your high cards?",
		"With fewer than four spades, shed dangerous spades first. Then try to empty clubs or diamonds."
	]
	var seen: SeatObservation = SeatObservation.new(Hearts.Seat.LEARNER, cards, [], [])
	var preferred: PassDecision = PositionalPass.choose(seen, 3)
	var rest: Array[PlayingCard] = cards.duplicate()
	for card: PlayingCard in preferred.cards:
		rest.erase(card)
	for group: Array[PlayingCard] in [preferred.cards, rest.slice(0, 3), rest.slice(7, 10)]:
		var left: Array[PlayingCard] = cards.duplicate()
		for card: PlayingCard in group:
			left.erase(card)
		var after: SeatObservation = SeatObservation.new(Hearts.Seat.LEARNER, left, [], [])
		var counts: Array[int] = []
		for suit: PlayingCard.Suit in [
			PlayingCard.Suit.SPADES, PlayingCard.Suit.DIAMONDS, PlayingCard.Suit.CLUBS
		]:
			counts.append(after.count_in_suit(suit))
		var why: String = (
			"Before receiving cards you keep %d spades, %d diamonds and %d clubs." % counts
		)
		if group == preferred.cards:
			why += " " + _pass_reason(preferred, seen)
		_add(DuelView.ids(group), why, 1.0 if group == preferred.cards else 0.0)


static func _pass_reason(choice: PassDecision, seen: SeatObservation) -> String:
	if choice.has_subject_suit:
		return (
			"The coach empties %s. If none come back, you can discard when that suit is led."
			% HeartsRuleText.suit_name(choice.subject_suit)
		)
	for card: PlayingCard in choice.cards:
		if card.suit == PlayingCard.Suit.SPADES and card.rank >= PlayingCard.Rank.QUEEN:
			return "The coach sheds high spades because too few lower ones can protect you."
	if seen.count_in_suit(PlayingCard.Suit.SPADES) >= PositionalPass.GUARDED_LENGTH:
		return "With long spades for cover, the coach sheds danger in the other suits first."
	return "The coach sheds hearts and high cards that could win costly tricks."


func _capture(deck: Array[PlayingCard]) -> void:
	goal = "Which capture takes the most cards, including yours?"
	hints = [
		"Look for a match and a sum.",
		"A single card can take several separate groups of its value."
	]
	var seen: CassinoView = CassinoView.new()
	for offset: int in range(0, 44, 4):
		seen.hand = deck.slice(offset, offset + 4)
		seen.loose = deck.slice(offset + 4, offset + 8)
		if _captures(seen):
			return
	seen.hand = _cards("8H 5C 7S KH")
	seen.loose = _cards("8S 3D 5H 2C")
	_captures(seen)


func _captures(seen: CassinoView) -> bool:
	var takes: Array[DuelMove] = []
	for move: DuelMove in CassinoMoves.of(seen):
		if move.kind == CassinoGame.TAKE:
			takes.append(move)
	takes.sort_custom(
		func(a: DuelMove, b: DuelMove) -> bool: return a.cards.size() > b.cards.size()
	)
	if takes.size() < 2 or takes[0].cards.size() == takes[-1].cards.size():
		return false
	hand = seen.hand.duplicate()
	table = seen.loose.duplicate()
	question = (
		"Your hand   %s     •     Table   %s" % [DuelView.ids(seen.hand), DuelView.ids(seen.loose)]
	)
	for i: int in [0, takes.size() - 1]:
		var move: DuelMove = takes[i]
		var pile: Array[PlayingCard] = CassinoWorth.taken_by(seen, move)
		_add(
			"%s takes %s" % [move.card.id, DuelView.ids(move.cards)],
			"%d cards. Immediate points total %d." % [pile.size(), CassinoWorth.points_in(pile)],
			float(pile.size())
		)
	return true


func _keep(cards: Array[PlayingCard], mine: bool) -> void:
	hand = cards.duplicate()
	goal = "Which discard gives the best estimated net count?"
	question = "%s crib     •     %s" % ["Your" if mine else "Opponent’s", DuelView.ids(cards)]
	hints = [
		"Look for pairs, runs and fifteens.",
		"Average over all 46 starters. Add your crib estimate or subtract theirs."
	]
	var keeps: Array[CribbageKeep] = CribbageKeep.all_of(cards, mine)
	for i: int in [0, 2, 7]:
		var pick: CribbageKeep = keeps[i]
		_add(
			"Discard " + DuelView.ids(pick.away),
			(
				"Keep %s. Hand %.2f, estimated crib %.2f, net %.2f."
				% [DuelView.ids(pick.kept), pick.hand_mean, pick.crib_mean, pick.worth]
			),
			pick.worth
		)


func _peg(deck: Array[PlayingCard]) -> void:
	goal = "Score the most on this play."
	hints = [
		"Look for a pair or a fifteen.",
		"Pairing scores two. A third of that rank could score six in reply."
	]
	var lead: PlayingCard = deck[0]
	table.append(lead)
	question = "They led %s. Count %d. Which card do you play?" % [lead.id, DuelGame.pips(lead)]
	for card: PlayingCard in deck.slice(1):
		var peg: CribbagePeg = CribbagePeg.of([lead, card])
		if values.has(float(peg.points)):
			continue
		hand.append(card)
		_add(
			String(card.id),
			(
				"Count %d. %s"
				% [
					DuelGame.pips(lead) + DuelGame.pips(card),
					peg.text() if peg.points > 0 else "No immediate points."
				]
			),
			float(peg.points)
		)
		if options.size() == 2:
			break


func _knock(rng: DealRandom) -> void:
	goal = "Would the coach knock or wait? Both choices are legal."
	hints = [
		"Compare deadwood with the time left.",
		"Knocking risks an undercut. More unseen ways to finish make waiting attractive."
	]
	var seen: GinView = GinView.new()
	seen.phase = GinGame.DISCARD
	seen.hand = _cards(
		str(
			[
				"3H 4H 5H 8C 8D 8S KC KD KS AC QS",
				"3H 4H 5H 8C 8D 8S KC KD KS 7D QS",
				"3H 4H 5H 8C 8D 8S KC KD KS 2D QS"
			][rng.next_below(3)]
		)
	)
	hand = seen.hand.duplicate()
	seen.stock_count = 3 + rng.next_below(27)
	seen.other_count = 10
	for card: PlayingCard in rng.shuffled_deck():
		if not seen.hand.has(card) and seen.discards.size() < 31 - seen.stock_count:
			seen.discards.append(card)
	var outlook: GinOutlook = GinOutlook.new(seen)
	var pick: GinDiscard = outlook.discards[0]
	var knock: bool = GinTechniques.ReadTheKnock.new().enough(outlook) >= pick.deadwood
	question = (
		"Hand   %s     •     Discard %s for %d deadwood. Stock %d. Unseen gin cards %d."
		% [
			DuelView.ids(seen.hand),
			pick.card.id,
			pick.deadwood,
			seen.stock_count,
			outlook.finishers(pick)
		]
	)
	var take: String = "End the deal at %d deadwood and risk an undercut." % pick.deadwood
	var wait: String = "Give the other player another turn."
	if seen.stock_count <= GinTechniques.KnockWhenCheap.LAST_TURNS:
		take += (
			" The coach knocks before the stock drops to %d and cancels the deal."
			% GinGame.STOCK_FLOOR
		)
	elif knock:
		take += (
			" The coach stops the next draw instead of chasing gin. Unseen gin cards — %d."
			% outlook.finishers(pick)
		)
	elif outlook.finishers(pick) == 0:
		wait += (
			" The coach would rather cut %d deadwood than risk an undercut this late."
			% pick.deadwood
		)
	else:
		wait += (
			" The coach thinks the chance of gin is worth risking another turn. Unseen gin cards — %d."
			% outlook.finishers(pick)
		)
	_add("Knock", take, float(knock))
	_add("Wait", wait, float(not knock))


static func _cards(ids: String) -> Array[PlayingCard]:
	var result: Array[PlayingCard] = []
	for id: String in ids.split(" "):
		result.append(PlayingCard.from_id(id))
	return result
