# SPDX-License-Identifier: MPL-2.0
class_name NarrativeCue
extends RefCounted
## One factual cue for a host story. Read-only.
##
## A cue reports what happened. It carries no judgment of skill: a forced
## play and a lucky one raise the same cue as a planned one, and
## [member has_skill_credit] is always false. The host chooses the words,
## the face, the sound and any reward.
##
## Every Hearts cue is built from public facts alone: a card played face
## up, a trick taken in the open or a displayed score. So every cue is
## [constant Audience.PUBLIC], and no cue exists whose existence would
## tell the audience about a hidden card.

## Who may learn that the cue exists.
enum Audience { PUBLIC = 1 }
## The earliest moment a host may react.
enum Release { AFTER_PLAY = 1, AFTER_TRICK = 2, AFTER_SCORE_DISPLAY = 3 }
## What the cue was read from.
enum Evidence { PUBLIC_PLAY = 1, RESOLVED_TRICK = 2, RESOLVED_SCORE = 3 }

## The version of the plain-data form of [method to_data].
const VERSION: int = 1
const UNIT: String = "points"

const QUEEN_TAKEN: StringName = &"queen_taken"
## The play that first allows a heart to be led.
const HEARTS_BROKEN: StringName = &"hearts_broken"
## A special result: one seat took every penalty card.
const MOON_SHOT: StringName = &"moon_shot"
## A different seat owns the outright lead.
const LEAD_CHANGE: StringName = &"lead_change"
## Two or more seats now share the lead.
const TIE: StringName = &"tie"
## A seat that trailed leads outright and the swing meets the threshold.
const MAJOR_REVERSAL: StringName = &"major_reversal"
## The sole winner once trailed by the configured deficit.
const COMEBACK_WIN: StringName = &"comeback_win"

## How much a kind matters when cues are grouped into one beat: a match
## result before a reversal before a special result before the routine.
const WEIGHTS: Dictionary[StringName, int] = {
	COMEBACK_WIN: 5,
	MAJOR_REVERSAL: 4,
	MOON_SHOT: 3,
	LEAD_CHANGE: 2,
	TIE: 1,
	QUEEN_TAKEN: 1,
	HEARTS_BROKEN: 1,
}

const RELEASE_KEYS: Dictionary[Release, StringName] = {
	Release.AFTER_PLAY: &"after_play",
	Release.AFTER_TRICK: &"after_trick",
	Release.AFTER_SCORE_DISPLAY: &"after_score_display",
}

const EVIDENCE_KEYS: Dictionary[Evidence, StringName] = {
	Evidence.PUBLIC_PLAY: &"public_play",
	Evidence.RESOLVED_TRICK: &"resolved_trick",
	Evidence.RESOLVED_SCORE: &"resolved_score",
}

## Stable ID, unique inside one match: what the cue is about, a slash,
## then the kind, and for a score cue the subject.
var id: StringName:
	get:
		return _id

var kind: StringName:
	get:
		return _kind

## The seat the cue is about. Meaningful when [member has_subject].
var subject: Hearts.Seat:
	get:
		return _recipient

## False for a tie, which is about [member seats].
var has_subject: bool:
	get:
		return _has_subject

## The subject under its v0.1 name.
var recipient: Hearts.Seat:
	get:
		return _recipient

var penalty: int:
	get:
		return _penalty

## The trick, or for a score cue the hand, the cue belongs to.
var trick_id: StringName:
	get:
		return _trick_id

var audience: Audience = Audience.PUBLIC:
	get:
		return Audience.PUBLIC

var release: Release = Release.AFTER_TRICK:
	get:
		return _release

var evidence: Evidence = Evidence.RESOLVED_TRICK:
	get:
		return _evidence

## The cards the cue was read from. All of them have been played.
var cards: Array[PlayingCard]:
	get:
		return _cards.duplicate()

## The seats that share the lead, for a tie.
var seats: Array[Hearts.Seat]:
	get:
		return _seats.duplicate()

## True when the three margin fields are set.
var has_margins: bool:
	get:
		return _has_margins

## The subject's margin over the best other seat before the hand, in
## points of progress. Negative when trailing. For a comeback win it is
## the deepest deficit.
var margin_before: int:
	get:
		return _margin_before

var margin_after: int:
	get:
		return _margin_after

var swing: int:
	get:
		return _margin_after - _margin_before

## The kinds of the other cues that belong to the same beat.
var related: Array[StringName]:
	get:
		return _related.duplicate()

## Always false. No cue of this milestone grades a decision.
var has_skill_credit: bool:
	get:
		return false

## True for the routine kinds a host may leave unvoiced.
var is_minor: bool:
	get:
		return WEIGHTS.get(_kind, 1) <= 2

var _id: StringName
var _kind: StringName
var _recipient: Hearts.Seat
var _has_subject: bool = true
var _penalty: int
var _trick_id: StringName
var _release: Release = Release.AFTER_TRICK
var _evidence: Evidence = Evidence.RESOLVED_TRICK
var _cards: Array[PlayingCard] = []
var _seats: Array[Hearts.Seat] = []
var _has_margins: bool = false
var _margin_before: int = 0
var _margin_after: int = 0
var _related: Array[StringName] = []


## A cue about a settled trick.
func _init(
	cue_kind: StringName, cue_trick_id: StringName, cue_recipient: Hearts.Seat, cue_penalty: int
) -> void:
	_kind = cue_kind
	_trick_id = cue_trick_id
	_recipient = cue_recipient
	_penalty = cue_penalty
	_id = StringName("%s/%s" % [cue_trick_id, cue_kind])


## The play that opened hearts, in the trick it was played to.
static func hearts_broken(trick: StringName, play: TrickPlay) -> NarrativeCue:
	var cue: NarrativeCue = NarrativeCue.new(HEARTS_BROKEN, trick, play.seat, 0)
	cue._release = Release.AFTER_PLAY
	cue._evidence = Evidence.PUBLIC_PLAY
	cue._cards = [play.card]
	return cue


## A cue read from a hand's displayed score, about one seat.
static func scored(cue_kind: StringName, hand: StringName, seat: Hearts.Seat) -> NarrativeCue:
	var cue: NarrativeCue = NarrativeCue.new(cue_kind, hand, seat, 0)
	cue._id = StringName("%s/settle/%s/%s" % [hand, cue_kind, Hearts.seat_key(seat)])
	cue._release = Release.AFTER_SCORE_DISPLAY
	cue._evidence = Evidence.RESOLVED_SCORE
	return cue


## Two or more seats share the lead after a hand.
static func tie(hand: StringName, tied: Array[Hearts.Seat]) -> NarrativeCue:
	var cue: NarrativeCue = scored(TIE, hand, tied[0])
	cue._id = StringName("%s/settle/%s" % [hand, TIE])
	cue._has_subject = false
	cue._seats = tied.duplicate()
	return cue


func with_margins(before: int, after: int) -> NarrativeCue:
	_has_margins = true
	_margin_before = before
	_margin_after = after
	return self


func with_penalty(points: int) -> NarrativeCue:
	_penalty = points
	return self


## Names the other cues of the same beat. Called once, when the hand's
## cues are grouped.
func relate(kinds: Array[StringName]) -> NarrativeCue:
	_related.clear()
	for other: StringName in kinds:
		if other != _kind and not _related.has(other):
			_related.append(other)
	return self


func weight() -> int:
	return WEIGHTS.get(_kind, 1)


## The host contract as plain data: text, whole numbers, lists and null.
## [code]skill_credit[/code] is always null.
func to_data() -> Dictionary:
	var seat_keys: Array[String] = []
	for seat: Hearts.Seat in _seats:
		seat_keys.append(String(Hearts.seat_key(seat)))
	var card_ids: Array[String] = []
	for card: PlayingCard in _cards:
		card_ids.append(String(card.id))
	var related_keys: Array[String] = []
	for other: StringName in _related:
		related_keys.append(String(other))
	var data: Dictionary = {
		"version": VERSION,
		"id": String(_id),
		"kind": String(_kind),
		"subject": null,
		"audience": "public",
		"release": String(RELEASE_KEYS[_release]),
		"evidence": String(EVIDENCE_KEYS[_evidence]),
		"unit": UNIT,
		"penalty": _penalty,
		"cards": card_ids,
		"seats": seat_keys,
		"related": related_keys,
		"skill_credit": null,
	}
	if _has_subject:
		data["subject"] = String(Hearts.seat_key(_recipient))
	if _has_margins:
		data["margin_before"] = _margin_before
		data["margin_after"] = _margin_after
		data["swing"] = swing
	return data


## Every field as one line, for comparing runs.
func fingerprint() -> String:
	return (
		"%s>%d m=%s:%d:%d seats=%s cards=%s rel=%s"
		% [
			_id,
			_recipient if _has_subject else -1,
			_has_margins,
			_margin_before,
			_margin_after,
			_seats,
			_cards,
			_related,
		]
	)
