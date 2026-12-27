# SPDX-License-Identifier: MPL-2.0
class_name FrontDoor
extends Control
## Where the example project starts: four games side by side. Hearts opens
## the menu it always had. The other three open a [Lobby] and from there a
## table.
##
## One scene is open at a time, as a child. Leaving it goes back one step:
## from the table to the lobby, from the lobby to the games. A match is
## stored at the start of each deal, so it can be left at any moment and
## goes on from that deal on another day.

signal opened(scene: Node)

const TILE_GAP: float = 24.0
const MENU_SCENE: PackedScene = preload("res://examples/menu/menu.tscn")
const STORY_SCENE: PackedScene = preload("res://examples/host/host_duel.tscn")

## Set before the door enters the tree. A test keeps it in memory.
var store: FrontStore
## The scene that is open, or null while the four games are on screen.
var current: Node
## The seed of the next match. 0 picks one at random.
var next_seed: int = 0

var _invite: Callable
var _invitation: Button
var _games: Control
var _tiles: Dictionary[StringName, GameTile] = {}
var _sound: TableSound = TableSound.new()
var _last: StringName = &"hearts"
var _room: TableRoom
var _save_warning: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if store == null:
		store = FrontStore.new()
	_build()
	_save_warning = ExampleStyle.label("Progress not saved. Check disk space.", 18, true)
	_save_warning.name = "SaveWarning"
	_save_warning.position = Vector2(805, 679)
	_save_warning.add_theme_color_override("font_color", TableSkin.worn().accent)
	_save_warning.hide()
	_games.add_child(_save_warning)
	store.save_finished.connect(_save_finished)
	add_child(_sound)
	show_games()


## Back to the four games.
func show_games() -> void:
	_close()
	_games.show()
	for game: Duel.GameId in Duel.games():
		var text: String = store.record_text(game)
		if store.stored_match(game) != null:
			text = "A match is waiting"
		_tiles[Duel.GAME_KEYS[game]].set_record(text)
	var hearts: String = store.hearts_text()
	if store.hearts_match != null:
		# One line is all a tile has room for.
		hearts = "A match is waiting"
	_tiles[&"hearts"].set_record(hearts)
	_apply_switches()
	_refresh_invitation()
	_tiles[_last].grab_focus()


func _save_finished(success: bool) -> void:
	_save_warning.visible = not success


func _apply_switches() -> void:
	_sound.muted = store.muted
	_room.set_still(store.reduced_motion)
	for each: GameTile in _tiles.values():
		each.set_still(store.reduced_motion)


func open_hearts() -> void:
	_last = &"hearts"
	var menu: MainMenu = MENU_SCENE.instantiate() as MainMenu
	menu.embedded = true
	menu.muted = store.muted
	menu.reduced_motion = store.reduced_motion
	menu.settings = store.hearts
	menu.settings.fast = store.fast
	menu.aids = store.aids
	menu.stored_match = store.hearts_match
	menu.opened.connect(_track_hearts)
	menu.match_kept.connect(_keep_hearts.bind(menu))
	menu.match_finished.connect(store.record_hearts)
	menu.leave_requested.connect(show_games)
	_open(menu)


## Sound, motion and speed are one choice for every game.
func _take_switches(menu: MainMenu) -> void:
	store.muted = menu.muted
	store.reduced_motion = menu.reduced_motion
	store.fast = menu.settings.fast
	_sound.muted = store.muted


func _keep_hearts(menu: MainMenu) -> void:
	store.recent = &"hearts"
	store.hearts_match = menu.stored_match
	store.save()


func _track_hearts(scene: Node) -> void:
	if scene is HandStage:
		var stage: HandStage = scene as HandStage
		stage.session.hand_completed.connect(_heart_score.bind(stage))


func _heart_score(mark: HandBoundary, stage: HandStage) -> void:
	store.track(stage.session.journal, mark.visibility == Hearts.Visibility.OPEN)


func open_study() -> void:
	var page: StudyRoom = StudyRoom.new()
	page.store = store
	page.deal = next_seed if next_seed > 0 else randi_range(1, 99999999)
	page.back_requested.connect(show_games)
	_open(page)


func open_lobby(game: Duel.GameId) -> void:
	_last = Duel.GAME_KEYS[game]
	var lobby: Lobby = Lobby.new()
	lobby.game = game
	lobby.store = store
	lobby.play_requested.connect(_play_new.bind(game))
	lobby.continue_requested.connect(_go_on.bind(game))
	lobby.rules_requested.connect(open_rules.bind(game))
	lobby.practice_requested.connect(open_practice.bind(game))
	lobby.story_requested.connect(open_story)
	lobby.settings_requested.connect(open_settings.bind(open_lobby.bind(game)))
	lobby.back_requested.connect(show_games)
	_open(lobby)


## The settings all games share. [param back] is where they lead back to.
func open_settings(back: Callable = show_games) -> void:
	var page: TableSettings = TableSettings.new()
	page.aids = store.aids
	page.muted = store.muted
	page.reduced_motion = store.reduced_motion
	page.fast = store.fast
	page.switched.connect(_take_page.bind(page))
	page.back_requested.connect(back)
	_open(page)


func _take_page(page: TableSettings) -> void:
	store.muted = page.muted
	store.reduced_motion = page.reduced_motion
	store.fast = page.fast
	_apply_switches()
	store.save()


func open_rules(game: Duel.GameId) -> void:
	store.save()
	var screen: RulesScreen = RulesScreen.new()
	screen.name = "Rules"
	screen.entries = DuelRulesReference.entries(store.table(game).rules)
	screen.subtitle = "%s with the rules chosen for it." % Duel.GAME_NAMES[game]
	screen.back_requested.connect(open_lobby.bind(game))
	_open(screen)


func open_practice(game: Duel.GameId) -> void:
	store.save()
	var practice: Practice = null
	if game == Duel.GameId.GIN:
		practice = DiscardPractice.new()
		practice.best_streak = store.best_discards
	else:
		practice = CountPractice.new()
		practice.best_streak = store.best_streak
	practice.seed_value = next_seed
	practice.reduced_motion = store.reduced_motion
	practice.muted = store.muted
	practice.exit_requested.connect(_leave_practice.bind(practice, game))
	_open(practice)


## The cribbage story. Its match waits beside the others, and it counts
## for nobody's record.
func open_story() -> void:
	store.save()
	var story: HostDuelStory = STORY_SCENE.instantiate() as HostDuelStory
	story.embedded = true
	story.match_seed = next_seed
	story.stored = store.story.duplicate(true)
	story.lessons = store.lessons(Duel.GameId.CRIBBAGE)
	story.muted = store.muted
	story.reduced_motion = store.reduced_motion
	story.fast = store.fast
	story.aids = store.aids
	story.stored_changed.connect(_keep_story.bind(story))
	story.exit_requested.connect(_leave_story.bind(story))
	_open(story)


func _keep_story(story: HostDuelStory) -> void:
	store.story = story.stored.duplicate(true)
	store.save()


func _leave_story(story: HostDuelStory) -> void:
	store.muted = story.muted
	store.reduced_motion = story.reduced_motion
	store.fast = story.fast
	_sound.muted = store.muted
	store.keep_lessons(Duel.GameId.CRIBBAGE, story.lessons)
	store.save()
	open_lobby(Duel.GameId.CRIBBAGE)


## Opens a table for a match, new or stored.
func open_table(setup: DuelSetup) -> void:
	var stage: DuelStage = DuelTables.make(setup)
	stage.muted = store.muted
	stage.reduced_motion = store.reduced_motion
	stage.fast = store.fast
	stage.aids = store.aids
	stage.deal_started.connect(_keep.bind(stage))
	stage.deal_counted.connect(_track.bind(stage))
	stage.deal_counted.connect(_keep.bind(stage))
	stage.match_finished.connect(_on_finished.bind(stage))
	stage.exit_requested.connect(_leave_table.bind(stage))
	stage.leave_note = DuelTables.kept_note.bind(stage)
	_open(stage)


func tile(key: StringName) -> GameTile:
	return _tiles.get(key)


func _play_new(game: Duel.GameId) -> void:
	var seed_value: int = next_seed if next_seed > 0 else randi_range(1, 999999999)
	open_table(store.new_match(game, seed_value))


func _go_on(game: Duel.GameId) -> void:
	var stored: DuelSetup = store.stored_match(game)
	if stored != null:
		open_table(stored)


func _keep(stage: DuelStage) -> void:
	var later: DuelSetup = stage.session.to_resume()
	if later != null:
		store.recent = Duel.GAME_KEYS[stage.setup.rules.game]
		store.keep_match(stage.setup.rules.game, later)
	store.keep_lessons(stage.setup.rules.game, stage.session.introduced)
	store.save()


func _track(stage: DuelStage) -> void:
	store.track(stage.journal, stage.setup.face_up)


func _on_finished(result: DuelResult, stage: DuelStage) -> void:
	_track(stage)
	stage.remark = store.record(result)
	store.keep_lessons(result.game, stage.session.introduced)
	store.save()


func _leave_table(stage: DuelStage) -> void:
	store.muted = stage.muted
	store.reduced_motion = stage.reduced_motion
	store.fast = stage.fast
	_sound.muted = store.muted
	store.table(stage.setup.rules.game).commentary = stage.session.commentary
	# A match that ended while its last count was still being told is over
	# all the same.
	if stage.session.result() != null and not stage.is_reported():
		store.record(stage.session.result())
	_keep(stage)
	open_lobby(stage.setup.rules.game)


func _leave_practice(practice: Practice, game: Duel.GameId) -> void:
	if game == Duel.GameId.GIN:
		store.best_discards = maxi(store.best_discards, practice.best_streak)
	else:
		store.best_streak = maxi(store.best_streak, practice.best_streak)
	store.muted = practice.muted
	store.save()
	open_lobby(game)


func _open(scene: Node) -> void:
	_close()
	_games.hide()
	current = scene
	add_child(scene)
	_sound.click()
	opened.emit(scene)


func _close() -> void:
	if current == null:
		return
	if current is MainMenu:
		_take_switches(current as MainMenu)
	if current is Lobby or current is MainMenu or current is TableSettings:
		store.save()
	remove_child(current)
	current.queue_free()
	current = null


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var screen: RulesScreen = current as RulesScreen
	if key.keycode == KEY_L and current == null:
		get_viewport().set_input_as_handled()
		_invitation.pressed.emit()
	elif key.keycode == KEY_ESCAPE and current != null:
		get_viewport().set_input_as_handled()
		if screen != null:
			screen.back_requested.emit()
		elif current is Lobby:
			show_games()
	elif key.keycode == KEY_M and (current == null or current is Lobby):
		store.muted = not store.muted
		_apply_switches()
		store.save()
		get_viewport().set_input_as_handled()
	elif key.keycode == KEY_V and (current == null or current is Lobby):
		store.reduced_motion = not store.reduced_motion
		_apply_switches()
		store.save()
		get_viewport().set_input_as_handled()


## Prefer the last table visited when several games are waiting. The original
## tiles still lead to all options, including starting another match.
func _refresh_invitation() -> void:
	if _invite.is_valid():
		_invitation.pressed.disconnect(_invite)
	for key: StringName in [store.recent, &"hearts", &"cassino", &"cribbage", &"gin"]:
		if key == &"hearts" and store.hearts_match != null:
			_invitation.text = "L   Continue Hearts  ·  next hand"
			_invite = _quick_hearts.bind(true)
			_invitation.pressed.connect(_invite)
			return
		for game: Duel.GameId in Duel.games():
			if Duel.GAME_KEYS[game] == key and store.stored_match(game) != null:
				_invitation.text = "L   Continue %s  ·  from deal start" % Duel.GAME_NAMES[game]
				_invite = _quick_duel.bind(game)
				_invitation.pressed.connect(_invite)
				return
	_invitation.text = "L   Learn one Hearts trick  ·  2 min"
	_invite = _quick_hearts.bind(false)
	_invitation.pressed.connect(_invite)


func _quick_hearts(resume: bool) -> void:
	open_hearts()
	var menu: MainMenu = current as MainMenu
	if resume:
		menu.open_stored_match()
	else:
		menu.open_lesson()


func _quick_duel(game: Duel.GameId) -> void:
	_last = Duel.GAME_KEYS[game]
	_go_on(game)


func _build() -> void:
	_room = TableRoom.new(&"hearts")
	_room.welcome = true
	_room.middle = Vector2(640.0, 640.0)
	_room.reach = Vector2(1000.0, 486.0)
	_room.lamp = Vector2(900.0, 300.0)
	_room.window_at = Rect2(670.0, 18.0, 134.0, 119.0)
	_room.seat(CastNames.of(&"william"), Vector2(881.0, 84.0), 2.0)
	_room.seat(CastNames.of(&"emily"), Vector2(1020.0, 88.0), 2.0)
	_room.seat(CastNames.of(&"james"), Vector2(1159.0, 84.0), 2.0)
	_room.set_still(true)
	add_child(_room)
	_games = Control.new()
	_games.name = "Games"
	_games.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_games.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_games)
	var title: Label = ExampleStyle.title("DealTales", 64)
	title.position = Vector2(58.0, 28.0)
	_games.add_child(title)
	var about: Label = ExampleStyle.label(
		"Choose a game, or learn your first trick with the people at the table.", 19
	)
	about.position = Vector2(62.0, 112.0)
	_games.add_child(about)
	_add_tile(
		&"hearts",
		"Hearts",
		"Four at the table. Take no hearts, and mind the queen of spades.",
		["5H", "QS", "KH"],
		open_hearts
	)
	_add_tile(
		&"cassino",
		"Cassino",
		"Fish cards off the table by matching them and adding them up.",
		["3H", "TD", "2S"],
		open_lobby.bind(Duel.GameId.CASSINO)
	)
	_add_tile(
		&"cribbage",
		"Cribbage",
		"Fifteens, pairs and runs in a race around the board.",
		["5C", "5D", "JS"],
		open_lobby.bind(Duel.GameId.CRIBBAGE)
	)
	_add_tile(
		&"gin",
		"Gin Rummy",
		"Gather sets and runs, and end the deal before your opponent does.",
		["7H", "8H", "9H"],
		open_lobby.bind(Duel.GameId.GIN)
	)
	_invitation = ExampleStyle.button("", 20)
	_invitation.name = "Invitation"
	_invitation.position = Vector2(785, 610)
	_invitation.custom_minimum_size = Vector2(435, 48)
	_invitation.add_theme_color_override("font_color", TableSkin.worn().title)
	_games.add_child(_invitation)
	var study: Button = ExampleStyle.button("Practice & progress", 18)
	study.name = "Study"
	study.position = Vector2(290, 612)
	study.pressed.connect(open_study)
	_games.add_child(study)
	var quit: Button = ExampleStyle.button("Quit", 18)
	quit.name = "Quit"
	quit.position = Vector2(60.0, 612.0)
	quit.pressed.connect(_quit)
	var settings: Button = ExampleStyle.button("Settings", 18)
	settings.name = "Settings"
	settings.position = Vector2(150.0, 612.0)
	settings.pressed.connect(open_settings)
	_games.add_child(settings)
	_games.add_child(quit)
	var keys: Label = (
		ExampleStyle
		. label(
			"Arrows choose. Enter opens. Tab reaches shortcuts. Esc goes back. M mutes. V reduces motion.",
			15
		)
	)
	keys.add_theme_color_override("font_color", TableSkin.worn().text_muted)
	keys.position = Vector2(62.0, 684.0)
	_games.add_child(keys)


func _add_tile(
	key: StringName, title: String, about: String, cards: Array[String], action: Callable
) -> void:
	var made: GameTile = GameTile.new(title, about, cards)
	made.name = "Tile_%s" % key
	made.cloth = TableSkin.worn().cloths.get(key, TableSkin.worn().felt)
	made.position = Vector2(60.0 + (GameTile.SIZE.x + TILE_GAP) * _tiles.size(), 190.0)
	var look: Callable = _room.watch.bind(made.position + Vector2(136, 100))
	made.focus_entered.connect(look)
	made.mouse_entered.connect(look)
	made.pressed.connect(action)
	_games.add_child(made)
	_tiles[key] = made


func _quit() -> void:
	if store.save():
		get_tree().quit()
		return
	var confirm: ConfirmationDialog = ConfirmationDialog.new()
	confirm.title = "Progress not saved"
	confirm.dialog_text = "Check disk space and write permissions, then try again."
	confirm.ok_button_text = "Quit without saving"
	confirm.confirmed.connect(get_tree().quit)
	confirm.canceled.connect(confirm.queue_free)
	add_child(confirm)
	confirm.popup_centered()
