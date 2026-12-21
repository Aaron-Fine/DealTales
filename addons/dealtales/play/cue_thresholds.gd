# SPDX-License-Identifier: MPL-2.0
class_name CueThresholds
extends RefCounted
## How large a turn of the score must be before it is called one. A host
## sets these per game and scoring variant after looking at real matches.
## Zero switches the cue off, which is the default: no corpus has been
## reviewed yet.

## The least swing, in points of margin, for a major_reversal.
var major_reversal_swing: int = 0
## The least deficit, in points of margin, a winner must have come back
## from for a comeback_win.
var comeback_deficit: int = 0


static func of(reversal_swing: int, deficit: int) -> CueThresholds:
	var thresholds: CueThresholds = CueThresholds.new()
	thresholds.major_reversal_swing = reversal_swing
	thresholds.comeback_deficit = deficit
	return thresholds


func is_valid() -> bool:
	return major_reversal_swing >= 0 and comeback_deficit >= 0


func duplicate_thresholds() -> CueThresholds:
	return CueThresholds.of(major_reversal_swing, comeback_deficit)


func fingerprint() -> String:
	return "%d/%d" % [major_reversal_swing, comeback_deficit]
