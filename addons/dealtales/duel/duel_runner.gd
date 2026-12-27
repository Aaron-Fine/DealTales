# SPDX-License-Identifier: MPL-2.0
class_name DuelRunner
extends RefCounted
## Plays a whole match with nobody watching: the session of a scene, asked
## for beat after beat, with a character playing the learner's side.

const MOST_STEPS: int = 60000


## Null when the match did not end, which is a fault in the rules.
static func play(setup: DuelSetup, learner: Duel.Character) -> DuelResult:
	return play_as(setup, DuelKit.profile(setup.rules.game, learner))


## The same with a profile of the caller's own on the learner's side.
static func play_as(setup: DuelSetup, learner: DuelProfile) -> DuelResult:
	var session: DuelSession = DuelSession.new(setup, false)
	var stand_in: DuelStrategy = DuelPlanner.new(learner)
	for _step: int in range(MOST_STEPS):
		if session.next() != null:
			continue
		if session.is_match_over():
			return session.result()
		if session.is_deal_over():
			session.deal_next()
		elif not session.offer(stand_in.choose(session.view_for_stand_in()).move).allowed:
			return null
	return null
