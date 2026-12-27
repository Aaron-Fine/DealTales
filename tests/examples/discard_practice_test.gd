# SPDX-License-Identifier: MPL-2.0
extends GdUnitTestSuite
## The page of gin discards, by its own buttons and keys.


func _open() -> DiscardPractice:
	var practice: DiscardPractice = auto_free(DiscardPractice.new())
	practice.seed_value = 3
	practice.reduced_motion = true
	practice.muted = true
	add_child(practice)
	return practice


func _wrong(practice: DiscardPractice) -> PlayingCard:
	for card: PlayingCard in practice.drill.seen.hand:
		if practice.drill.discard(card) != null and not practice.drill.right_cards().has(card):
			return card
	return null


func test_right_answers_add_up_and_a_worse_card_starts_over() -> void:
	var practice: DiscardPractice = _open()
	for right: bool in [true, true, false]:
		var card: PlayingCard = practice.drill.best_card() if right else _wrong(practice)
		practice.choose(card)
		practice.press()
		assert_object(practice.answered).is_same(card)
		assert_str(practice.prompt_text()).is_equal(practice.drill.reason_against(card))
		practice.press()
		assert_object(practice.answered).is_null()
	assert_int(practice.best_streak).is_equal(2)
	assert_int(practice.streak).is_equal(0)


func test_the_words_beside_the_hand_stay_in_their_panel() -> void:
	var practice: DiscardPractice = _open()
	var sheet: GinSheet = practice.get_node("Sheet") as GinSheet
	for child: Node in sheet.get_children():
		var label: Label = child as Label
		if label != null:
			assert_float(label.position.x + label.size.x).is_less_equal(sheet.size.x)


func test_nothing_goes_before_a_card_is_chosen_and_a_second_press_puts_it_back() -> void:
	var practice: DiscardPractice = _open()
	assert_bool(practice.go_button().disabled).is_true()
	practice.press()
	assert_object(practice.answered).is_null()
	practice.choose(practice.drill.best_card())
	assert_bool(practice.go_button().disabled).is_false()
	practice.choose(practice.drill.best_card())
	assert_bool(practice.go_button().disabled).is_true()


func test_a_hint_names_the_idea_and_the_answer_after_it_does_not_count() -> void:
	var practice: DiscardPractice = _open()
	practice.hint()
	assert_str(practice.prompt_text()).is_equal(practice.drill.idea.idea)
	practice.choose(practice.drill.best_card())
	assert_str(practice.prompt_text()).is_equal(practice.drill.idea.idea)
	practice.press()
	assert_int(practice.streak).is_equal(0)
	assert_bool(practice.hint_button().visible).is_false()


func test_the_answer_shows_in_the_hand_only_once_it_is_given() -> void:
	var practice: DiscardPractice = _open()
	var best: PlayingCard = practice.drill.best_card()
	var facts: GridContainer = practice.get_node("Facts") as GridContainer
	assert_str(practice.story_text()).not_contains(CastNames.of(&"emily"))
	assert_bool(facts.visible).is_false()
	practice.choose(_wrong(practice))
	practice.press()
	assert_str(practice.story_text()).contains(HeartsRuleText.card_phrase(best))
	assert_bool(facts.visible).is_true()
	# Four rows about two cards, and a column of headings.
	assert_int(facts.get_child_count()).is_equal(12)
