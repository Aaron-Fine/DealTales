# SPDX-License-Identifier: MPL-2.0
class_name HeartsState
extends RefCounted
## The mutable position of one session: hands, trick, turn and scores.
##
## Readers get copies. Only [method HeartsRules.commit_play] and
## [method HeartsRules.capture_trick] change a state.

var fixture_id: StringName:
	get:
		return _fixture_id

var leader: Hearts.Seat:
	get:
		return _leader

var turn: Hearts.Seat:
	get:
		return _turn

var hearts_broken: bool:
	get:
		return _hearts_broken

var tricks_settled: int:
	get:
		return _tricks_settled

## True until the hand's first trick is captured. Always false for a
## mid-hand fixture.
var opening_trick: bool:
	get:
		return _opening_trick

var _fixture_id: StringName
var _leader: Hearts.Seat
var _turn: Hearts.Seat
var _hearts_broken: bool
var _tricks_settled: int = 0
var _opening_trick: bool = false
var _hands: Array[CardList] = []
var _captured: Array[CardList] = []
var _trick: Array[TrickPlay] = []
var _scores: Array[int] = []


func _init(
	state_fixture_id: StringName,
	state_hands: Array[CardList],
	state_leader: Hearts.Seat,
	state_hearts_broken: bool,
	state_opening_trick: bool = false
) -> void:
	_opening_trick = state_opening_trick
	_fixture_id = state_fixture_id
	_leader = state_leader
	_turn = state_leader
	_hearts_broken = state_hearts_broken
	for pile: CardList in state_hands:
		_hands.append(pile.copy())
		_captured.append(CardList.new())
		_scores.append(0)


func hand(seat: Hearts.Seat) -> Array[PlayingCard]:
	return _hands[seat].cards()


func holds(seat: Hearts.Seat, card: PlayingCard) -> bool:
	return _hands[seat].has(card)


func captured(seat: Hearts.Seat) -> Array[PlayingCard]:
	return _captured[seat].cards()


func trick() -> Array[TrickPlay]:
	return _trick.duplicate()


func score(seat: Hearts.Seat) -> int:
	return _scores[seat]


func scores() -> Array[int]:
	return _scores.duplicate()


func has_lead() -> bool:
	return not _trick.is_empty()


## Meaningful only when [method has_lead] is true.
func led_suit() -> PlayingCard.Suit:
	if _trick.is_empty():
		return PlayingCard.Suit.CLUBS
	return _trick[0].card.suit


func is_trick_complete() -> bool:
	return _trick.size() == Hearts.SEAT_COUNT


## How many of the fourteen penalty cards the seat has taken.
func penalty_cards_taken(seat: Hearts.Seat) -> int:
	var count: int = 0
	for card: PlayingCard in _captured[seat].cards():
		if card.is_penalty_card():
			count += 1
	return count


func cards_in_hands() -> int:
	var total: int = 0
	for pile: CardList in _hands:
		total += pile.size()
	return total


func cards_captured() -> int:
	var total: int = 0
	for pile: CardList in _captured:
		total += pile.size()
	return total


func duplicate_state() -> HeartsState:
	var copy: HeartsState = HeartsState.new(
		_fixture_id, _hands, _leader, _hearts_broken, _opening_trick
	)
	copy._turn = _turn
	copy._tricks_settled = _tricks_settled
	copy._trick = _trick.duplicate()
	copy._scores = _scores.duplicate()
	copy._captured.clear()
	for pile: CardList in _captured:
		copy._captured.append(pile.copy())
	return copy


## Every field of the position as one line. Two states with equal
## fingerprints are the same position.
func fingerprint() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append("fixture=%s" % _fixture_id)
	parts.append(
		(
			"leader=%d turn=%d broken=%s settled=%d opening=%s"
			% [_leader, _turn, _hearts_broken, _tricks_settled, _opening_trick]
		)
	)
	for seat: Hearts.Seat in Hearts.seats():
		parts.append(
			(
				"%s hand=[%s] captured=[%s] score=%d"
				% [Hearts.seat_key(seat), _hands[seat].ids(), _captured[seat].ids(), _scores[seat]]
			)
		)
	var plays: PackedStringArray = PackedStringArray()
	for play: TrickPlay in _trick:
		plays.append(str(play))
	parts.append("trick=[%s]" % " ".join(plays))
	return " | ".join(parts)


## Moves a validated card from a hand to the trick. Rules call this and say
## whether the card breaks hearts under the policy in play.
func place(seat: Hearts.Seat, card: PlayingCard, breaks_hearts: bool = false) -> void:
	if breaks_hearts:
		_hearts_broken = true
	_hands[seat].remove(card)
	_trick.append(TrickPlay.new(seat, card))
	_turn = Hearts.next_seat(seat)


## Gives the settled trick to its winner. Rules call this.
func capture(result: TrickResult) -> void:
	for play: TrickPlay in _trick:
		_captured[result.winner].add(play.card)
	_trick.clear()
	_scores[result.winner] += result.points
	_leader = result.winner
	_turn = result.winner
	_tricks_settled += 1
	_opening_trick = false
