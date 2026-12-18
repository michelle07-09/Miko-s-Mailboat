extends Control

const Scenery = preload("res://scripts/world/scenery.gd")
const Glyph = preload("res://scripts/ui/glyph.gd")
const Style = preload("res://scripts/ui/theme.gd")
const Journal = preload("res://scripts/ui/journal.gd")
const FULL_SIZE := Vector2i(1280, 720)
const COMPACT_SIZE := Vector2i(560, 200)
const SECTIONS: Dictionary = {"inventory": "bag", "fishing": "fish", "map": "map", "mail": "mail", "quests": "compass", "shop": "shop", "workshop": "cabin", "book": "book"}

var artwork: Scenery
var backdrop: Scenery
var journal: Journal
var display_typeface: Font
var full: Control
var compact: Control
var compact_actions: Control
var toast: PanelContainer
var toast_text: Label
var coins: Label
var friendship: Label
var weather_clock: Label
var brand: Label
var place_title: Label
var place_line: Label
var hero_action: Button
var villager_action: Button
var board_title: Label
var board_detail: Label
var board_action: Button
var stage_label: Label
var cast_button: Button
var tension_bar: ProgressBar
var catch_bar: ProgressBar
var compact_hint: Label
var compact_fish: Button
var compact_route: Button
var compact_tension: ProgressBar
var tray: StatusIndicator
var overlay: ConfirmationDialog
var nav_buttons: Dictionary = {}
var _translated: Array[Array] = []
var companion: bool = false
var _full_bounds: Rect2i
var _restore_mode: int = Window.MODE_WINDOWED
var _last_key: String = ""
var _last_arguments: Array = []
var _toast_time: float = 0.0
var _locale: String = ""
var _frame_mode: int = -1
var _fallback: bool = false
var _headless_test: bool = false
var _closing: bool = false


func _ready() -> void:
	theme = Style.create()
	display_typeface = Style.display_font()
	_headless_test = OS.get_cmdline_user_args().has("--test-save")
	get_tree().auto_accept_quit = false
	get_window().min_size = Vector2i(800, 450)
	get_window().close_requested.connect(_close)
	get_window().focus_exited.connect(_remember_position)
	get_window().size_changed.connect(_update_passthrough)
	backdrop = Scenery.new()
	backdrop.backdrop = true
	add_child(backdrop)
	artwork = Scenery.new()
	add_child(artwork)
	artwork.miko_clicked.connect(_pet)
	_build_full()
	_build_compact()
	_build_toast()
	if DisplayServer.has_feature(DisplayServer.FEATURE_STATUS_INDICATOR):
		tray = StatusIndicator.new()
		tray.icon = preload("res://assets/interface/icon.svg")
		tray.visible = false
		tray.pressed.connect(_restore_from_tray)
		add_child(tray)
	overlay = ConfirmationDialog.new()
	overlay.theme = theme
	overlay.min_size = Vector2i(360, 0)
	add_child(overlay)
	Game.changed.connect(_refresh)
	Game.announcement.connect(_notify)
	Game.cast_changed.connect(_stage_changed)
	Game.catch_made.connect(_caught)
	if not _headless_test:
		_restore_saved_bounds()
		if bool(Game.state["settings"]["fullscreen"]):
			get_window().mode = Window.MODE_FULLSCREEN
	_refresh()
	_stage_changed(Game.fishing_stage)
	if not Game.state["offline_report"].is_empty():
		_show_report.call_deferred()


func _process(delta: float) -> void:
	var minimized := get_window().mode == Window.MODE_MINIMIZED
	var target := 8 if minimized else 30 if companion else int(Game.state["settings"]["fps"])
	if _frame_mode != target:
		Engine.max_fps = target
		OS.low_processor_usage_mode = minimized or companion
		_frame_mode = target
	if minimized:
		if Game.fishing_stage != "ready":
			Game.reset_fishing()
		return
	if not companion and not get_viewport().gui_get_focus_owner() is LineEdit:
		var direction := float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT))
		if not is_zero_approx(direction) and journal.section.is_empty():
			Game.steer(direction, delta)
	var held := get_window().has_focus() and (Input.is_physical_key_pressed(KEY_SPACE) or cast_button.button_pressed or compact_fish.button_pressed)
	if Game.fishing_stage != "ready":
		Game.update_fishing(delta, held)
	if Game.fishing_stage == "reeling":
		tension_bar.value = Game.tension
		catch_bar.value = Game.reel_progress
		compact_tension.value = Game.tension
	if _toast_time > 0:
		_toast_time -= delta
		if _toast_time <= 0:
			toast.hide()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not is_instance_valid(overlay) or overlay.visible:
		return
	match event.physical_keycode:
		KEY_ESCAPE:
			if companion:
				toggle_companion()
			elif not journal.section.is_empty():
				_open("")
			else:
				_open("settings")
		KEY_F12:
			toggle_companion()
		KEY_F11:
			if not companion:
				_set_fullscreen(get_window().mode != Window.MODE_FULLSCREEN)
		KEY_SPACE:
			if not companion and journal.section not in ["", "fishing"]:
				return
			if Game.fishing_stage != "reeling":
				if not companion and journal.section.is_empty():
					_open("fishing")
				Game.cast_action()
		KEY_I:
			if not companion:
				_select("inventory")
		KEY_M:
			if not companion:
				_select("map")
		KEY_B:
			if not companion:
				_select("book")
		KEY_F:
			if not companion:
				_select("fishing")
		KEY_J:
			if not companion:
				_select("mail")
		KEY_Q:
			if not companion:
				_select("quests")
		KEY_U:
			if not companion:
				_select("workshop")
		KEY_V:
			if not companion:
				_select("villager")
		_:
			return
	get_viewport().set_input_as_handled()


func _build_full() -> void:
	full = Control.new()
	full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(full)
	full.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var profile := _panel(full, Rect2(30, 23, 279, 64), Style.PAPER, true)
	glyph(profile, "paw", Rect2(13, 16, 33, 33), Color("#ad785f"))
	_label(profile, Rect2(52, 8, 96, 26), "BRAND_SHORT", 20, true)
	friendship = _label(profile, Rect2(53, 34, 150, 20), "", 14, false, Style.MUTED)
	glyph(profile, "coin", Rect2(192, 20, 24, 24))
	coins = _label(profile, Rect2(223, 16, 68, 32), "", 20)

	var clock := _panel(full, Rect2(884, 23, 166, 64), Style.PAPER, true)
	glyph(clock, "sun", Rect2(14, 17, 28, 28))
	weather_clock = _label(clock, Rect2(53, 12, 108, 42), "", 15)
	var controls := _panel(full, Rect2(1063, 23, 186, 64), Style.PAPER, true)
	var settings_button := action(controls, Rect2(10, 10, 42, 44), "", func(): _select("settings"))
	glyph(settings_button, "settings", Rect2(9, 9, 24, 24))
	_tip(settings_button, "SETTINGS")
	var companion_button := action(controls, Rect2(59, 10, 117, 44), "DESKTOP", toggle_companion)
	companion_button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	glyph(companion_button, "screen", Rect2(8, 11, 23, 23))
	_tip(companion_button, "TIP_DESKTOP")

	var splash := Control.new()
	full.add_child(splash)
	splash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brand = _label(splash, Rect2(54, 133, 325, 25), "GAME_TITLE", 19, false, Style.TEAL)
	place_title = _label(splash, Rect2(51, 162, 690, 116), "", 56, true)
	place_title.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	place_line = _label(splash, Rect2(55, 240, 526, 36), "TAGLINE", 18, false, Style.MUTED)
	hero_action = action(splash, Rect2(54, 291, 200, 47), "", _explore)
	glyph(hero_action, "compass", Rect2(12, 11, 25, 25))
	villager_action = action(splash, Rect2(267, 291, 182, 47), "VILLAGER", func(): _select("villager"))
	villager_action.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	glyph(villager_action, "paw", Rect2(11, 11, 24, 24))
	_tip(villager_action, "TIP_VILLAGER")

	var board := _panel(full, Rect2(1002, 502, 247, 112), Style.PAPER, true)
	glyph(board, "mail", Rect2(13, 13, 27, 27))
	board_title = _label(board, Rect2(48, 11, 193, 21), "BOARD", 16, true)
	board_detail = _label(board, Rect2(14, 40, 221, 21), "", 15)
	board_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	board_action = action(board, Rect2(13, 69, 221, 31), "OPEN_MAIL", func(): _open("mail"))
	board_action.add_theme_font_size_override("font_size", 14)

	var dock := _panel(full, Rect2(267, 634, 746, 64), Style.PAPER, true)
	var index := 0
	for key: String in SECTIONS:
		var x := 9 + index * 91
		var button := action(dock, Rect2(x, 9, 88, 47), "", _select.bind(key))
		button.toggle_mode = true
		button.add_theme_stylebox_override("normal", Style.paper(Color.TRANSPARENT, Color.TRANSPARENT, 11))
		button.add_theme_stylebox_override("pressed", Style.paper(Color("#d5e6d9"), Color("#a1b8a9"), 11, 1))
		glyph(button, SECTIONS[key], Rect2(32, 3, 24, 24))
		var caption := _label(button, Rect2(0, 24, 88, 20), key.to_upper(), 14)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_tip(button, "TIP_" + key.to_upper())
		nav_buttons[key] = button
		index += 1

	var hint := _label(full, Rect2(34, 650, 228, 33), "STEER_HINT", 14, false, Style.CREAM)
	hint.add_theme_color_override("font_shadow_color", Color("#315763"))
	hint.add_theme_constant_override("shadow_offset_y", 2)

	journal = Journal.new()
	journal.setup(self)
	full.add_child(journal)
	journal.position = Vector2(796, 108)
	journal.size = Vector2(453, 500)
	journal.hide()
	journal.closed.connect(func(): _open(""))

	var fishing := _panel(full, Rect2(32, 458, 295, 150), Style.PAPER, true)
	fishing.name = "FishingControls"
	stage_label = _label(fishing, Rect2(15, 9, 267, 39), "", 15)
	stage_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cast_button = action(fishing, Rect2(15, 99, 265, 39), "", _cast)
	_label(fishing, Rect2(15, 48, 72, 20), "TENSION", 13, false, Style.MUTED)
	_label(fishing, Rect2(15, 72, 72, 20), "REEL", 13, false, Style.MUTED)
	tension_bar = _meter(fishing, Rect2(94, 53, 184, 12), Color("#d98a76"))
	catch_bar = _meter(fishing, Rect2(94, 77, 184, 12), Color("#619b92"))
	fishing.hide()


func _build_compact() -> void:
	compact = Control.new()
	compact.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(compact)
	compact.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mini := _panel(compact, Rect2(101, 158, 359, 38), Style.PAPER, false)
	var drag := _panel(mini, Rect2(5, 4, 86, 30), Style.CREAM, false)
	drag.mouse_default_cursor_shape = Control.CURSOR_MOVE
	drag.gui_input.connect(_start_drag)
	var drag_label := _label(drag, Rect2(0, 0, 86, 30), "DRAG_WINDOW", 13)
	drag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compact_hint = _label(mini, Rect2(99, 3, 112, 32), "", 13)
	compact_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	action(mini, Rect2(211, 4, 59, 30), "ACTIONS", _toggle_compact_menu).add_theme_font_size_override("font_size", 13)
	action(mini, Rect2(273, 4, 81, 30), "RESTORE", toggle_companion).add_theme_font_size_override("font_size", 13)

	compact_actions = _panel(compact, Rect2(76, 9, 407, 39), Style.PAPER, false)
	compact_fish = action(compact_actions, Rect2(5, 4, 104, 31), "CAST_SMALL", _cast)
	compact_fish.add_theme_font_size_override("font_size", 13)
	var auto := action(compact_actions, Rect2(114, 4, 134, 31), "", func(): Game.set_automation("auto_fish", not bool(Game.state["auto_fish"])))
	auto.name = "Auto"
	auto.add_theme_font_size_override("font_size", 13)
	compact_route = action(compact_actions, Rect2(253, 4, 149, 31), "", _compact_route)
	compact_route.add_theme_font_size_override("font_size", 13)
	compact_tension = _meter(compact_actions, Rect2(5, 44, 104, 8), Color("#d98a76"))
	compact_actions.hide()
	compact.hide()


func _build_toast() -> void:
	toast = PanelContainer.new()
	toast.position = Vector2(39, 373)
	toast.custom_minimum_size = Vector2(365, 48)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.add_theme_stylebox_override("panel", Style.paper(Color("#f8edda"), Color("#aebca8"), 15, 1, true))
	toast_text = Label.new()
	toast_text.add_theme_font_size_override("font_size", 16)
	toast.add_child(toast_text)
	add_child(toast)
	toast.hide()


func _refresh() -> void:
	if not is_instance_valid(journal):
		return
	var language := TranslationServer.get_locale()
	var translated := language != _locale
	if translated:
		_locale = language
		for pair: Array in _translated:
			if is_instance_valid(pair[0]):
				pair[0].text = tr(pair[1])
				if pair[0].has_meta("tip_key"):
					pair[0].tooltip_text = tr(pair[0].get_meta("tip_key"))
		for node: Node in get_tree().get_nodes_in_group("mailboat_tips"):
			node.tooltip_text = tr(node.get_meta("tip_key"))
		_stage_changed(Game.fishing_stage)
		if toast.visible and not _last_key.is_empty():
			_update_toast()
	var state: Dictionary = Game.state
	coins.text = str(state["coins"])
	friendship.text = tr("FRIENDSHIP_STAT") % [1 + int(float(state["friendship"]) / 10), state["friendship"]]
	var hour := Game.day_hour(Game.timestamp())
	var night := hour < 5.0 or hour >= 19.0
	brand.add_theme_color_override("font_color", Color("#f7e4bd") if night else Style.TEAL)
	place_title.add_theme_color_override("font_color", Style.CREAM if night else Style.INK)
	place_line.add_theme_color_override("font_color", Color("#f5ebdb") if night else Style.MUTED)
	var hour_label := "%02d:%02d" % [int(hour), int(fmod(hour * 60.0, 60.0))]
	weather_clock.text = "%s
%s" % [hour_label, tr("WEATHER_" + Game.weather(Game.timestamp()).to_upper())]
	var voyage: Dictionary = state["voyage"]
	var sailing := not voyage.is_empty()
	var current := Game.island()
	place_title.text = tr("AT_SEA") if sailing else tr(current["name"])
	place_line.text = tr("VOYAGE_ETA") % [tr(Game.catalogue["islands"][voyage["target"]]["name"]), int(voyage["remaining"])] if sailing else tr("TAGLINE")
	hero_action.disabled = sailing
	villager_action.visible = Game.at_villager(state["island"])
	hero_action.text = "     " + tr("EXPLORE_AGAIN" if state["island"] in state["visited"] else "GO_ASHORE")
	var active: Dictionary = state["mail"]
	if not active.is_empty():
		var request: Dictionary = Game.catalogue["mail"][active["id"]]
		board_detail.text = tr(request["title"])
	else:
		board_detail.text = tr("BOARD_AVAILABLE" if state["delivered"].size() < Game.catalogue["mail"].size() else "BOARD_DONE")
	compact_hint.text = hour_label + "  ·  " + tr("WEATHER_" + Game.weather(Game.timestamp()).to_upper())
	var auto: Button = compact_actions.get_node("Auto")
	auto.text = tr("AUTO_ON" if bool(state["auto_fish"]) else "AUTO_OFF")
	compact_route.text = tr("SAIL_ON" if bool(state["auto_sail"]) else "SAIL_OFF")
	compact_route.tooltip_text = tr("TIP_COMPACT_SAIL")
	if is_instance_valid(tray):
		tray.tooltip = tr("TRAY_RESTORE")
	journal.refresh(translated)


func _open(section: String) -> void:
	journal.show_section(section)
	var fishing := section == "fishing" or Game.fishing_stage != "ready"
	full.get_node("FishingControls").visible = fishing
	for key: String in nav_buttons:
		nav_buttons[key].set_pressed_no_signal(key == section)
	if not section.is_empty():
		Sound.play_effect("tap")


func _select(section: String) -> void:
	_open("" if section == journal.section else section)


func _stage_changed(stage: String) -> void:
	stage_label.text = tr("CAST_HINT_" + stage.to_upper())
	cast_button.text = tr("CAST_" + stage.to_upper())
	compact_fish.text = tr("SMALL_" + stage.to_upper())
	tension_bar.visible = stage == "reeling"
	catch_bar.visible = stage == "reeling"
	compact_tension.visible = stage == "reeling"
	for label: Node in cast_button.get_parent().get_children():
		if label is Label and label.has_meta("meter_label"):
			label.visible = stage == "reeling"
	cast_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	compact_fish.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	cast_button.toggle_mode = false
	compact_fish.toggle_mode = false
	full.get_node("FishingControls").visible = journal.section == "fishing" or stage != "ready"
	if stage == "bite":
		Sound.play_effect("bite")


func _cast() -> void:
	if Game.fishing_stage != "reeling":
		Sound.play_effect("tap")
		Game.cast_action()


func _caught(_species: String) -> void:
	artwork.react("catching")
	Sound.play_effect("catch")


func _pet() -> void:
	artwork.react("looking")
	if Game.pet():
		Sound.play_effect("pet")


func _explore() -> void:
	if Game.explore():
		artwork.react("walking")


func _notify(key: String, arguments: Array) -> void:
	_last_key = key
	_last_arguments = arguments
	_update_toast()
	_toast_time = 5.0
	toast.show()


func _update_toast() -> void:
	var message := tr(_last_key)
	toast_text.text = message % _last_arguments if not _last_arguments.is_empty() else message
	toast_text.add_theme_font_size_override("font_size", 13 if companion else 16)
	toast.custom_minimum_size.x = 285.0 if companion else 365.0
	toast.size = Vector2.ZERO
	toast.position = Vector2(18, 104) if companion else Vector2(39, 379)


func _show_report() -> void:
	var report: Dictionary = Game.state["offline_report"]
	confirm("OFFLINE_TITLE", tr("OFFLINE_BODY") % [int(report.get("fish", 0)), int(report.get("voyages", 0))], _dismiss_offline, true)


func _dismiss_offline() -> void:
	Game.dismiss_report()


func confirm(title: String, body: String, callback: Callable, acknowledge: bool = false) -> void:
	for connection: Dictionary in overlay.confirmed.get_connections():
		overlay.confirmed.disconnect(connection["callable"])
	overlay.title = tr(title)
	overlay.dialog_text = body
	overlay.ok_button_text = tr("CONFIRM_OK" if acknowledge else "CONFIRM_YES")
	overlay.cancel_button_text = tr("CONFIRM_CANCEL")
	overlay.get_cancel_button().visible = not acknowledge
	overlay.confirmed.connect(callback, CONNECT_ONE_SHOT)
	overlay.popup_centered()


func toggle_companion() -> void:
	var window := get_window()
	if not companion:
		_remember_position()
		_full_bounds = Rect2i(window.position, window.size)
		_restore_mode = window.mode
		window.mode = Window.MODE_WINDOWED
		_fallback = not DisplayServer.is_window_transparency_available()
		if Game.fishing_stage != "ready":
			Game.reset_fishing()
		_open("")
		companion = true
		window.min_size = Vector2i(320, 114)
		window.content_scale_size = COMPACT_SIZE
		window.transparent_bg = not _fallback
		window.transparent = not _fallback
		window.borderless = true
		refresh_window()
		_place_companion()
	else:
		_remember_position()
		companion = false
		DisplayServer.window_set_mouse_passthrough(PackedVector2Array())
		window.always_on_top = false
		window.transparent = false
		window.transparent_bg = false
		window.borderless = false
		window.min_size = Vector2i(800, 450)
		window.content_scale_size = FULL_SIZE
		if _restore_mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN, Window.MODE_MAXIMIZED]:
			window.mode = _restore_mode as Window.Mode
		else:
			window.size = _full_bounds.size
			window.position = _full_bounds.position
		compact_actions.hide()
	full.visible = not companion
	compact.visible = companion
	if is_instance_valid(tray):
		tray.visible = companion
	artwork.companion = companion
	backdrop.companion = companion
	backdrop.refresh_backdrop()
	Sound.companion = companion
	Sound.refresh()
	if _fallback and companion:
		_notify("NOTICE_OPAQUE", [])
	_update_passthrough()
	if toast.visible:
		_update_toast()


func _restore_from_tray(button: int, _position: Vector2i) -> void:
	if button == MOUSE_BUTTON_LEFT and companion:
		toggle_companion()
		get_window().grab_focus()


func refresh_window() -> void:
	if not companion:
		return
	var window := get_window()
	var preferences: Dictionary = Game.state["settings"]
	window.always_on_top = bool(preferences["top"])
	var factor: float = clampf(float(preferences["companion_scale"]), 0.8, 1.45)
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
	if usable.size.y > 0:
		factor = clampf(usable.size.y * 0.19 / COMPACT_SIZE.y, 0.74, 1.55) * factor
	window.size = Vector2i(Vector2(COMPACT_SIZE) * factor)
	artwork.modulate.a = clampf(float(preferences["opacity"]), 0.35, 1.0)
	_update_passthrough()


func _place_companion() -> void:
	var window := get_window()
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
	var saved: Array = Game.state["settings"]["companion_position"]
	var origin := usable.position + Vector2i((usable.size.x - window.size.x) / 2, usable.size.y - window.size.y - 8)
	if saved.size() == 2 and usable.size.x > 0:
		var stored := Vector2i(int(saved[0]), int(saved[1]))
		if usable.has_point(stored + window.size / 2):
			origin = stored
	if usable.size.x > 0:
		window.position = origin


func _remember_position() -> void:
	if _headless_test:
		return
	var window := get_window()
	var spot := window.position
	var preferences: Dictionary = Game.state["settings"]
	if companion and window.mode != Window.MODE_MINIMIZED:
		preferences["companion_position"] = [spot.x, spot.y]
	elif window.mode == Window.MODE_WINDOWED:
		preferences["full_position"] = [spot.x, spot.y]
		preferences["full_size"] = [window.size.x, window.size.y]


func _restore_saved_bounds() -> void:
	var window := get_window()
	var preferences: Dictionary = Game.state["settings"]
	var geometry: Array = preferences["full_size"]
	var location: Array = preferences["full_position"]
	if geometry.size() == 2:
		window.size = Vector2i(maxi(640, int(geometry[0])), maxi(360, int(geometry[1])))
	if location.size() == 2:
		var origin := Vector2i(int(location[0]), int(location[1]))
		for screen in range(DisplayServer.get_screen_count()):
			if DisplayServer.screen_get_usable_rect(screen).has_point(origin + window.size / 2):
				window.position = origin
				break


func _update_passthrough() -> void:
	var polygon := PackedVector2Array()
	if companion and not _fallback and bool(Game.state["settings"]["clickthrough"]):
		var factor := Vector2(get_window().size) / Vector2(COMPACT_SIZE)
		var top := 8.0 if compact_actions.visible else 53.0
		var left := 72.0 if compact_actions.visible else 100.0
		var right := 487.0 if compact_actions.visible else 462.0
		for point: Vector2 in [Vector2(left, top), Vector2(right, top), Vector2(right, 199), Vector2(left, 199)]:
			polygon.append(point * factor)
	DisplayServer.window_set_mouse_passthrough(polygon)
	if not companion and is_instance_valid(artwork):
		artwork.modulate.a = 1.0


func _toggle_compact_menu() -> void:
	compact_actions.visible = not compact_actions.visible
	_update_passthrough()


func _compact_route() -> void:
	var state: Dictionary = Game.state
	if not state["voyage"].is_empty():
		Game.set_automation("auto_sail", not bool(state["auto_sail"]))
		return
	var available: Array = state["unlocked"]
	if available.size() == 1:
		_notify("ERROR_NO_ROUTE", [])
		return
	var index := (available.find(state["island"]) + 1) % available.size()
	if Game.start_voyage(available[index]):
		Game.set_automation("auto_sail", true)
		Sound.play_effect("sail")


func _start_drag(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		get_window().start_drag()


func _set_fullscreen(active: bool) -> void:
	get_window().mode = Window.MODE_FULLSCREEN if active else Window.MODE_WINDOWED
	Game.set_setting("fullscreen", active)


func _close() -> void:
	if _closing:
		return
	_remember_position()
	if not Game.save_now():
		_notify("ERROR_SAVE", [])
		if not companion:
			confirm("ERROR_SAVE_TITLE", tr("ERROR_SAVE_QUIT"), _quit)
		return
	_quit()


func _quit() -> void:
	if _closing:
		return
	_closing = true
	await Sound.finish()
	get_tree().quit()


func _panel(parent: Control, rectangle: Rect2, color: Color, shaded: bool) -> Panel:
	var panel := Panel.new()
	panel.position = rectangle.position
	panel.size = rectangle.size
	panel.add_theme_stylebox_override("panel", Style.paper(color, Color("#b2c4ae"), 16, 1, shaded))
	parent.add_child(panel)
	return panel


func _label(parent: Control, rectangle: Rect2, key: String, points: int, title: bool = false, color: Color = Style.INK) -> Label:
	var label := Label.new()
	label.position = rectangle.position
	label.size = rectangle.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	if title:
		label.add_theme_font_override("font", display_typeface)
	if key in ["TENSION", "REEL"]:
		label.set_meta("meter_label", true)
	_translate(label, key)
	parent.add_child(label)
	return label


func action(parent: Control, rectangle: Rect2, key: String, callback: Callable) -> Button:
	var button := Button.new()
	button.position = rectangle.position
	button.size = rectangle.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	_translate(button, key)
	parent.add_child(button)
	return button


func glyph(parent: Control, kind: String, rectangle: Rect2, color: Color = Style.INK, detail: Dictionary = {}) -> void:
	var mark := Glyph.new()
	mark.kind = kind
	mark.pigment = color
	mark.detail = detail
	mark.position = rectangle.position
	mark.size = rectangle.size
	parent.add_child(mark)


func _meter(parent: Control, rectangle: Rect2, fill: Color) -> ProgressBar:
	var meter := ProgressBar.new()
	meter.position = rectangle.position
	meter.size = rectangle.size
	meter.max_value = 1.0
	meter.show_percentage = false
	meter.add_theme_stylebox_override("background", Style.paper(Color("#e4d9c0"), Color.TRANSPARENT, 5, 0))
	meter.add_theme_stylebox_override("fill", Style.paper(fill, Color.TRANSPARENT, 5, 0))
	parent.add_child(meter)
	return meter


func _translate(node: Control, key: String) -> void:
	if not key.is_empty():
		node.text = tr(key)
		_translated.append([node, key])


func _tip(node: Control, key: String) -> void:
	node.set_meta("tip_key", key)
	node.tooltip_text = tr(key)
	node.add_to_group("mailboat_tips")
