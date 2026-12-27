# SPDX-License-Identifier: MPL-2.0
class_name CassinoTechniques
extends RefCounted
## The ideas the three characters play Cassino by, in points of the game.
## docs/duel-games.md says where each comes from and what it was measured
## to be worth.


static func profile(character: Duel.Character) -> DuelProfile:
	var made: DuelProfile = DuelProfile.new(Duel.GameId.CASSINO)
	match character:
		Duel.Character.JAMES:
			return made.with_technique(MostCards.new()).with_technique(Build.new(), 2.0)
		Duel.Character.WILLIAM:
			return (
				made
				. with_technique(TakeWhatScores.new())
				. with_technique(Build.new())
				. with_technique(LeaveATwin.new())
				. with_technique(NoSweep.new())
			)
	return (
		made
		. with_technique(TakeWhatScores.new())
		. with_technique(Build.new(), 1.5)
		. with_technique(LeaveLittle.new())
		. with_technique(LeaveATwin.new(), 0.5)
		. with_technique(CountThePiles.new())
		. with_technique(CountDown.new())
	)


## How a card left on the table is spoken of when nothing cleverer decided.
static func say_trail(outlook: CassinoOutlook, move: DuelMove) -> DuelChoice:
	var words: String = "Nothing here can be taken."
	if outlook.can_take:
		words = "What there is to take now would open the table for more."
	elif CassinoWorth.points(move.card) == 0 and outlook.seen.hand.size() > 1:
		words = "Nothing here can be taken, and this card scores nothing by itself."
	return DuelChoice.of(move, &"trail_low", words)


## What a capture brings, for the player who made it and for the table.
static func say_take(outlook: CassinoOutlook, move: DuelMove) -> DuelChoice:
	var cards: Array[PlayingCard] = outlook.cards_of(move)
	var special: Array[PlayingCard] = []
	var spades: int = 0
	for card: PlayingCard in cards:
		if CassinoWorth.points(card) > 0:
			special.append(card)
		if card.suit == PlayingCard.Suit.SPADES:
			spades += 1
	var words: String = "That is %s for the pile" % DuelText.count_of(cards.size(), "card")
	if spades > 0:
		words += (
			", %s of them %s" % [DuelText.number(spades), "a spade" if spades == 1 else "spades"]
		)
	words += "."
	if not special.is_empty():
		words += (
			" %s %s worth %s."
			% [
				DuelText.capital(DuelText.list(special)),
				"is" if special.size() == 1 else "are",
				DuelText.points(CassinoWorth.points_in(special))
			]
		)
	var choice: DuelChoice = DuelChoice.of(move, &"take_most", words)
	choice.public_why = words
	if not special.is_empty():
		choice.reason = &"take_points"
		choice.notable = true
	return choice


class MostCards:
	extends DuelTechnique

	func _init() -> void:
		key = &"most_cards"
		title = "Take the most cards"
		idea = "Take as many cards as one card can. Having the most is worth three points."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		match move.kind:
			CassinoGame.TAKE:
				return outlook.cards_of(move).size()
			CassinoGame.BUILD:
				return 0.0
		return -DuelGame.order(move.card) * 0.01 - CassinoWorth.points(move.card)

	func explain(outlook: DuelOutlook, move: DuelMove, _instead: DuelMove) -> DuelChoice:
		var here: CassinoOutlook = outlook as CassinoOutlook
		return (
			CassinoTechniques.say_take(here, move)
			if move.kind == CassinoGame.TAKE
			else CassinoTechniques.say_trail(here, move)
		)


class TakeWhatScores:
	extends DuelTechnique

	## A card left behind is worth a little less than none taken.
	const TRAIL_COST: float = 0.05

	func _init() -> void:
		key = &"take_what_scores"
		title = "Take what scores"
		idea = "The big and little Cassino, the aces and the spades come before plain cards."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CassinoOutlook = outlook as CassinoOutlook
		if move.kind == CassinoGame.TAKE:
			var sweep: bool = here.seen.counts_sweeps and here.sweeps(move)
			return CassinoWorth.of(here.cards_of(move)) + (1.0 if sweep else 0.0)
		if move.kind == CassinoGame.TRAIL:
			return -TRAIL_COST - CassinoWorth.points(move.card) - DuelGame.order(move.card) * 0.001
		return 0.0

	func explain(outlook: DuelOutlook, move: DuelMove, _instead: DuelMove) -> DuelChoice:
		var here: CassinoOutlook = outlook as CassinoOutlook
		if move.kind == CassinoGame.TAKE:
			return CassinoTechniques.say_take(here, move)
		return CassinoTechniques.say_trail(here, move) if move.kind == CassinoGame.TRAIL else null


## Half of a build's worth and more is kept back for the risk of losing it.
class Build:
	extends DuelTechnique
	const TRUST: float = 0.6

	func _init() -> void:
		key = &"build"
		title = "Build for next turn"
		idea = (
			"Join cards into a number you hold and take them all together next turn. A build "
			+ "ties the other player’s hands: only that number takes it."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		if move.kind != CassinoGame.BUILD:
			return 0.0
		for each: CassinoBuild in (outlook as CassinoOutlook).after(move).builds:
			if each.value == move.amount:
				return CassinoWorth.of(each.cards()) * TRUST
		return 0.0

	func explain(outlook: DuelOutlook, move: DuelMove, _instead: DuelMove) -> DuelChoice:
		if move.kind != CassinoGame.BUILD:
			return null
		var number: String = DuelText.number(move.amount)
		var words: String = "Your %s takes it all next turn." % number
		if (outlook as CassinoOutlook).unseen(move.amount) == 0:
			words += " No other %s is left to take it first, though a card may raise it." % number
		else:
			words += (" Only another %s could take it first, or a card that raises it." % number)
		var choice: DuelChoice = because(move, words)
		choice.notable = true
		return choice


class NoSweep:
	extends DuelTechnique

	func _init() -> void:
		key = &"no_sweep"
		title = "Leave no sweep"
		idea = "Try not to leave a table that one card can clear."

	func matters(outlook: DuelOutlook) -> float:
		return 1.0 if (outlook as CassinoOutlook).seen.counts_sweeps else 0.0

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		return -0.4 if _is_open((outlook as CassinoOutlook).after(move)) else 0.0

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		if instead == null or not _is_open((outlook as CassinoOutlook).after(instead)):
			return null
		return because(move, "The other way would leave a table that one card can sweep.")

	static func _is_open(table: CassinoView) -> bool:
		if not table.builds.is_empty():
			return table.loose.is_empty() and table.builds.size() == 1
		if table.loose.size() == 1:
			return true
		var sum: int = 0
		for card: PlayingCard in table.loose:
			if not CassinoSums.has_number(card):
				return false
			sum += DuelGame.order(card)
		return sum > 0 and sum <= 10


class LeaveLittle:
	extends DuelTechnique

	func _init() -> void:
		key = &"leave_little"
		title = "Leave little behind"
		idea = (
			"Before a move, count which ranks are still out and what each could take from the "
			+ "table you leave."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		return -(outlook as CassinoOutlook).left_for_other(move)

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		var here: CassinoOutlook = outlook as CassinoOutlook
		if instead == null or here.left_for_other(move) >= here.left_for_other(instead):
			return null
		var card: String = DuelText.capital(HeartsRuleText.card_phrase(move.card))
		if move.kind != CassinoGame.TRAIL:
			return because(
				move, "This leaves the other player less to take than anything else would."
			)
		if here.can_take:
			return because(move, "What there is to take now would open the table for more.")
		return because(
			move, "Nothing here can be taken. %s leaves the other player less to take." % card
		)


class LeaveATwin:
	extends DuelTechnique

	func _init() -> void:
		key = &"leave_a_twin"
		title = "Leave one of a pair"
		idea = "If a card must stay on the table, leave one whose twin you hold and take it back."

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		var here: CassinoOutlook = outlook as CassinoOutlook
		if not _has_twin(here, move):
			return 0.0
		var pair: Array[PlayingCard] = [move.card, move.card]
		return CassinoWorth.of(pair) * (1.0 - here.odds_held(DuelGame.order(move.card)))

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		if instead == null or not _has_twin(outlook as CassinoOutlook, move):
			return null
		return because(
			move,
			(
				"There is another %s in the hand to take this one back with."
				% HeartsRuleText.rank_name(move.card.rank)
			)
		)

	static func _has_twin(here: CassinoOutlook, move: DuelMove) -> bool:
		if move.kind != CassinoGame.TRAIL:
			return false
		for card: PlayingCard in here.seen.hand:
			if card != move.card and card.rank == move.card.rank:
				return true
		return false


## The usual worth of a card shares three points out evenly. A card is
## worth more than that while the majority hangs in the balance and nothing
## once it is decided.
class CountThePiles:
	extends DuelTechnique
	const MOST_CARDS: int = 27
	const MOST_SPADES: int = 7

	func _init() -> void:
		key = &"count_the_piles"
		title = "Count the piles"
		idea = (
			"Remember how many cards and spades each player has. In a close race every one "
			+ "counts. Once a race is decided, none do."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		if move.kind != CassinoGame.TAKE:
			return 0.0
		var here: CassinoOutlook = outlook as CassinoOutlook
		var cards: Array[PlayingCard] = here.cards_of(move)
		var spades: int = _spades(cards)
		return (
			cards.size() * CassinoWorth.PER_CARD * _change(here.seen, false)
			+ spades * CassinoWorth.PER_SPADE * _change(here.seen, true)
		)

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		if instead == null or move.kind != CassinoGame.TAKE:
			return null
		var here: CassinoOutlook = outlook as CassinoOutlook
		var mine: int = here.seen.taken[here.seen.side].size()
		var theirs: int = here.seen.taken[Duel.other(here.seen.side)].size()
		var words: String = "The piles stand at %d cards to %d" % [mine, theirs]
		if _rate(here.seen, false) <= 0.0:
			words += ", so most cards is settled and only the others count."
		elif here.cards_of(move).size() > here.cards_of(instead).size():
			words += ", so every card counts now."
		elif _spades(here.cards_of(move)) > _spades(here.cards_of(instead)):
			words = "Most spades is still open, so a spade counts for more than a plain card."
		else:
			return null
		return because(move, words)

	## How much more a card counts than its even share: nothing as a deal
	## begins, at most as much again, and all of it less once it is settled.
	static func _change(seen: CassinoView, spades_only: bool) -> float:
		var fresh: CassinoView = CassinoView.new()
		var usual: float = _rate(fresh, spades_only)
		return minf(1.0, _rate(seen, spades_only) / usual - 1.0)

	## What one more card, or spade, adds to the chance of having the most.
	## The final count is taken to lie around the middle of what is left, the
	## closer the less is left.
	static func _rate(seen: CassinoView, spades_only: bool) -> float:
		var counts: Array[int] = [0, 0]
		for side: Duel.Seat in Duel.sides():
			var pile: Array[PlayingCard] = []
			pile.assign(seen.taken[side])
			counts[side] = _spades(pile) if spades_only else pile.size()
		var need: int = MOST_SPADES if spades_only else MOST_CARDS
		var whole: int = 13 if spades_only else 52
		if counts.max() >= need:
			return 0.0
		var open: float = whole - counts[0] - counts[1]
		var spread: float = maxf(1.0, sqrt(open) * (0.6 if spades_only else 1.0))
		var short: float = (need - counts[seen.side] - open * 0.5) / spread
		return exp(-0.5 * short * short) / (spread * sqrt(TAU))

	static func _spades(cards: Array[PlayingCard]) -> int:
		var found: int = 0
		for card: PlayingCard in cards:
			found += 1 if card.suit == PlayingCard.Suit.SPADES else 0
		return found


## An exact answer, so it outweighs every estimate.
class CountDown:
	extends DuelTechnique
	const SURE: float = 10.0

	func _init() -> void:
		key = &"count_down"
		title = "Count down the last cards"
		idea = (
			"When the deck is out, the cards you have not seen are the other player’s hand. Play "
			+ "the end through to the last card. Whoever takes last gets what is left."
		)

	func value(outlook: DuelOutlook, move: DuelMove) -> float:
		return SURE * (outlook as CassinoOutlook).ending().get(move, 0)

	func explain(outlook: DuelOutlook, move: DuelMove, instead: DuelMove) -> DuelChoice:
		if instead == null:
			return null
		var ends: Dictionary[DuelMove, int] = (outlook as CassinoOutlook).ending()
		var better: int = ends[move] - ends[instead]
		var card: String = HeartsRuleText.card_phrase(instead.card)
		return because(
			move,
			(
				(
					"The deck is out, so every card is accounted for. Played to the end, this is worth "
					+ "%s more than %s."
				)
				% [
					DuelText.points(better),
					card if card != HeartsRuleText.card_phrase(move.card) else "the other way"
				]
			)
		)
