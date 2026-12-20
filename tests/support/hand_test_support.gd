# SPDX-License-Identifier: MPL-2.0
class_name HandTestSupport
extends RefCounted
## Shared helpers for the full-hand tests. Expected results never live here.

## William holds the top of every suit. Emily holds 2♣.
const MOON_HANDS: Array[String] = [
	"AC AD AS KS QS AH KH QH JH TH 9H 8H 7H",
	"2C 3C 4C 5C 6C 7C 8C 9C TC JC QC KC 2D",
	"4S 5S 6S 7S 8S 9S TS JS 2H 3H 4H 5H 6H",
	"3D 4D 5D 6D 7D 8D 9D TD JD QD KD 2S 3S",
]


## An independent copy of the shipped standard ruleset that a test may edit.
static func standard_ruleset() -> HeartsRuleset:
	var shipped: HeartsRuleset = load(HeartsRuleset.STANDARD_PATH)
	var copy: HeartsRuleset = shipped.duplicate(true)
	return copy


## The standard ruleset with one setting changed.
static func ruleset_with(setting_id: StringName, value: int) -> HeartsRuleset:
	var ruleset: HeartsRuleset = standard_ruleset()
	ruleset.set(setting_id, value)
	return ruleset


static func rules(ruleset: HeartsRuleset = null) -> HeartsRules:
	var source: HeartsRuleset = ruleset if ruleset != null else standard_ruleset()
	return HeartsRules.new(HeartsSetup.snapshot_of(source))


## A position with the given hands, one per seat from William. Each hand is
## a space-separated list of card IDs.
static func state(
	hands: Array[String], leader: Hearts.Seat, hearts_broken: bool, opening_trick: bool
) -> HeartsState:
	var piles: Array[CardList] = []
	for hand: String in hands:
		piles.append(CardList.new(cards(hand)))
	return HeartsState.new(&"test.position", piles, leader, hearts_broken, opening_trick)


static func cards(card_ids: String) -> Array[PlayingCard]:
	var found: Array[PlayingCard] = []
	for card_id: String in card_ids.split(" ", false):
		found.append(PlayingCard.from_id(StringName(card_id)))
	return found


static func ids(some_cards: Array[PlayingCard]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for card: PlayingCard in some_cards:
		parts.append(String(card.id) if card != null else "null")
	return " ".join(parts)


static func allowed(results: Array[RuleResult]) -> String:
	var found: Array[PlayingCard] = []
	for result: RuleResult in results:
		if result.allowed:
			found.append(result.card)
	return ids(found)


static func result_for(results: Array[RuleResult], card_id: String) -> RuleResult:
	for result: RuleResult in results:
		if String(result.card.id) == card_id:
			return result
	return null


static func reason_key(results: Array[RuleResult], card_id: String) -> String:
	return String(Hearts.rule_reason_key(result_for(results, card_id).reason))


## Commits the given cards in turn order starting from the state's turn.
static func commit(hearts_rules: HeartsRules, position: HeartsState, card_ids: String) -> void:
	for card: PlayingCard in cards(card_ids):
		hearts_rules.commit_play(position, position.turn, card)


static func issue_texts(report: SetupReport) -> Array[String]:
	var texts: Array[String] = []
	for issue: SetupIssue in report.issues:
		texts.append(str(issue))
	return texts


## A written-out deal, one space-separated hand per seat from William.
static func deal(hands: Array[String], hand_number: int = 1) -> HeartsDeal:
	var packed: Array[PackedStringArray] = []
	for hand: String in hands:
		packed.append(hand.split(" ", false))
	return HeartsDeal.from_ids(&"test.deal", hand_number, packed)


## William holds the top of every suit and wins every trick he plays his
## highest card to. Emily holds 2♣.
static func moon_deal(hand_number: int = 4) -> HeartsDeal:
	return deal(MOON_HANDS, hand_number)


## The same shape, but William holds 2♦ in place of Q♠ and the learner
## holds the queen with no diamond.
static func hearts_without_queen_deal(hand_number: int = 4) -> HeartsDeal:
	return deal(
		[
			"AC AD 2D AS KS AH KH QH JH TH 9H 8H 7H",
			"2C 3C 4C 5C 6C 7C 8C 9C TC JC QC KC 2S",
			"QS 4S 5S 6S 7S 8S 9S TS 2H 3H 4H 5H 6H",
			"3D 4D 5D 6D 7D 8D 9D TD JD QD KD 3S JS",
		],
		hand_number
	)


static func lowest(cards_to_rank: Array[PlayingCard]) -> PlayingCard:
	return StrategyRule.lowest(cards_to_rank)


static func highest(cards_to_rank: Array[PlayingCard]) -> PlayingCard:
	return StrategyRule.highest(cards_to_rank)


## William plays his highest legal card and everyone else the lowest.
static func william_high(seat: Hearts.Seat, legal: Array[PlayingCard]) -> PlayingCard:
	return highest(legal) if seat == Hearts.Seat.WILLIAM else lowest(legal)


## Plays the current hand of a game to its score. [param picker] receives
## the seat and its legal cards and returns the card to play. Every seat
## passes its first three cards when a pass is due.
static func play_hand(game: HeartsGame, picker: Callable) -> void:
	var hand: HeartsRound = game.current_round
	if hand.phase == HeartsRound.Phase.PASSING:
		for seat: Hearts.Seat in Hearts.seats():
			hand.submit_pass(seat, hand.hand(seat).slice(0, 3))
		hand.exchange()
	while hand.phase == HeartsRound.Phase.PLAYING:
		var seat: Hearts.Seat = hand.turn
		var legal: Array[PlayingCard] = []
		for option: RuleResult in hand.evaluate(seat):
			if option.allowed:
				legal.append(option.card)
		var chosen: PlayingCard = picker.call(seat, legal)
		hand.play(seat, chosen)
		if hand.is_trick_complete():
			game.settle_trick()


## A prepared game with its first hand begun, or null for a refused setup.
static func begun_game(setup: HandSetup) -> HeartsGame:
	var prepared: HeartsGame = HeartsGame.new()
	if not prepared.prepare(setup).is_ok():
		return null
	prepared.begin_hand()
	return prepared


static func seeded(
	seed_value: int,
	length: MatchLength = MatchLength.one_hand(),
	visibility: Hearts.Visibility = Hearts.Visibility.CONCEALED
) -> HandSetup:
	return HandSetup.seeded(standard_ruleset(), seed_value, visibility, length)
