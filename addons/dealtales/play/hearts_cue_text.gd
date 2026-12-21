# SPDX-License-Identifier: MPL-2.0
class_name HeartsCueText
extends RefCounted
## Factual wording for the cues a scored hand raised. Like [HandText] it
## holds no character dialogue. Every number comes from the cue or from
## the displayed score, and no sentence says how well anyone played.


## One sentence per cue, the weightiest first.
static func beat_text(beat: CueBeat, board: ScoreBoard) -> String:
	var sentences: PackedStringArray = PackedStringArray()
	for cue: NarrativeCue in beat.cues:
		var text: String = cue_text(cue, board)
		if text != "":
			sentences.append(text)
	return " ".join(sentences)


static func cue_text(cue: NarrativeCue, board: ScoreBoard) -> String:
	var seat: Hearts.Seat = cue.subject
	var text: String = ""
	match cue.kind:
		NarrativeCue.COMEBACK_WIN:
			text = (
				"%s once trailed by %s and %s the match."
				% [HandText.seat_name(seat), _points(-cue.margin_before), _verb(seat, "wins")]
			)
		NarrativeCue.MAJOR_REVERSAL:
			text = (
				"%s trailed by %s before this hand and now %s by %s."
				% [
					HandText.seat_name(seat),
					_points(-cue.margin_before),
					_verb(seat, "leads"),
					_points(cue.margin_after),
				]
			)
		NarrativeCue.MOON_SHOT:
			var other: Hearts.Seat = Hearts.next_seat(seat)
			text = (
				(
					"%s took every penalty card, %s. That is shooting the moon:"
					+ " %s %s %d for the hand and every other seat scores %d."
				)
				% [
					HandText.seat_name(seat),
					_points(board.taken[seat]),
					_mid(seat),
					_verb(seat, "scores"),
					board.points[seat],
					board.points[other],
				]
			)
		NarrativeCue.LEAD_CHANGE:
			text = (
				"%s now %s by %s."
				% [HandText.seat_name(seat), _verb(seat, "leads"), _points(cue.margin_after)]
			)
		NarrativeCue.TIE:
			text = "%s now share the lead." % _names(cue.seats)
	return text


## "William, Emily and James", with the learner as "you".
static func _names(seats: Array[Hearts.Seat]) -> String:
	var names: PackedStringArray = PackedStringArray()
	for seat: Hearts.Seat in seats:
		names.append(_mid(seat) if names.size() > 0 else HandText.seat_name(seat))
	if names.size() < 2:
		return ", ".join(names)
	var last: String = names[names.size() - 1]
	names.remove_at(names.size() - 1)
	return "%s and %s" % [", ".join(names), last]


static func _points(count: int) -> String:
	return "1 point" if count == 1 else "%d points" % count


static func _mid(seat: Hearts.Seat) -> String:
	return "you" if Hearts.is_learner(seat) else HandText.seat_name(seat)


static func _verb(seat: Hearts.Seat, third_person: String) -> String:
	return third_person.trim_suffix("s") if Hearts.is_learner(seat) else third_person
