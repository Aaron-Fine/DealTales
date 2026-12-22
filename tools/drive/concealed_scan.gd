# SPDX-License-Identifier: MPL-2.0
extends RefCounted
## The search of a concealed table for anything that gives a hidden card
## away. One search for the scripted runs and the scene tests, so the two
## cannot drift apart.
##
## It reads every node under the stage: the table, the balloon, the score,
## the last-trick panel and the rules page, nothing left out. For each it
## reads the card it holds or draws and every string a person or an
## assistive tool could read: its name, text, placeholder, tooltip and
## accessibility name and description.
##
## Three rules.
##
## - A hidden seat holds bare card backs and nothing else.
## - A card nobody has seen is no node and no drawn face, and no string
##   names it, in any letter case. The one exception is the queen of
##   spades, which the rules themselves name: a sentence may name her
##   while she is unseen only if it is, word for word, a sentence of the
##   rules in play, the reminder, the objective, a legality reason or the
##   rules reference. "Emily holds the queen of spades" is none of these.
## - The rules page shows examples, not the deal. Under it a face may show
##   exactly the cards of the example of the rule in view, each once, and
##   a string may name a card only if it is that entry's own text or the
##   bare name of one of those cards. The page's entries are built again
##   here from the rules alone, so nothing dealt can reach the comparison.

const TEXT_PROPERTIES: Array[String] = ["text", "placeholder_text"]
const HIDDEN_SEATS: Array[Hearts.Seat] = [Hearts.Seat.WILLIAM, Hearts.Seat.EMILY, Hearts.Seat.JAMES]
const SUIT_MARKS: String = "♠♥♦♣"

## The name and the label of every card, the name in lower case.
static var _names: Dictionary[StringName, String] = {}
static var _labels: Dictionary[StringName, String] = {}

## The reference and the rule sentences of the setup last searched, kept
## so a search of every frame does not build them again each time.
var _setup_id: int = 0
var _fresh: Array[RuleReferenceEntry] = []
var _rule_words: Dictionary[String, bool] = {}


## Everything on the table that gives a hidden card away. [param seen]
## holds the cards the audience may know: those the learner has held and
## those played. [param top] is what is searched, the stage itself or a
## host around it. Empty when the table keeps its secrets.
func leaks(
	stage: HandStage, seen: Dictionary[StringName, bool], top: Node = null
) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	if not stage.hud.is_score_shown():
		if stage.review_panel != null or stage.hud.offers_review:
			found.append("review offered before the score")
		if stage.session.review() != null:
			found.append("review reachable during play")
	for seat: Hearts.Seat in HIDDEN_SEATS:
		for node: Card in stage.board.hand_nodes(seat):
			if not node is CardTable.CardBack or node.card_data != null:
				found.append("seat %d holds a node that is not a bare card back" % seat)
			if node.accessibility_name != "Face-down card" or not node.tooltip_text.is_empty():
				found.append("a card back of seat %d is described" % seat)
	if _setup_id != stage.setup.get_instance_id():
		var snapshot: HeartsRulesSnapshot = stage.setup.validate().rules
		_setup_id = stage.setup.get_instance_id()
		_fresh = HeartsRulesReference.entries(snapshot)
		_rule_words = _rule_sentences(snapshot, _fresh)
	var fresh: Array[RuleReferenceEntry] = _fresh
	var rules: RulesScreen = stage.rules_screen
	var page_words: Dictionary[String, bool] = {}
	var page_cards: Dictionary[StringName, int] = {}
	if rules != null:
		# What the page lacks and what its own readers say it shows.
		found.append_array(rules.strays(fresh))
		_note_page(rules, fresh, page_words, page_cards)
	var rule_sentences: Dictionary[String, bool] = _rule_words
	var searched: Node = top if top != null else stage
	for node: Node in searched.find_children("*", "", true, false):
		# A node freed with the old table is gone before the next frame is drawn.
		if node.is_queued_for_deletion():
			continue
		var on_page: bool = rules != null and (node == rules or rules.is_ancestor_of(node))
		var card: PlayingCard = _card_of(node)
		if card != null and on_page:
			page_cards[card.id] = page_cards.get(card.id, 0) - 1
			if node is Card or page_cards[card.id] < 0:
				found.append("the rules page draws %s, which its example does not hold" % card.id)
		elif card != null and not seen.has(card.id):
			var what: String = "exists as a node" if node is Card else "is drawn by a face"
			found.append("%s %s" % [card.id, what])
		for text: String in _strings(node):
			if on_page:
				if not page_words.has(text) and not named_cards(text).is_empty():
					found.append("the rules page says more than the rules: %s" % text)
				continue
			for card_id: StringName in named_cards(text):
				if seen.has(card_id) or _is_rule_about_the_queen(card_id, text, rule_sentences):
					continue
				found.append("%s is named in text" % card_id)
	return found


## The cards a string names, by name in any letter case or by label.
static func named_cards(text: String) -> Array[StringName]:
	var found: Array[StringName] = []
	var lower: String = text.to_lower()
	# Every name holds " of " and every label a suit mark.
	var may_name: bool = lower.contains(" of ")
	var may_label: bool = false
	for mark: String in SUIT_MARKS:
		may_label = may_label or text.contains(mark)
	if not may_name and not may_label:
		return found
	_index_names()
	for card_id: StringName in _names:
		var named: bool = may_name and lower.contains(_names[card_id])
		if named or (may_label and text.contains(_labels[card_id])):
			found.append(card_id)
	return found


## Every string a person or an assistive tool could read on one node.
static func _strings(node: Node) -> PackedStringArray:
	var parts: PackedStringArray = PackedStringArray([String(node.name)])
	var control: Control = node as Control
	if control == null:
		return parts
	parts.append(control.tooltip_text)
	parts.append(control.accessibility_name)
	parts.append(control.accessibility_description)
	for property: String in TEXT_PROPERTIES:
		if property in control:
			parts.append(str(control.get(property)))
	return parts


static func _card_of(node: Node) -> PlayingCard:
	var data: LessonCardData = null
	if node is Card:
		data = (node as Card).card_data as LessonCardData
	elif node is CardLayout:
		data = (node as CardLayout).card_resource as LessonCardData
	return data.playing_card if data != null else null


## What the page of the rule in view may say and draw, from the rules.
static func _note_page(
	rules: RulesScreen,
	fresh: Array[RuleReferenceEntry],
	words: Dictionary[String, bool],
	cards: Dictionary[StringName, int]
) -> void:
	for entry: RuleReferenceEntry in fresh:
		words[entry.title] = true
	var index: int = rules.selected_index()
	if index < 0 or index >= fresh.size():
		return
	var entry: RuleReferenceEntry = fresh[index]
	words[entry.text] = true
	var example: RuleExample = entry.example
	if example == null:
		return
	words[example.caption] = true
	words[example.outcome] = true
	var shown: Array[PlayingCard] = example.hand.duplicate()
	for play: TrickPlay in example.trick:
		shown.append(play.card)
	for card: PlayingCard in shown:
		cards[card.id] = cards.get(card.id, 0) + 1
		words[HeartsRuleText.card_name(card)] = true
		words[HeartsRuleText.card_label(card)] = true


## The sentences that state a rule and name the queen of spades whoever
## holds her: the reminder and the objective with the values in play, the
## reasons a card may or may not be played, and the rules reference.
static func _rule_sentences(
	snapshot: HeartsRulesSnapshot, fresh: Array[RuleReferenceEntry]
) -> Dictionary[String, bool]:
	var texts: PackedStringArray = PackedStringArray(
		[
			HeartsRuleText.goal_reminder(snapshot.heart_points, snapshot.queen_of_spades_points),
			HeartsRuleText.objective_text(snapshot.heart_points, snapshot.queen_of_spades_points),
		]
	)
	texts.append_array(PackedStringArray(HeartsRuleText.REASON_TEXTS.values()))
	texts.append_array(PackedStringArray(HeartsRuleText.RESTRICTION_TEXTS.values()))
	for entry: RuleReferenceEntry in fresh:
		texts.append(entry.title)
		texts.append(entry.text)
		if entry.example != null:
			texts.append(entry.example.caption)
			texts.append(entry.example.outcome)
	var found: Dictionary[String, bool] = {}
	for text: String in texts:
		for sentence: String in _sentences(text):
			found[sentence] = true
	return found


## True when [param text] names the queen of spades only in sentences of
## the rules. Any other card is never excused.
static func _is_rule_about_the_queen(
	card_id: StringName, text: String, rule_sentences: Dictionary[String, bool]
) -> bool:
	if not PlayingCard.from_id(card_id).is_queen_of_spades():
		return false
	for sentence: String in _sentences(text):
		if named_cards(sentence).has(card_id) and not rule_sentences.has(sentence):
			return false
	return true


## A text cut at its full stops, question marks, exclamation marks and
## line ends, each piece trimmed.
static func _sentences(text: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var piece: String = ""
	for letter: String in text:
		if letter in ".!?\n":
			if not piece.strip_edges().is_empty():
				found.append(piece.strip_edges())
			piece = ""
		else:
			piece += letter
	if not piece.strip_edges().is_empty():
		found.append(piece.strip_edges())
	return found


static func _index_names() -> void:
	if not _names.is_empty():
		return
	for card: PlayingCard in PlayingCard.deck():
		_names[card.id] = HeartsRuleText.card_name(card).to_lower()
		_labels[card.id] = HeartsRuleText.card_label(card)
