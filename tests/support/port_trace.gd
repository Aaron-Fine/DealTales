# SPDX-License-Identifier: MPL-2.0
class_name PortTrace
extends RefCounted
## What a session asked of its two ports, and what a headless match
## played, as plain lines of text.
##
## tools/record_port_trace.gd writes these lines from the v0.2 code into
## tests/fixtures/v02_port_trace.json. The tests compare today's code with
## that record, so "unchanged since v0.2" is checked against v0.2 and not
## against the code under test. Only calls and fields v0.2 already had are
## used here: this file runs unchanged in a checkout of v0.2.

## Seed and hand count of each recorded session.
const SESSIONS: Array[Vector2i] = [Vector2i(4, 1), Vector2i(12, 1), Vector2i(7, 3)]
## Seed and hand count of each recorded headless match.
const MATCHES: Array[Vector2i] = [Vector2i(11, 1), Vector2i(3, 2), Vector2i(29, 4)]


static func key(entry: Vector2i) -> String:
	return "seed %d, %d hands" % [entry.x, entry.y]


static func setup(entry: Vector2i) -> HandSetup:
	var length: MatchLength = MatchLength.one_hand()
	if entry.y > 1:
		length = MatchLength.fixed_hands(entry.y)
	return HandTestSupport.seeded(entry.x, length)


## Every port call of a session played to its end, in order, with each
## line's step, key, speaker, wait and text, each animated play and the
## result.
static func session(harness: HandHarness) -> Array[String]:
	var trace: Array[String] = []
	trace.append("calls: %s" % " ".join(PackedStringArray(harness.audience.sources)))
	for index: int in range(harness.lines.lines.size()):
		var line: LessonLine = harness.lines.lines[index]
		trace.append(
			(
				"line: step %d %s speaker %d waits %s: %s"
				% [
					harness.lines.step_ids[index],
					line.key,
					line.speaker,
					line.awaits_advance,
					line.rule_text
				]
			)
		)
	var plays: PackedStringArray = PackedStringArray()
	for play: TrickPlay in harness.table.animations:
		plays.append("%d:%s" % [play.seat, play.card.id])
	trace.append("plays: %s" % " ".join(plays))
	for result: MatchResult in harness.results:
		trace.append("result: totals %s winners %s" % [result.totals, result.winners])
	return trace


## Every accepted action of a headless match and its totals.
static func played(result: MatchResult) -> Array[String]:
	var trace: Array[String] = []
	for record: HandRecord in result.hands:
		trace.append("hand %d: %s" % [record.hand_number, str(record.actions)])
	trace.append("totals: %s winners %s" % [result.totals, result.winners])
	return trace
