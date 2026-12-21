# SPDX-License-Identifier: MPL-2.0
class_name ScoreCues
extends RefCounted
## The cues a scored hand raises, read from displayed totals after the
## whole hand is scored, the moon adjustment included. Side-effect free.
##
## [br]- moon_shot: a seat took every penalty card. A special result, also
## when the last card was forced.
## [br]- major_reversal: the seat that now leads alone trailed before the
## hand, and its margin moved by the configured swing or more. A tie at
## either end is not a reversal.
## [br]- lead_change: a different seat leads alone than the last one that
## did. The last sole leader is kept through ties, so a seat that leads,
## is tied and leads again raises nothing. Left out when the same hand
## raises a major_reversal for that seat, which says more.
## [br]- tie: the seats that share the lead are not the seats that shared
## it before the hand.
## [br]- comeback_win: the match is over, one seat won, and at some hand
## boundary it trailed by the configured deficit or more.
##
## The hand that ends the match raises no lead_change and no tie: the
## match result names the winners itself.


static func resolve(
	hand_id: StringName,
	standing: MatchStanding,
	before: Array[int],
	score: HandScore,
	thresholds: CueThresholds,
	match_over: bool
) -> Array[NarrativeCue]:
	var cues: Array[NarrativeCue] = []
	var after: Array[int] = []
	for seat: Hearts.Seat in Hearts.seats():
		after.append(before[seat] + score.points_for(seat))
	var leading: Array[Hearts.Seat] = MatchStanding.leaders(after)
	if score.has_shooter:
		var shooter: Hearts.Seat = score.shooter
		cues.append(
			NarrativeCue.scored(NarrativeCue.MOON_SHOT, hand_id, shooter).with_penalty(
				score.raw[shooter]
			)
		)
	var reversed: bool = false
	if leading.size() == 1:
		var leader: Hearts.Seat = leading[0]
		var was: int = MatchStanding.margin(before, leader)
		var now: int = MatchStanding.margin(after, leader)
		var swing_needed: int = thresholds.major_reversal_swing
		reversed = swing_needed > 0 and was < 0 and now > 0 and now - was >= swing_needed
		if reversed:
			cues.append(_margins(NarrativeCue.MAJOR_REVERSAL, hand_id, leader, was, now))
		elif not match_over and standing.last_sole_leader != leader:
			cues.append(_margins(NarrativeCue.LEAD_CHANGE, hand_id, leader, was, now))
		var deficit: int = -standing.deepest[leader]
		if match_over and thresholds.comeback_deficit > 0:
			if deficit >= thresholds.comeback_deficit:
				cues.append(_margins(NarrativeCue.COMEBACK_WIN, hand_id, leader, -deficit, now))
	elif not match_over and leading != MatchStanding.leaders(before):
		cues.append(NarrativeCue.tie(hand_id, leading))
	var kinds: Array[StringName] = []
	for cue: NarrativeCue in cues:
		kinds.append(cue.kind)
	for cue: NarrativeCue in cues:
		cue.relate(kinds)
	return cues


static func _margins(
	kind: StringName, hand_id: StringName, seat: Hearts.Seat, was: int, now: int
) -> NarrativeCue:
	return NarrativeCue.scored(kind, hand_id, seat).with_margins(was, now)
