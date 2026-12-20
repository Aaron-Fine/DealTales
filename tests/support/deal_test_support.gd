# SPDX-License-Identifier: MPL-2.0
class_name DealTestSupport
extends RefCounted
## Helpers that build related deals and replay recorded actions, for the
## tests that compare what two worlds look like from one seat.


## The same deal with one card of each of two seats changing places.
static func swapped_deal(
	dealt: HeartsDeal,
	first: Hearts.Seat,
	first_card: PlayingCard,
	second: Hearts.Seat,
	second_card: PlayingCard,
	id: StringName = &""
) -> HeartsDeal:
	var packed: Array[PackedStringArray] = []
	for seat: Hearts.Seat in Hearts.seats():
		var held: Array[PlayingCard] = dealt.hand(seat)
		if seat == first:
			held[held.find(first_card)] = second_card
		elif seat == second:
			held[held.find(second_card)] = first_card
		packed.append(HandTestSupport.ids(held).split(" ", false))
	return HeartsDeal.from_ids(dealt.deal_id if id == &"" else id, dealt.hand_number, packed)


## The same cards under another private ID and with no random state.
static func renamed_deal(dealt: HeartsDeal, id: StringName) -> HeartsDeal:
	var packed: Array[PackedStringArray] = []
	for seat: Hearts.Seat in Hearts.seats():
		packed.append(HandTestSupport.ids(dealt.hand(seat)).split(" ", false))
	return HeartsDeal.from_ids(id, dealt.hand_number, packed)


## The deal a seed gives for a hand number, under a private test ID.
static func seed_deal(seed_value: int, hand_number: int = 1) -> HeartsDeal:
	return HeartsDeal.from_random(
		&"test.private", hand_number, DealRandom.from_seed(seed_value).state
	)


## Applies recorded actions to a fresh round, exchanging once every pass is
## in. Returns false when the rules refuse one, so the history cannot be
## reached from this deal.
static func replay(hand: HeartsRound, actions: Array[HandAction]) -> bool:
	for action: HandAction in actions:
		if action.kind == HandAction.Kind.PASS:
			if not hand.submit_pass(action.seat, action.cards).allowed:
				return false
			if hand.passes_complete():
				hand.exchange()
		else:
			if not hand.play(action.seat, action.cards[0]).allowed:
				return false
			if hand.is_trick_complete():
				hand.capture()
	return true
