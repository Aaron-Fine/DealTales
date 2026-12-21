# SPDX-License-Identifier: MPL-2.0
class_name HandSceneDriver
extends ExampleDriver
## Plays the full-hand scene in a headless test by real key events, choosing
## from the typed [HandObservation] the way the scripted rendered run does.
## Waiting is by condition, never by a guess at how long something takes.

const PLAY_PATH: String = "res://examples/play/play.tscn"
const INPUT_PHASES: Array[HandObservation.Phase] = [
	HandObservation.Phase.PASS_INPUT,
	HandObservation.Phase.LEARNER_INPUT,
	HandObservation.Phase.HAND_RESULT_LINE,
	HandObservation.Phase.TEACHING_LINE,
	HandObservation.Phase.FINISHED,
]

var stage: HandStage
## Every result the stage has emitted, oldest first.
var results: Array[MatchResult] = []
## Cards the audience has seen in the hand on the table: held by the
## learner at some point or played. Emptied whenever the table is dealt
## anew, so a card of an earlier hand or of the hand before a restart does
## not count as known.
var seen: Dictionary[StringName, bool] = {}
## Every line the stage has shown, oldest first.
var lines: Array[LessonLine] = []
## How many of those lines were shown before the table was last dealt.
var lines_before_deal: int = 0
## When not empty, the learner's passes and plays, oldest first: the
## actions of a headless run of the same setup, so the bots answer alike.
var todo: Array[HandAction] = []
## Every commentary line answered, as "Speaker: words", oldest first.
var talk: Array[String] = []
## How many times each learner turn or pass was answered by a commit.
var plays_started: Array[StringName] = []


## A stage that waits for begin, with every wait and motion switched off
## unless the test turns one back on.
func make(play_settings: PlaySettings = null) -> HandStage:
	var packed: PackedScene = load(PLAY_PATH)
	stage = packed.instantiate()
	stage.autostart = false
	if play_settings != null:
		stage.settings = play_settings
	stage.ready.connect(_tune, CONNECT_ONE_SHOT)
	stage.match_finished.connect(results.append)
	return stage


## Takes over a stage somebody else made and added, a host's table: its
## waits are switched off and its hooks are heard from now on.
func adopt(made: HandStage) -> void:
	stage = made
	stage.match_finished.connect(results.append)
	_tune()
	seen.clear()
	lines_before_deal = lines.size()


func phase() -> HandObservation.Phase:
	return stage.session.observe().phase


## Waits until the learner must act, the score waits or the match is over.
func to_input() -> bool:
	return await until(_wants_input, 30.0)


func to_phase(wanted: HandObservation.Phase) -> bool:
	return await until(func() -> bool: return phase() == wanted, 30.0)


## Moves keyboard focus to a learner card with the arrow keys.
func focus(card_id: StringName) -> void:
	var order: Array[StringName] = stage.board.hand_card_ids(Hearts.Seat.LEARNER)
	var guard: int = 0
	while stage.board.focused_card_id() != card_id and guard < 2 * order.size():
		var at: int = order.find(stage.board.focused_card_id())
		await press(KEY_RIGHT if order.find(card_id) > at else KEY_LEFT)
		guard += 1


## Focuses a card and presses Enter on it.
func pick(card_id: StringName) -> void:
	await focus(card_id)
	await press(KEY_ENTER)


## Chooses the given cards by keyboard and confirms the pass with P.
func pass_cards(card_ids: Array[StringName]) -> void:
	for card_id: StringName in card_ids:
		await pick(card_id)
	await press(KEY_P)


## The learner's script for a whole match: pass the three highest cards and
## play the lowest legal card. Decided from the observation alone.
func act() -> void:
	var observation: HandObservation = stage.session.observe()
	match observation.phase:
		HandObservation.Phase.PASS_INPUT:
			if todo.is_empty():
				await pass_cards(highest(learner_cards(), 3))
			else:
				var passed: HandAction = todo.pop_front()
				var chosen: Array[StringName] = []
				for card: PlayingCard in passed.cards:
					chosen.append(card.id)
				await pass_cards(chosen)
		HandObservation.Phase.LEARNER_INPUT:
			if todo.is_empty():
				await pick(lowest(observation.legal_cards))
			else:
				var played: HandAction = todo.pop_front()
				await pick(played.cards[0].id)
		HandObservation.Phase.HAND_RESULT_LINE:
			await until(stage.hud.is_score_ready)
			stage.lines.advance()
			await frames()
		HandObservation.Phase.TEACHING_LINE:
			await advance_talk()
		_:
			await frames()


## Answers the commentary line on screen with Enter, as a person would.
func advance_talk() -> void:
	if await until(stage.talk.is_waiting, 10.0):
		talk.append("%s: %s" % [stage.talk.speaker_text(), stage.talk.line_text()])
		await press(KEY_ENTER)
	await frames()


## Answers the score on screen, then whatever the table says about it,
## until the next hand is dealt, the match is over or the table is gone.
func answer_score() -> void:
	stage.hud.press_advance()
	await frames()
	var guard: int = 0
	while guard < 20 and is_instance_valid(stage) and stage.is_inside_tree():
		guard += 1
		if phase() != HandObservation.Phase.TEACHING_LINE:
			break
		await advance_talk()


## Plays hands until the match ends. Returns the result, or null.
func play_out(limit: int = 400) -> MatchResult:
	var before: int = results.size()
	var guard: int = 0
	while results.size() == before and guard < limit:
		guard += 1
		if not await to_input():
			break
		if results.size() == before:
			await act()
	return results.back() if results.size() > before else null


## Plays the hand on the table until its score waits for the learner.
func play_to_score(limit: int = 400) -> bool:
	var guard: int = 0
	while guard < limit and await to_input():
		if phase() == HandObservation.Phase.HAND_RESULT_LINE:
			return await until(stage.hud.is_score_ready)
		guard += 1
		await act()
	return false


func learner_cards() -> Array[PlayingCard]:
	return stage.session.observe().table.seats[Hearts.Seat.LEARNER].cards


static func highest(cards: Array[PlayingCard], count: int) -> Array[StringName]:
	var sorted: Array[PlayingCard] = cards.duplicate()
	sorted.sort_custom(PlayingCard.sorts_before)
	sorted.reverse()
	var ids: Array[StringName] = []
	for card: PlayingCard in sorted.slice(0, count):
		ids.append(card.id)
	return ids


static func lowest(cards: Array[PlayingCard]) -> StringName:
	var sorted: Array[PlayingCard] = cards.duplicate()
	sorted.sort_custom(PlayingCard.sorts_before)
	return sorted[0].id


## The learner's accepted actions of a result, in order, for the runner.
static func learner_actions(result: MatchResult) -> Array[HandAction]:
	var actions: Array[HandAction] = []
	for record: HandRecord in result.hands:
		for action: HandAction in record.actions:
			if action.seat == Hearts.Seat.LEARNER:
				actions.append(action)
	return actions


## Notes the cards the audience may know: all the learner holds now. Played
## cards are added as they are played.
func _note_seen() -> void:
	for card: PlayingCard in learner_cards():
		seen[card.id] = true


## Everything on a concealed table that gives a hidden card away: a node
## under a hidden seat that is not a card back, a card node or a drawn face
## anywhere for a card nobody has seen, an effect's copy included, or a
## name, text, tooltip or accessibility string that names one. Empty when
## the table keeps its secrets.
##
## While the exchange is in the air the session already holds the cards the
## learner will receive, but the table has not shown them. Pass false then,
## so they do not count as known a moment early.
func leaks(note_hand: bool = true) -> PackedStringArray:
	if note_hand:
		_note_seen()
	var found: PackedStringArray = PackedStringArray()
	for seat: Hearts.Seat in [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]:
		for node: Card in stage.board.hand_nodes(seat):
			if not node is CardTable.CardBack or node.card_data != null:
				found.append("seat %d holds a node that is not a bare card back" % seat)
			if node.accessibility_name != "Face-down card" or not node.tooltip_text.is_empty():
				found.append("a card back of seat %d is described" % seat)
	var rules: RulesScreen = stage.rules_screen
	if rules != null:
		# The rules page may show any card: its examples are the rules'
		# own. It is held to the reference built again from the rules.
		found.append_array(rules.strays(HeartsRulesReference.entries(stage.setup.validate().rules)))
	for node: Node in stage.find_children("*", "", true, false):
		# A node freed with the old table is gone before the next frame is drawn.
		if node.is_queued_for_deletion():
			continue
		# The rules page shows the rules' own examples, checked above.
		if rules != null and (node == rules or rules.is_ancestor_of(node)):
			continue
		var data: LessonCardData = null
		var what: String = "exists as a node"
		if node is Card:
			data = (node as Card).card_data as LessonCardData
		elif node is CardLayout:
			data = (node as CardLayout).card_resource as LessonCardData
			what = "is drawn by a face"
		if data != null and data.playing_card != null and not seen.has(data.playing_card.id):
			found.append("%s %s" % [data.playing_card.id, what])
	var words: String = all_text(stage, rules)
	var lower: String = words.to_lower()
	for card: PlayingCard in PlayingCard.deck():
		if seen.has(card.id):
			continue
		var card_name: String = HeartsRuleText.card_name(card)
		var named: bool = words.contains(HeartsRuleText.card_label(card))
		# The rules name the queen of spades in lower case. Every other card
		# is named only when it is in view.
		if card.is_queen_of_spades():
			named = named or words.contains(card_name)
		else:
			named = named or lower.contains(card_name.to_lower())
		if named:
			found.append("%s is named in text" % card.id)
	return found


## Every string a person or an assistive tool could read under a node,
## leaving out one subtree.
static func all_text(top: Node, skip: Node = null) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for node: Node in top.find_children("*", "", true, false):
		if skip != null and (node == skip or skip.is_ancestor_of(node)):
			continue
		parts.append(String(node.name))
		var control: Control = node as Control
		if control == null:
			continue
		parts.append(control.tooltip_text)
		parts.append(control.accessibility_name)
		parts.append(control.accessibility_description)
		for property: String in ["text", "placeholder_text"]:
			if property in control:
				parts.append(str(control.get(property)))
	return "\n".join(parts)


func _wants_input() -> bool:
	return INPUT_PHASES.has(phase()) and not stage.board.dealing


func _tune() -> void:
	still(stage)
	stage.board.card_played.connect(_on_card_played)
	stage.board.table_rebuilt.connect(_on_table_rebuilt)
	stage.lines.line_shown.connect(_on_line_shown)


func _on_card_played(card_id: StringName, _seat: Hearts.Seat) -> void:
	seen[card_id] = true
	plays_started.append(card_id)


func _on_table_rebuilt() -> void:
	seen.clear()
	lines_before_deal = lines.size()


func _on_line_shown(_step_id: int, line: LessonLine) -> void:
	lines.append(line)


## Switches every wait and motion of a stage off.
static func still(tuned: HandStage) -> void:
	tuned.board.move_seconds = 0.0
	tuned.board.beat_seconds = 0.0
	tuned.board.hold_seconds = 0.0
	tuned.board.sweep_seconds = 0.0
	tuned.board.received_seconds = 0.0
	tuned.board.deal_stagger = 0.0
	tuned.board.settle_seconds = 0.0
	tuned.hud.count_seconds = 0.0
	tuned.hud.min_read_seconds = 0.0
	tuned.talk.min_read_seconds = 0.0
