# SPDX-License-Identifier: MPL-2.0
class_name DiscardPractice
extends Practice
## One discard after the other at Gin Rummy, each a turn out of a real
## deal. The learner chooses, then sees the card Emily would let go, why,
## and what the two cards would have left side by side. An idea that was
## missed comes back soon.

const PILE_LEFT: float = 236.0
const PILE_TOP: float = 162.0
const PILE_STEP: float = 34.0
const PILE_SHOWN: int = 12
const PILE_SCALE: float = 0.78
const FACTS_AT: Vector2 = Vector2(236.0, 410.0)
const COACH_AT: Vector2 = Vector2(820.0, 88.0)

var drill: GinDrill
## The card the learner let go, once they have.
var answered: PlayingCard

var _source: GinDrillSource
var _field: DuelField = DuelField.new()
var _marks: MeldMarks = MeldMarks.new()
var _sheet: GinSheet = GinSheet.new()
var _room: TableRoom
var _chosen: PlayingCard
var _hinted: bool = false
var _story: Label
var _prompt: Label
var _facts: GridContainer
var _go: Button
var _hint: Button


func deal() -> void:
	drill = _source.next()
	answered = null
	_chosen = null
	_hinted = false
	_field.clear()
	_field.still = reduced_motion
	_facts.hide()
	_room.calm_down()
	_sheet.show_view(drill.seen, CastNames.of(&"william"))
	_sound.play(TableSound.FAN)
	_story.text = "What do you discard?"
	_prompt.text = "Choose a card."
	_refresh()
	_focus_hand.call_deferred()


## Chooses a card, or puts it back.
func choose(card: PlayingCard) -> void:
	if answered != null or drill.discard(card) == null:
		return
	_chosen = null if _chosen == card else card
	_sound.click()
	if not _hinted:
		_prompt.text = "Choose a card."
		if _chosen != null:
			_prompt.text = (
				"Without %s your deadwood is %d."
				% [HeartsRuleText.card_phrase(card), drill.discard(card).deadwood]
			)
	_refresh()


## Lets the chosen card go, or asks the next one once this is answered.
func press() -> void:
	if answered != null:
		deal()
	elif _chosen != null:
		_answer()


## Says which idea to think of. An answer after it adds nothing to the row
## of right ones, and takes nothing away.
func hint() -> void:
	if answered != null or _hinted:
		return
	_hinted = true
	_prompt.text = drill.idea.idea
	_refresh()
	_focus_hand()


func story_text() -> String:
	return _story.text


func prompt_text() -> String:
	return _prompt.text


func card_node(card: PlayingCard) -> DuelCard:
	return _field.card_node(card)


func go_button() -> Button:
	return _go


func hint_button() -> Button:
	return _hint


func _answer() -> void:
	answered = _chosen
	var verdict: GinDrill.Answer = drill.answer(answered)
	var right: bool = verdict != GinDrill.Answer.WORSE
	if not right:
		_score(false)
		_source.bring_back(drill.idea.key)
	elif not _hinted:
		_score(true)
	var emily: String = CastNames.of(&"emily")
	var hers: String = HeartsRuleText.card_phrase(drill.best_card())
	match verdict:
		GinDrill.Answer.BEST:
			_story.text = "Yes, %s would discard it too." % emily
		GinDrill.Answer.CLOSE:
			_story.text = "That is as good. %s would discard %s." % [emily, hers]
		_:
			_story.text = "%s would discard %s." % [emily, hers]
	_prompt.text = drill.reason_against(answered)
	_room.set_mood(emily, CharacterArt.Mood.PLEASED if right else CharacterArt.Mood.CALM)
	if right:
		_sound.play(TableSound.TICK, -14.0, 1.6)
		if not reduced_motion:
			_fx.praise(COACH_AT)
	else:
		_sound.play(TableSound.PLACE)
	_show_facts()
	_refresh()
	_go.grab_focus()


## What each of the two cards leaves behind, number beside number.
func _show_facts() -> void:
	for old: Node in _facts.get_children():
		_facts.remove_child(old)
		old.queue_free()
	var cards: Array[PlayingCard] = [answered]
	if answered != drill.best_card():
		cards.append(drill.best_card())
	_facts.columns = cards.size() + 1
	var rows: Array[Array] = [["If you discard"], ["Your deadwood"], ["Unseen cards that help you"]]
	rows.append(["Melds %s could make with it" % CastNames.of(&"william")])
	for card: PlayingCard in cards:
		var left: GinDiscard = drill.discard(card)
		rows[0].append(HeartsRuleText.card_phrase(card))
		rows[1].append(str(left.deadwood))
		rows[2].append(str(left.helpers(drill.seen).size()))
		rows[3].append(str(left.uses_for_other(drill.seen)))
	for row: Array in rows:
		for index: int in range(row.size()):
			var heading: bool = row == rows[0]
			var made: Label = ExampleStyle.label(str(row[index]), 16, heading)
			made.custom_minimum_size = Vector2(260.0 if index == 0 else 210.0, 0.0)
			if index > 0:
				made.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_facts.add_child(made)
	_facts.show()


func _process(_delta: float) -> void:
	# While somebody reads, the next one is looked for.
	if answered != null:
		_source.look()


func _refresh() -> void:
	_marks.clear()
	var spots: Array[DuelSpot] = []
	var pile: Array[PlayingCard] = drill.seen.discards
	var from: int = maxi(0, pile.size() - PILE_SHOWN)
	for index: int in range(from, pile.size()):
		var at: Vector2 = Vector2(PILE_LEFT + PILE_STEP * (index - from), PILE_TOP)
		var gone: DuelSpot = DuelSpot.of(pile[index], at, PILE_SCALE)
		gone.dimmed = index < pile.size() - 1
		gone.note = "on the pile"
		spots.append(gone)
	for held: DuelSpot in GinRow.spots(drill.seen.hand, drill.seen.just_taken, _chosen, _marks):
		held.enabled = answered == null and drill.discard(held.card) != null
		held.lit = answered != null and held.card == drill.best_card()
		if held.lit:
			held.tag = CastNames.of(&"emily").to_upper()
		spots.append(held)
	_field.arrange(spots, 0.0 if reduced_motion else 0.2)
	_go.text = "1   %s" % ("Next hand" if answered != null else "Discard")
	_go.disabled = answered == null and _chosen == null
	_hint.visible = answered == null
	_hint.disabled = _hinted


func _focus_hand() -> void:
	if is_inside_tree() and answered == null:
		var first: PlayingCard = _field.outermost(_field.enabled_cards(), true)
		if first != null:
			_field.focus_card(first)


func _on_key(keycode: Key) -> bool:
	match keycode:
		KEY_1:
			press()
		KEY_2:
			hint()
		_:
			return false
	return true


func _build() -> void:
	_source = GinDrillSource.new(seed_value)
	_room = TableRoom.new(&"gin")
	_room.window_at = Rect2(560.0, 24.0, 104.0, 92.0)
	_room.middle = Vector2(640.0, 566.0)
	_room.reach = Vector2(1000.0, 430.0)
	_room.seat(CastNames.of(&"emily"), COACH_AT, 1.3)
	_room.set_still(reduced_motion)
	add_child(_room)
	_add_title("Practice discarding")
	add_child(_sheet)
	add_child(_marks)
	add_child(_field)
	_field.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_field.card_pressed.connect(choose)
	var over: Label = _text("The pile", Vector2(PILE_LEFT, PILE_TOP + 112.0), 15, 96.0)
	over.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	_story = _text("", Vector2(110.0, 296.0), 21, 850.0)
	_story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt = _text("", Vector2(110.0, 330.0), 17, 850.0)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.add_theme_color_override("font_color", TableSkin.worn().title)
	_facts = GridContainer.new()
	_facts.name = "Facts"
	_facts.position = FACTS_AT
	_facts.add_theme_constant_override("h_separation", 12)
	_facts.add_theme_constant_override("v_separation", 3)
	add_child(_facts)
	var column: VBoxContainer = VBoxContainer.new()
	column.position = DuelStage.ACTIONS.position
	column.custom_minimum_size = Vector2(DuelStage.ACTIONS.size.x, 0.0)
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	_go = _add_button(column, "Go", press)
	_hint = _add_button(column, "Hint", hint)
	_hint.text = "2   Give me a hint"
	_add_keys(
		"Left, Right: choose\nEnter: take it up\n1: discard it\n2: hint\nEsc: go back",
		Vector2(62.0, 572.0),
		160.0
	)


func _add_button(column: VBoxContainer, key: String, action: Callable) -> Button:
	var made: Button = ExampleStyle.button("", 18)
	made.name = key
	made.alignment = HORIZONTAL_ALIGNMENT_LEFT
	made.pressed.connect(action)
	column.add_child(made)
	return made
