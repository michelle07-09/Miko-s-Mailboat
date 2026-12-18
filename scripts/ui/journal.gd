extends Panel

const Style = preload("res://scripts/ui/theme.gd")
const Workshop = preload("res://scripts/ui/workshop.gd")
const ShoreJournal = preload("res://scripts/ui/shore_journal.gd")

signal closed

var section: String = ""
var ui: Control
var heading: Label
var kicker: Label
var scroll: ScrollContainer
var content: VBoxContainer
var shore: ShoreJournal
var _fingerprint: int = 0
var _show: String = ""


func setup(shell: Control) -> void:
	ui = shell
	shore = ShoreJournal.new(self)
	custom_minimum_size = Vector2(453, 500)
	add_theme_stylebox_override("panel", Style.paper(Color("#fbf1da"), Color("#a6b79f"), 22, 1, true))
	kicker = ui._label(self, Rect2(23, 12, 324, 21), "JOURNAL_KICKER", 13, false, Style.MUTED)
	heading = ui._label(self, Rect2(22, 31, 365, 45), "", 32, true)
	var close: Button = ui.action(self, Rect2(397, 21, 35, 36), "", func(): closed.emit())
	ui.glyph(close, "close", Rect2(7, 7, 20, 20))
	ui._tip(close, "CLOSE_PANEL")
	scroll = ScrollContainer.new()
	scroll.position = Vector2(22, 83)
	scroll.size = Vector2(411, 397)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 11)
	scroll.add_child(content)


func show_section(which: String) -> void:
	section = which
	if section.is_empty():
		hide()
		return
	show()
	_show = ""
	scroll.scroll_vertical = 0
	refresh(true)
	modulate.a = 0.42
	create_tween().tween_property(self, "modulate:a", 1.0, 0.15)


func refresh(force: bool = false) -> void:
	if section.is_empty() or not is_instance_valid(content):
		return
	var state: Dictionary = Game.state
	var shape: Array = []
	match section:
		"inventory":
			shape = [state["inventory"], state["rod"], Game.capacity()]
		"map":
			shape = [state["island"], state["unlocked"], state["visited"], state["voyage"].get("target"), state["rod"], state["delivered"], state["boat"]["upgrades"]]
		"book":
			shape = [state["postcards"], state["records"]]
		"shop":
			shape = [state["coins"], state["rod"]]
		"mail":
			shape = [state["island"], state["mail"], state["delivered"], state["visited"], state["unlocked"], state["voyage"].get("target"), Game.mail_used(), Game.mail_capacity()]
		"fishing":
			shape = [state["auto_fish"], state["rod"], Game.auto_fish_interval(), Game.capacity()]
		"quests", "villager":
			shape = [state["island"], state["voyage"].get("target"), state["visited"], state["unlocked"], state["delivered"], state["villagers"], state["relationships"], state["quests"], state["inventory"], state["records"], Game.mail_used(), Game.mail_capacity(), Game.gift_ready(state["island"], Game.timestamp())]
	var fingerprint := hash(shape)
	if not force and fingerprint == _fingerprint and section == _show:
		return
	_fingerprint = fingerprint
	_show = section
	heading.text = tr(section.to_upper())
	var offset := scroll.scroll_vertical
	for child: Node in content.get_children():
		content.remove_child(child)
		child.queue_free()
	match section:
		"inventory":
			_inventory()
		"fishing":
			_fishing()
		"map":
			_map()
		"mail":
			_mail()
		"shop":
			_shop()
		"book":
			_book()
		"settings":
			_settings()
		"credits":
			_credits()
		"workshop":
			var workshop := Workshop.new()
			content.add_child(workshop)
			workshop.setup(self)
		"quests":
			shore.log()
		"villager":
			shore.villager()
	scroll.set_deferred("scroll_vertical", offset)


func _inventory() -> void:
	_paragraph(content, tr("INVENTORY_SPACE") % [Game.inventory_count(), Game.capacity()], Style.MUTED)
	var inventory: Dictionary = Game.state["inventory"]
	if inventory.is_empty():
		_paragraph(content, tr("INVENTORY_EMPTY"))
		_button(content, tr("START_FISHING"), ui._open.bind("fishing"), true)
		return
	for id: String in inventory:
		var quantity := int(inventory[id])
		var entry := Game.item(id)
		var block := _block(content)
		var header := _row(block)
		_icon(header, "fish" if entry.has("rarity") else "bag", entry)
		_subtitle(header, "%s ×%s" % [tr(entry["name"]), quantity], true)
		var detail := _paragraph(block, tr(entry["description"]), Style.MUTED)
		detail.tooltip_text = tr(entry["description"])
		var options := _row(block)
		_button(options, tr("SELL_ONE") % int(entry["price"]), Game.sell.bind(id, 1))
		if quantity > 1:
			_button(options, tr("SELL_STACK") % (quantity * int(entry["price"])), _sell_stack.bind(id, quantity))


func _sell_stack(id: String, quantity: int) -> void:
	var entry := Game.item(id)
	ui.confirm("SELL_TITLE", tr("SELL_CONFIRM") % [quantity, tr(entry["name"]), quantity * int(entry["price"])], Game.sell.bind(id, quantity))


func _fishing() -> void:
	var rod := Game.rod()
	_subtitle(content, tr(rod["name"]))
	_paragraph(content, tr("ROD_STATS") % [ceili(Game.auto_fish_interval()), Game.capacity()], Style.MUTED)
	_paragraph(content, tr("FISHING_STEPS"))
	_check(content, "AUTO_FISH", bool(Game.state["auto_fish"]), func(active: bool): Game.set_automation("auto_fish", active))
	_paragraph(content, tr("AUTO_HELP"), Style.MUTED)
	_button(content, tr("SHOP"), ui._open.bind("shop"), true)


func _map() -> void:
	var islands: Dictionary = Game.catalogue["islands"]
	var state: Dictionary = Game.state
	for id: String in islands:
		var place: Dictionary = islands[id]
		var block := _block(content)
		var row := _row(block)
		_icon(row, "anchor" if id == state["island"] else "compass")
		_subtitle(row, tr(place["name"]), true)
		_paragraph(block, tr(place["description"]), Style.MUTED)
		var sailing: Dictionary = state["voyage"]
		if not sailing.is_empty() and sailing["target"] == id:
			_paragraph(block, tr("MAP_UNDERWAY"))
		elif id == state["island"] and sailing.is_empty():
			_button(block, tr("EXPLORE_AGAIN" if id in state["visited"] else "GO_ASHORE"), ui._explore, true)
		elif id in state["unlocked"]:
			if sailing.is_empty():
				_button(block, tr("MAP_SAIL") % Game.travel_seconds(id), _sail.bind(id))
		else:
			var delivery := Game.catalogue["mail"][place["requires"]] as Dictionary
			if place["requires"] not in state["delivered"]:
				_paragraph(block, tr("MAP_MAIL_REQUIREMENT") % tr(delivery["title"]))
			elif int(state["rod"]) < int(place["level"]):
				var rod_data := Game.catalogue["rods"][int(place["level"])] as Dictionary
				_paragraph(block, tr("MAP_ROD_REQUIREMENT") % tr(rod_data["name"]))
			else:
				_button(block, tr("MAP_PERMIT") % Game.chart_price(id), _permit.bind(id))
	_check(content, "AUTO_SAIL", bool(Game.state["auto_sail"]), func(active: bool): Game.set_automation("auto_sail", active))
	_paragraph(content, tr("AUTO_SAIL_HELP"), Style.MUTED)


func _permit(id: String) -> void:
	var destination := Game.catalogue["islands"][id] as Dictionary
	ui.confirm("MAP_PERMIT_TITLE", tr("MAP_PERMIT_BODY") % [tr(destination["name"]), Game.chart_price(id)], Game.unlock_island.bind(id))


func _sail(id: String) -> void:
	if Game.start_voyage(id):
		Sound.play_effect("sail")


func _mail() -> void:
	var active: Dictionary = Game.state["mail"]
	var state: Dictionary = Game.state
	_paragraph(content, tr("QUEST_MAIL_SPACE") % [Game.mail_used(), Game.mail_capacity()], Style.MUTED)
	if not active.is_empty():
		var request := Game.catalogue["mail"][active["id"]] as Dictionary
		var place := Game.catalogue["islands"][request["island"]] as Dictionary
		var block := _block(content)
		_paragraph(block, tr("MAIL_ACTIVE"), Style.TEAL)
		_subtitle(block, tr(request["title"]))
		_paragraph(block, tr(request["description"]))
		_paragraph(block, tr("MAIL_RECIPIENT") % [tr(place["villager"]), tr(place["name"])], Style.MUTED)
		var here: bool = request["island"] == state["island"] and state["voyage"].is_empty()
		if here and request["island"] in state["visited"]:
			_button(block, tr("MAIL_DELIVER"), _deliver, true)
		elif here:
			_button(block, tr("GO_ASHORE"), ui._explore, true)
		else:
			_button(block, tr("MAP"), ui._open.bind("map"), true)
	else:
		var eligible := 0
		for id: String in Game.catalogue["mail"]:
			var request := Game.catalogue["mail"][id] as Dictionary
			if id in state["delivered"] or request["island"] not in state["unlocked"]:
				continue
			if not str(request["requires"]).is_empty() and request["requires"] not in state["delivered"]:
				continue
			eligible += 1
			var block := _block(content)
			_subtitle(block, tr(request["title"]))
			_paragraph(block, tr(request["description"]))
			_paragraph(block, tr("MAIL_REWARD") % int(request["reward"]), Style.MUTED)
			var accept := _button(block, tr("MAIL_ACCEPT"), _accept.bind(id), true)
			accept.disabled = Game.mail_used() >= Game.mail_capacity()
			if accept.disabled:
				_paragraph(block, tr("ERROR_MAIL_CAPACITY"), Style.MUTED)
		if eligible == 0:
			_paragraph(content, tr("MAIL_DONE_ALL" if state["delivered"].size() >= Game.catalogue["mail"].size() else "MAIL_NO_OPEN"))
			if state["delivered"].size() < Game.catalogue["mail"].size():
				_button(content, tr("MAP"), ui._open.bind("map"), true)
	if not state["delivered"].is_empty():
		_subtitle(content, tr("MAIL_ARCHIVE"))
		var delivered: Array = state["delivered"].duplicate()
		delivered.reverse()
		for id: String in delivered:
			var request := Game.catalogue["mail"][id] as Dictionary
			var block := _block(content)
			_subtitle(block, tr(request["title"]))
			_paragraph(block, tr(request["story"]))


func _accept(id: String) -> void:
	if Game.accept_mail(id):
		ui.artwork.react("reading")
		Sound.play_effect("tap")


func _deliver() -> void:
	if Game.deliver_mail():
		ui.artwork.react("celebrating")
		Sound.play_effect("catch")


func _shop() -> void:
	_paragraph(content, tr("SHOP_BALANCE") % Game.state["coins"], Style.MUTED)
	for index in range(Game.catalogue["rods"].size()):
		var rod := Game.catalogue["rods"][index] as Dictionary
		var block := _block(content)
		_subtitle(block, tr(rod["name"]))
		_paragraph(block, tr(rod["description"]))
		_paragraph(block, tr("ROD_STATS") % [int(rod["interval"]), int(rod["storage"])], Style.MUTED)
		var level := int(Game.state["rod"])
		if index <= level:
			_paragraph(block, tr("SHOP_EQUIPPED" if index == level else "SHOP_OWNED"), Style.TEAL)
		elif index == level + 1:
			_button(block, tr("ROD_BUY") % int(rod["price"]), _buy_rod.bind(index), true)
		else:
			_paragraph(block, tr("ROD_LOCKED"), Style.MUTED)


func _buy_rod(level: int) -> void:
	var rod := Game.catalogue["rods"][level] as Dictionary
	ui.confirm("ROD_BUY_TITLE", tr("ROD_BUY_BODY") % [tr(rod["name"]), int(rod["price"])], Game.buy_rod.bind(level))


func _book() -> void:
	var state: Dictionary = Game.state
	var records: Dictionary = state["records"]
	var postcards: Array = state["postcards"]
	_paragraph(content, tr("BOOK_PROGRESS") % [records.size(), Game.catalogue["fish"].size(), postcards.size(), Game.catalogue["islands"].size()], Style.MUTED)
	_subtitle(content, tr("BOOK_POSTCARDS"))
	if postcards.is_empty():
		_paragraph(content, tr("BOOK_NO_POSTCARDS"))
	for id: String in postcards:
		var island := Game.catalogue["islands"][id] as Dictionary
		var postcard := _block(content)
		_subtitle(postcard, tr(island["name"]))
		_paragraph(postcard, tr(island["description"]), Style.MUTED)
	_subtitle(content, tr("BOOK_FISH"))
	if records.is_empty():
		_paragraph(content, tr("BOOK_NO_FISH"))
	for id: String in records:
		var fish := Game.item(id)
		var record := records[id] as Dictionary
		var block := _block(content)
		var row := _row(block)
		_icon(row, "fish", fish)
		_subtitle(row, tr(fish["name"]), true)
		_paragraph(block, tr(fish["description"]))
		_paragraph(block, tr("BOOK_RECORD") % [tr(fish["rarity"]), int(record["count"]), float(record["best"])], Style.MUTED)
		var habitat := Game.catalogue["islands"][fish["habitat"]] as Dictionary
		_paragraph(block, tr("BOOK_HABITAT") % [tr(habitat["name"]), tr("WEATHER_" + str(fish["weather"]).to_upper()), tr("PREF_" + str(fish["time"]).to_upper())], Style.MUTED)


func _settings() -> void:
	var preferences: Dictionary = Game.state["settings"]
	_choice(content, "LANGUAGE", ["English", "Bahasa Indonesia"], 1 if preferences["language"] == "id" else 0, func(index: int): Game.set_setting("language", ["en", "id"][index]))
	_choice(content, "GAME_CLOCK", [tr("CLOCK_GAME"), tr("CLOCK_LOCAL")], 1 if preferences["time_mode"] == "local" else 0, func(index: int): Game.set_setting("time_mode", ["game", "local"][index]))
	_choice(content, "FRAME_RATE", [tr("FPS_60"), tr("FPS_30")], 1 if int(preferences["fps"]) == 30 else 0, func(index: int): Game.set_setting("fps", [60, 30][index]))
	_check(content, "FULLSCREEN", get_window().mode == Window.MODE_FULLSCREEN, ui._set_fullscreen)
	_subtitle(content, tr("AUDIO"))
	for key: String in ["master", "music", "ambient", "effects"]:
		_slider(content, "VOLUME_" + key.to_upper(), key, 0.0, 1.0, 0.05)
	_subtitle(content, tr("COMPANION_SETTINGS"))
	_check(content, "ALWAYS_ON_TOP", bool(preferences["top"]), func(active: bool): Game.set_setting("top", active))
	_check(content, "SILENT_COMPANION", bool(preferences["silent"]), func(active: bool): Game.set_setting("silent", active))
	_check(content, "CLICK_THROUGH", bool(preferences["clickthrough"]), func(active: bool): Game.set_setting("clickthrough", active))
	_slider(content, "OPACITY", "opacity", 0.35, 1.0, 0.05)
	_slider(content, "WINDOW_SIZE", "companion_scale", 0.8, 1.45, 0.05)
	_paragraph(content, tr("COMPANION_HELP"), Style.MUTED)
	_button(content, tr("DESKTOP"), ui.toggle_companion, true)
	_subtitle(content, tr("SAVE"))
	_button(content, tr("SAVE_NOW"), _save, true)
	_button(content, tr("CREDITS"), ui._open.bind("credits"))


func _credits() -> void:
	_button(content, tr("SETTINGS"), ui._open.bind("settings"))
	_subtitle(content, "Godot Engine")
	_paragraph(content, Engine.get_license_text())
	_subtitle(content, tr("THIRD_PARTY_NOTICES"))
	var copyrights := Engine.get_copyright_info()
	for notice: Dictionary in copyrights:
		_subtitle(content, str(notice["name"]))
		for part: Dictionary in notice["parts"]:
			_paragraph(content, "\n".join(part["copyright"]) + "\n" + str(part["license"]))
	var licenses := Engine.get_license_info()
	for name_key: String in licenses:
		_subtitle(content, name_key)
		_paragraph(content, licenses[name_key])


func _save() -> void:
	Game.announce("NOTICE_SAVE" if Game.save_now() else "ERROR_SAVE")


func _block(parent: VBoxContainer) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Style.paper(Color("#f7ead2"), Color("#d4c9ab"), 13, 1))
	parent.add_child(frame)
	var block := VBoxContainer.new()
	block.add_theme_constant_override("separation", 7)
	frame.add_child(block)
	return block


func _row(parent: VBoxContainer) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	parent.add_child(line)
	return line


func _icon(parent: HBoxContainer, kind: String, detail: Dictionary = {}) -> void:
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(34, 28)
	parent.add_child(slot)
	ui.glyph(slot, kind, Rect2(0, 0, 31, 28), Style.INK, detail)


func _subtitle(parent: Container, words: String, expand: bool = false) -> Label:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", ui.display_typeface)
	label.add_theme_font_size_override("font_size", 20)
	if expand:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _paragraph(parent: Container, words: String, color: Color = Style.INK) -> Label:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 15)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Container, words: String, callback: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = words
	button.custom_minimum_size.y = 34
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(callback)
	if primary:
		button.add_theme_stylebox_override("normal", Style.paper(Style.TEAL, Color("#4b7b82"), 10))
		button.add_theme_color_override("font_color", Style.CREAM)
	parent.add_child(button)
	return button


func _check(parent: VBoxContainer, key: String, active: bool, callback: Callable) -> void:
	var button := CheckButton.new()
	button.text = tr(key)
	button.button_pressed = active
	button.custom_minimum_size.y = 37
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.toggled.connect(callback)
	parent.add_child(button)


func _choice(parent: VBoxContainer, key: String, choices: Array, selected: int, callback: Callable) -> void:
	var line := _row(parent)
	var caption := _paragraph(line, tr(key))
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var option := OptionButton.new()
	option.custom_minimum_size.x = 170
	for choice: String in choices:
		option.add_item(choice)
	option.select(selected)
	option.item_selected.connect(callback)
	line.add_child(option)


func _slider(parent: VBoxContainer, name_key: String, setting: String, low: float, high: float, step: float) -> void:
	var line := _row(parent)
	var caption := _paragraph(line, tr(name_key))
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(135, 24)
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = float(Game.state["settings"][setting])
	slider.tooltip_text = "%d%%" % roundi(slider.value * 100)
	slider.value_changed.connect(func(value: float):
		slider.tooltip_text = "%d%%" % roundi(value * 100)
		Game.set_setting(setting, value)
	)
	line.add_child(slider)
