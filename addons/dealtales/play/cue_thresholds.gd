# SPDX-License-Identifier: MPL-2.0
class_name CueThresholds
extends RefCounted
## How large a turn of the score, or how good a play, must be before it
## is called one. A host sets these per game and scoring variant after
## looking at real matches. Zero switches a cue off. The two score cues are
## off by default: no corpus of matches has been reviewed for them yet.

## The default for [member standout_points]. See docs/content-bill.md,
## "How often a play stands out", for the sample it was chosen from.
const DEFAULT_STANDOUT_POINTS: int = 3

## The least swing, in points of margin, for a major_reversal.
var major_reversal_swing: int = 0
## The least deficit, in points of margin, a winner must have come back
## from for a comeback_win.
var comeback_deficit: int = 0
## The least points a play must certainly avoid or shed in its trick for a
## standout_play. Counted in the points of the rules in play. Zero means
## no play is ever judged a standout.
var standout_points: int = DEFAULT_STANDOUT_POINTS


static func of(
	reversal_swing: int, deficit: int, standout: int = DEFAULT_STANDOUT_POINTS
) -> CueThresholds:
	var thresholds: CueThresholds = CueThresholds.new()
	thresholds.major_reversal_swing = reversal_swing
	thresholds.comeback_deficit = deficit
	thresholds.standout_points = standout
	return thresholds


func is_valid() -> bool:
	return major_reversal_swing >= 0 and comeback_deficit >= 0 and standout_points >= 0


func duplicate_thresholds() -> CueThresholds:
	return CueThresholds.of(major_reversal_swing, comeback_deficit, standout_points)


func fingerprint() -> String:
	return "%d/%d/%d" % [major_reversal_swing, comeback_deficit, standout_points]
