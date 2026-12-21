# SPDX-License-Identifier: MPL-2.0
class_name PraiseVoices
extends RefCounted
## Who may praise a standout play, in how many ways and how often. A host
## sets it to match the praise lines it has authored.
##
## The three bots take turns in table order. Each has a number of
## variations of the one generic praise line, and none says the same
## variation twice running. That needs two variations at least. A bot with
## none never praises and is passed over.
##
## The numbers are data. Nothing in the planner knows how many variations
## a bot has.

## The bots in the order they take turns.
const SPEAKERS: Array[Hearts.Speaker] = [
	Hearts.Speaker.WILLIAM, Hearts.Speaker.EMILY, Hearts.Speaker.JAMES
]
const MIN_VARIANTS: int = 2
const MAX_VARIANTS: int = 4
## Three variations a bot, as drafted in docs/content-bill.md.
const DEFAULT_VARIANTS: int = 3
## See docs/content-bill.md, "How often a play stands out".
const DEFAULT_PER_HAND: int = 1
## A hand has thirteen tricks and a trick at most one standout, so no
## larger limit means anything. The snapshot reader uses the same bound.
const MAX_PER_HAND: int = 13

## How many variations each bot has, in the order of [constant SPEAKERS].
## Each is zero or from [constant MIN_VARIANTS] to [constant MAX_VARIANTS].
var variants: Array[int] = [DEFAULT_VARIANTS, DEFAULT_VARIANTS, DEFAULT_VARIANTS]
## The most praise lines said in one hand, up to
## [constant MAX_PER_HAND]. Zero means none is ever said.
## The cue is raised either way.
var per_hand: int = DEFAULT_PER_HAND


static func of(counts: Array[int], most_per_hand: int = DEFAULT_PER_HAND) -> PraiseVoices:
	var voices: PraiseVoices = PraiseVoices.new()
	voices.variants = counts.duplicate()
	voices.per_hand = most_per_hand
	return voices


func is_valid() -> bool:
	if per_hand < 0 or per_hand > MAX_PER_HAND or variants.size() != SPEAKERS.size():
		return false
	for count: int in variants:
		if count != 0 and (count < MIN_VARIANTS or count > MAX_VARIANTS):
			return false
	return true


func duplicate_voices() -> PraiseVoices:
	return PraiseVoices.of(variants, per_hand)


func count_for(speaker: Hearts.Speaker) -> int:
	var index: int = SPEAKERS.find(speaker)
	return variants[index] if index >= 0 else 0


## The bot whose turn it is once [param said] praise lines have been said
## in the session. Only the bots with a variation take turns. TABLE when
## no bot has any.
func speaker_after(said: int) -> Hearts.Speaker:
	var voiced: Array[Hearts.Speaker] = []
	for speaker: Hearts.Speaker in SPEAKERS:
		if count_for(speaker) > 0:
			voiced.append(speaker)
	if voiced.is_empty():
		return Hearts.Speaker.TABLE
	return voiced[posmod(said, voiced.size())]


## The variation a bot says next, counted from 1: the one after
## [param last], the one it said before, and the first again after its
## last. Zero for [param last] means it has said none yet.
func variant_after(speaker: Hearts.Speaker, last: int) -> int:
	var count: int = count_for(speaker)
	if count <= 0:
		return 0
	return 1 + posmod(last, count)


func fingerprint() -> String:
	return "%s/%d" % [variants, per_hand]
