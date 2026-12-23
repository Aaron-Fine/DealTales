# SPDX-License-Identifier: MPL-2.0
class_name DuelBeat
extends RefCounted
## One moment of a match for a scene to show: something that happened or
## something that is said, never both.

var event: DuelEvent
var line: DuelLine


static func happened(what: DuelEvent) -> DuelBeat:
	var beat: DuelBeat = DuelBeat.new()
	beat.event = what
	return beat


static func said(what: DuelLine) -> DuelBeat:
	var beat: DuelBeat = DuelBeat.new()
	beat.line = what
	return beat
