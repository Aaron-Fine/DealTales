# SPDX-License-Identifier: MPL-2.0
class_name TeachingPlanner
extends RefCounted
## Decides what may be said about an action, once the action is chosen.
## Every function is a question with no side effect: it reads the context
## and the event and returns the lines to deliver, possibly none. It never
## changes a decision, a state or the [TeachingMemory]. The session delivers
## the lines and records them.
##
## The rules, in the order they are applied:
## [br]1. Level. OFF plans nothing. RULES plans the table's explanations.
## FULL adds the bots' reasons.
## [br]2. Skip. While the learner hurries to their turn nothing is planned,
## and nothing counts as taught.
## [br]3. Visibility. A bot's reason rests on its own cards, so it is voiced
## only when every hand is face up. With hands concealed no reason, no
## private card and no private highlight is planned at all. What is left is
## public: a void is explained only after an off-suit card shows it.
## [br]4. New concepts. A table explanation is given once per session. A
## reason whose concept is new is voiced.
## [br]5. Repetition. Once its concept is known, a ROUTINE reason is not
## voiced again and a NOTABLE one is voiced once per hand for each seat and
## subject, the subject being the suit or seat the reason is about. A
## SILENT reason, a forced play or the plain lowest card, is never voiced,
## so no choice is invented where there was none.
## [br]6. Evidence. A line raises only cards the audience can see now, and
## its text comes from [HeartsReasonText], which claims no more than the
## decision's own evidence.
## [br]7. Praise. At FULL only, and only for a standout_play cue that is
## fresh: the judge decided, never the planner. The bots take turns, none
## repeats its last variation, and a hand gets at most the configured
## number. See [method after_trick].


## Before the first action of a hand: the objective, then the pass.
static func hand_start(
	context: TeachingContext,
	view: TableSnapshot,
	direction: Hearts.PassDirection,
	multiple: bool = true
) -> Array[TeachingRequest]:
	var requests: Array[TeachingRequest] = []
	if not context.explains_rules():
		return requests
	var rules: HeartsRulesSnapshot = context.rules
	if not context.memory.knows(TeachingConcept.OBJECTIVE):
		var objective: LessonLine = LessonLine.new(
			LessonLine.INTRO_OBJECTIVE, Hearts.Speaker.TABLE, true, view.penalty_cards(rules)
		)
		objective.with_points(rules.heart_points, rules.queen_of_spades_points)
		objective.rule_text = HeartsRuleText.objective_text(
			rules.heart_points, rules.queen_of_spades_points
		)
		requests.append(_concept(objective, TeachingConcept.OBJECTIVE))
	var passes: bool = direction != Hearts.PassDirection.HOLD
	var none: Array[PlayingCard] = []
	var later: Array[Hearts.PassDirection] = []
	if multiple:
		later = _later_passes(rules, view.hand_number)
	if passes and not context.memory.knows(TeachingConcept.PASSING):
		var passing: LessonLine = LessonLine.new(
			LessonLine.EXPLAIN_PASSING, Hearts.Speaker.TABLE, true, none
		)
		passing.rule_text = HeartsReasonText.passing_text(
			direction, rules.policies.pass_count, later
		)
		if context.level == Commentary.Level.FULL:
			passing.rule_text += " Try passing high spades and other high cards. Keep low cards."
		requests.append(_concept(passing, TeachingConcept.PASSING))
	elif not passes and not later.is_empty() and not context.memory.told_no_pass(view.hand_number):
		# A passing hand's prompt names its direction. A hand with no pass
		# has no prompt, so it is told once that nothing is passed.
		var hold: LessonLine = LessonLine.new(
			LessonLine.NOTE_NO_PASS, Hearts.Speaker.TABLE, true, none
		)
		hold.rule_text = HeartsReasonText.no_pass_text(later[0])
		var taught: Array[StringName] = []
		requests.append(
			TeachingRequest.new(TeachingRequest.Kind.CONCEPT, hold, taught).about_hold(
				view.hand_number
			)
		)
	return requests


## The pass of each of the next three hands, or nothing when the direction
## is the same in every hand. Read from the rules in play.
static func _later_passes(
	snapshot: HeartsRulesSnapshot, hand_number: int
) -> Array[Hearts.PassDirection]:
	var rules: HeartsRules = HeartsRules.new(snapshot)
	var later: Array[Hearts.PassDirection] = []
	var changes: bool = false
	for step: int in range(1, 4):
		later.append(rules.pass_direction(hand_number + step))
		changes = changes or later[step - 1] != rules.pass_direction(hand_number)
	if not changes:
		later.clear()
	return later


## After the exchange is shown: at most one bot explains its pass, the
## first in table order with something worth saying.
static func after_pass(
	context: TeachingContext, decisions: Array[PassDecision], direction: Hearts.PassDirection
) -> Array[TeachingRequest]:
	var requests: Array[TeachingRequest] = []
	if not context.voices_reasons():
		return requests
	for decision: PassDecision in decisions:
		var entry: ReasonEntry = ReasonCatalogue.strategy(decision.reason)
		var subject: int = decision.subject_suit if decision.has_subject_suit else -1
		var said_key: String = _said_key(decision.seat, entry, subject, -1)
		if Hearts.is_learner(decision.seat) or not _is_worth_saying(context, entry, said_key):
			continue
		var line: LessonLine = LessonLine.new(
			entry.key, Hearts.speaker_for(decision.seat), true, decision.cards
		)
		line.pass_decision = decision
		line.about_seat(decision.seat)
		line.rule_text = HeartsReasonText.pass_text(
			decision, Hearts.pass_target(decision.seat, direction)
		)
		requests.append(_reason(line, entry, said_key))
		break
	return requests


## A bot has chosen its card and has not played it yet. [param seen] is the
## observation it chose from.
static func before_bot_play(
	context: TeachingContext, decision: PlayDecision, seen: SeatObservation
) -> Array[TeachingRequest]:
	var requests: Array[TeachingRequest] = []
	if not context.voices_reasons() or Hearts.is_learner(decision.seat):
		return requests
	var entry: ReasonEntry = ReasonCatalogue.strategy(decision.reason)
	var suit: int = decision.subject_suit if decision.has_subject_suit else -1
	var about: int = decision.subject_seat if decision.has_subject_seat else -1
	var said_key: String = _said_key(decision.seat, entry, suit, about)
	if not _is_worth_saying(context, entry, said_key):
		return requests
	var line: LessonLine = LessonLine.new(
		entry.key, Hearts.speaker_for(decision.seat), true, _visible(decision, seen)
	)
	line.decision = decision
	line.card = decision.card
	line.about_seat(decision.seat)
	if seen.has_lead():
		line.with_led_suit(seen.led_suit())
	for option: RuleResult in seen.options:
		if option.card == decision.card:
			line.rule_result = option
	line.rule_text = HeartsReasonText.play_text(decision, seen)
	requests.append(_reason(line, entry, said_key))
	return requests


## A card has been played and shown. Only what the play made public is
## explained: the opening lead, a void, hearts opened.
static func after_play(
	context: TeachingContext, play: TrickPlay, verdict: RuleResult, broke_hearts: bool
) -> Array[TeachingRequest]:
	var requests: Array[TeachingRequest] = []
	if not context.explains_rules():
		return requests
	var shown: Array[PlayingCard] = [play.card]
	var memory: TeachingMemory = context.memory
	var leads_two: bool = verdict.reason == Hearts.RuleReason.LEADS_TWO_OF_CLUBS
	if leads_two and not memory.knows(TeachingConcept.OPENING_LEAD):
		var opening: LessonLine = LessonLine.new(
			LessonLine.EXPLAIN_OPENING_LEAD, Hearts.Speaker.TABLE, true, shown
		)
		opening.rule_text = HeartsReasonText.opening_lead_text(play.seat)
		requests.append(_about(opening, play, TeachingConcept.OPENING_LEAD))
	var off_suit: bool = verdict.has_led_suit and play.card.suit != verdict.led_suit
	if off_suit and not memory.knows(TeachingConcept.VOID_DISCARD):
		var void_line: LessonLine = LessonLine.new(
			LessonLine.EXPLAIN_VOID_DISCARD, Hearts.Speaker.TABLE, true, shown
		)
		void_line.with_led_suit(verdict.led_suit)
		void_line.rule_text = HeartsReasonText.void_discard_text(play.seat, verdict.led_suit)
		requests.append(_about(void_line, play, TeachingConcept.VOID_DISCARD))
	var may_always_lead: bool = (
		context.rules.policies.hearts_breaking == HeartsPolicies.HeartsBreaking.ANY_TIME
	)
	var explains_break: bool = broke_hearts and not may_always_lead
	if explains_break and not memory.knows(TeachingConcept.BREAKING_HEARTS):
		var broken: LessonLine = LessonLine.new(
			LessonLine.EXPLAIN_HEARTS_BROKEN, Hearts.Speaker.TABLE, true, shown
		)
		broken.rule_text = HeartsReasonText.hearts_broken_text(play.card)
		requests.append(_about(broken, play, TeachingConcept.BREAKING_HEARTS))
	return requests


## The concepts a settled trick teaches when its result line waits for the
## learner: who wins a trick, the first time, and what points cost, the
## first time a trick holds any. Empty means the line does not wait.
static func trick_concepts(context: TeachingContext, trick: TrickResult) -> Array[StringName]:
	var concepts: Array[StringName] = []
	if not context.explains_rules():
		return concepts
	if not context.memory.knows(TeachingConcept.TRICK_WINNER):
		concepts.append(TeachingConcept.TRICK_WINNER)
	if trick.points > 0 and not context.memory.knows(TeachingConcept.PENALTIES):
		concepts.append(TeachingConcept.PENALTIES)
	return concepts


## The request for a trick's result line that waits.
static func trick_request(line: LessonLine, concepts: Array[StringName]) -> TeachingRequest:
	return TeachingRequest.new(TeachingRequest.Kind.CONCEPT, line, concepts)


## A trick is settled and collected and its cues are released. When the
## beat holds a fresh standout_play about the learner, one bot praises it.
##
## The cue must be fresh, so a hand played again or a resumed match does
## not praise the same play twice. Whose turn it is and which variation
## comes next are read from the memory, which the session updates once the
## learner has advanced past the line: a line dropped by a skip is not
## counted and the same bot is asked next time.
##
## The line raises the card the play was compared with, which is still in
## the learner's hand, only when every hand is face up. With hands
## concealed it raises nothing, its text names no unplayed card, and the
## verdict and the cues it carries name none either.
static func after_trick(context: TeachingContext, beat: CueBeat) -> Array[TeachingRequest]:
	var requests: Array[TeachingRequest] = []
	if beat == null or not context.praises():
		return requests
	var cue: NarrativeCue = null
	for fresh: NarrativeCue in beat.fresh:
		if fresh.kind == NarrativeCue.STANDOUT_PLAY and fresh.has_skill_credit:
			cue = fresh
	if cue == null or not Hearts.is_learner(cue.subject):
		return requests
	var voices: PraiseVoices = context.voices
	var memory: TeachingMemory = context.memory
	if memory.praise_in_hand() >= voices.per_hand:
		return requests
	var speaker: Hearts.Speaker = voices.speaker_after(memory.praise_count())
	if speaker == Hearts.Speaker.TABLE:
		return requests
	var variation: int = voices.variant_after(speaker, memory.last_variant(speaker))
	var open: bool = context.visibility == Hearts.Visibility.OPEN
	var raised: Array[PlayingCard] = []
	# A presenter may show every argument of a line. With hands concealed
	# the line gets the judgment, and the cues of the beat, without the
	# cards the play was compared with.
	var shown: StandoutVerdict = cue.verdict
	var told: Array[NarrativeCue] = []
	if open:
		raised.append(shown.alternative)
		told = beat.cues
	else:
		shown = shown.without_held_cards()
		for other: NarrativeCue in beat.cues:
			told.append(other.for_audience())
	var line: LessonLine = LessonLine.new(LessonLine.praise_key(variation), speaker, true, raised)
	line.variant = variation
	line.standout = shown
	line.cues = told
	line.card = shown.chosen
	line.about_seat(cue.subject)
	line.with_led_suit(shown.winning.suit)
	line.rule_text = HeartsReasonText.standout_text(shown, open)
	var none: Array[StringName] = []
	var grounds: Array[ReasonEntry.Ground] = [
		ReasonEntry.Ground.OBSERVATION, ReasonEntry.Ground.DEDUCTION
	]
	requests.append(
		TeachingRequest.new(TeachingRequest.Kind.PRAISE, line, none).saying("", grounds)
	)
	return requests


## The one line for the cues a scored hand raised, said after the score.
## Several cues make one line, keyed by the weightiest, so a hand gets one
## reaction. At RULES only a beat that holds more than routine news is
## said: a moon, a reversal or a comeback. At FULL a lead change and a tie
## are said too, and a bot the beat is about says the line itself. Scores
## are public, so this is the same with hands concealed.
static func hand_end(
	context: TeachingContext, beat: CueBeat, board: ScoreBoard
) -> Array[TeachingRequest]:
	var requests: Array[TeachingRequest] = []
	if beat == null or context.level == Commentary.Level.OFF:
		return requests
	var headline: NarrativeCue = beat.headline
	var full: bool = context.level == Commentary.Level.FULL
	if headline.is_minor and not full:
		return requests
	var speaker: Hearts.Speaker = Hearts.Speaker.TABLE
	if full and headline.has_subject and not Hearts.is_learner(headline.subject):
		speaker = Hearts.speaker_for(headline.subject)
	var none: Array[PlayingCard] = []
	var line: LessonLine = LessonLine.new(LessonLine.cue_key(headline.kind), speaker, true, none)
	line.cues = beat.cues
	line.score_board = board
	line.rule_text = HeartsCueText.beat_text(beat, board)
	if headline.has_subject:
		line.about_seat(headline.subject)
	var concepts: Array[StringName] = []
	if beat.has_kind(NarrativeCue.MOON_SHOT):
		concepts.append(TeachingConcept.MOON)
	var observed: Array[ReasonEntry.Ground] = [ReasonEntry.Ground.OBSERVATION]
	requests.append(
		TeachingRequest.new(TeachingRequest.Kind.CUE, line, concepts).saying("", observed)
	)
	return requests


static func _is_worth_saying(context: TeachingContext, entry: ReasonEntry, said: String) -> bool:
	if entry.voice == ReasonEntry.Voice.SILENT:
		return false
	if not context.memory.knows(entry.concept):
		return true
	return entry.voice == ReasonEntry.Voice.NOTABLE and not context.memory.has_said(said)


## The seat, the reason and what the reason is about. A second line with
## the same key in one hand would add nothing.
static func _said_key(seat: Hearts.Seat, entry: ReasonEntry, suit: int, about: int) -> String:
	return "%d/%s/%d/%d" % [seat, entry.key, suit, about]


## The supporting cards the audience can see now: the seat's own, which are
## face up, and the cards on the table. A card from an earlier trick stays
## in the decision for the text and is not raised.
static func _visible(decision: PlayDecision, seen: SeatObservation) -> Array[PlayingCard]:
	var held: Array[PlayingCard] = seen.hand
	var on_table: Array[PlayingCard] = []
	for play: TrickPlay in seen.trick:
		on_table.append(play.card)
	var cards: Array[PlayingCard] = []
	for card: PlayingCard in decision.supporting_cards:
		if held.has(card) or on_table.has(card):
			cards.append(card)
	return cards


static func _concept(line: LessonLine, concept: StringName) -> TeachingRequest:
	var concepts: Array[StringName] = [concept]
	var rule: Array[ReasonEntry.Ground] = [ReasonEntry.Ground.RULE]
	return TeachingRequest.new(TeachingRequest.Kind.CONCEPT, line, concepts).saying("", rule)


static func _about(line: LessonLine, play: TrickPlay, concept: StringName) -> TeachingRequest:
	line.card = play.card
	line.about_seat(play.seat)
	return _concept(line, concept)


static func _reason(line: LessonLine, entry: ReasonEntry, said_key: String) -> TeachingRequest:
	var concepts: Array[StringName] = [entry.concept]
	return TeachingRequest.new(TeachingRequest.Kind.REASON, line, concepts).saying(
		said_key, entry.bases
	)
