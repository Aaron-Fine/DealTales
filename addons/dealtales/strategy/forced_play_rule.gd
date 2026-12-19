# SPDX-License-Identifier: MPL-2.0
class_name ForcedPlayRule
extends StrategyRule
## With one legal card there is no choice to explain.


func decide(observation: SeatObservation) -> PlayDecision:
	var allowed: Array[PlayingCard] = observation.allowed_cards()
	if allowed.size() != 1:
		return null
	return PlayDecision.new(
		observation.seat, allowed[0], Hearts.StrategyReason.FORCED_PLAY, allowed
	)
