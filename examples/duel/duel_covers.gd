# SPDX-License-Identifier: MPL-2.0
class_name DuelCovers
extends RefCounted
## What can lie over a two-player table: the rules, the settings and the
## pause. One of them at a time, and the table waits under it. A page that
## was opened from the pause leads back to it.

## The rules page while it is open.
var rules_screen: RulesScreen
## The settings all games share, while they are open.
var settings_page: TableSettings
## The pause, or the question before a deal is dealt again, while it is up.
var pause_menu: PauseMenu

var _table: DuelStage
var _from_pause: bool = false


func _init(table: DuelStage) -> void:
	_table = table


func is_up() -> bool:
	return rules_screen != null or settings_page != null or pause_menu != null


## Esc: the table waits and asks what the learner wants. A match that is
## over has nothing to lose and is left at once.
func pause() -> void:
	if is_up():
		return
	if _table.result_panel != null:
		_table.exit_requested.emit()
		return
	var note: String = str(_table.leave_note.call()) if _table.leave_note.is_valid() else ""
	_show_menu(
		PauseMenu.for_pause(
			note,
			(
				_table.is_choosing()
				and not _table.balloon.is_waiting()
				and _table.aids.shows(TableAids.ADVICE)
			)
		)
	)


## R: deals again at once while nothing of the learner's is lost by it, and
## asks first when something is.
func ask_deal_again() -> void:
	if is_up() or _table.session.is_match_over():
		return
	if _table.is_begun:
		_show_menu(PauseMenu.for_restart())
	else:
		_table.deal_again()


func open_rules(notes: bool = false) -> void:
	if is_up():
		return
	var rules: DuelRules = _table.session.rules()
	rules_screen = RulesScreen.new()
	rules_screen.name = "Rules"
	rules_screen.entries = DuelRulesReference.entries(rules)
	rules_screen.subtitle = "%s as it is played here." % Duel.GAME_NAMES[rules.game]
	if notes:
		rules_screen.heading_text = "Notebook"
		rules_screen.subtitle = "Public moves in this deal. Review the turning point after scoring."
		rules_screen.entries = _table.journal.pages(
			_table.result_panel != null or _table.action_button(&"next") != null
		)
	rules_screen.back_requested.connect(close_page)
	_cover(rules_screen)


func open_settings() -> void:
	if is_up():
		return
	settings_page = TableSettings.new()
	settings_page.aids = _table.aids
	settings_page.muted = _table.muted
	settings_page.reduced_motion = _table.reduced_motion
	settings_page.fast = _table.fast
	settings_page.back_text = "Back to the table (Esc)"
	settings_page.switched.connect(_take_switches)
	settings_page.back_requested.connect(close_page)
	_cover(settings_page)


## Closes the rules or the settings and goes back to where they were opened.
func close_page() -> void:
	var page: Control = rules_screen
	if page == null:
		page = settings_page
	if page == null:
		return
	rules_screen = null
	settings_page = null
	_uncover(page)
	if _from_pause:
		_from_pause = false
		pause()
	else:
		_table.focus_something()


func _show_menu(menu: PauseMenu) -> void:
	pause_menu = menu
	pause_menu.chosen.connect(_on_chosen)
	_cover(pause_menu)


func _on_chosen(choice: StringName) -> void:
	var menu: PauseMenu = pause_menu
	pause_menu = null
	_uncover(menu)
	match choice:
		PauseMenu.SETTINGS:
			open_settings()
			_from_pause = true
		PauseMenu.HINT:
			_table.advise(true)
		PauseMenu.RULES, PauseMenu.NOTES:
			open_rules(choice == PauseMenu.NOTES)
			_from_pause = true
		PauseMenu.AGAIN:
			_table.deal_again()
		PauseMenu.LEAVE:
			_table.exit_requested.emit()
		_:
			_table.focus_something()


func _cover(page: Control) -> void:
	page.z_index = 6
	_table.balloon.paused = true
	_table.add_child(page)


func _uncover(page: Control) -> void:
	_table.remove_child(page)
	page.queue_free()
	_table.balloon.paused = false


func _take_switches() -> void:
	_table.set_muted(settings_page.muted)
	_table.set_reduced_motion(settings_page.reduced_motion)
	_table.set_fast(settings_page.fast)
