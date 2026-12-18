extends VBoxContainer

const DeckBoard = preload("res://scripts/ui/deck_board.gd")
const BoatRules = preload("res://scripts/core/boat_rules.gd")
const Style = preload("res://scripts/ui/theme.gd")

var journal: Control
var deck: DeckBoard
var actions: HBoxContainer
var details: Label
var rows: VBoxContainer
var purse: Label
var tabs: Dictionary = {}
var section: String = "layout"
var selected: String = ""
var turn: int = 0
var _signature: int = 0


func setup(parent_journal: Control) -> void:
	journal = parent_journal
	add_theme_constant_override("separation", 9)
	var tab_row: HBoxContainer = journal._row(self)
	for id: String in ["layout", "decor_shop", "boat_upgrades"]:
		var button: Button = journal._button(tab_row, tr("WORKSHOP_" + id.to_upper()), _select_tab.bind(id))
		button.toggle_mode = true
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		tabs[id] = button
	purse = journal._paragraph(self, "", Style.MUTED)
	details = journal._paragraph(self, "", Style.MUTED)
	deck = DeckBoard.new()
	deck.picked.connect(_select_piece)
	add_child(deck)
	actions = journal._row(self)
	rows = VBoxContainer.new()
	rows.add_theme_constant_override("separation", 9)
	add_child(rows)
	Game.changed.connect(_refresh)
	_rebuild()


func _select_tab(id: String) -> void:
	section = id
	journal.scroll.scroll_vertical = 0
	_rebuild()


func _refresh() -> void:
	var signature := hash([Game.state["boat"], Game.state["coins"], Game.state["unlocked"], Game.state["rod"]])
	if signature != _signature:
		if not selected.is_empty() and not Game.owns_decoration(selected):
			selected = ""
			turn = 0
		_rebuild()


func _rebuild() -> void:
	_signature = hash([Game.state["boat"], Game.state["coins"], Game.state["unlocked"], Game.state["rod"]])
	purse.text = tr("SHOP_BALANCE") % Game.state["coins"]
	for id: String in tabs:
		tabs[id].set_pressed_no_signal(id == section)
	_clear(rows)
	var show_layout := section == "layout"
	deck.visible = show_layout
	actions.visible = show_layout
	details.visible = show_layout
	match section:
		"layout": _layout()
		"decor_shop": _market()
		"boat_upgrades": _upgrades()


func _layout() -> void:
	var boat: Dictionary = Game.state["boat"]
	if boat["owned"].is_empty():
		journal._paragraph(rows, tr("WORKSHOP_EMPTY"))
		journal._button(rows, tr("WORKSHOP_DECOR_SHOP"), _select_tab.bind("decor_shop"), true)
	for id: String in boat["owned"]:
		var item := Game.decoration(id)
		var block: VBoxContainer = journal._block(rows)
		var slot: String = item["slot"]
		if slot.is_empty():
			var mark := "WORKSHOP_ON_DECK" if boat["layout"].has(id) else "WORKSHOP_IN_LOCKER"
			var pick: Button = journal._button(block, "%s  ·  %s" % [tr(item["name"]), tr(mark)], _select_piece.bind(id))
			pick.tooltip_text = tr(item["description"])
		else:
			var line: HBoxContainer = journal._row(block)
			journal._subtitle(line, tr(item["name"]), true)
			var active: bool = boat["finishes"].get(slot, "") == id
			var callback := Game.stow_decoration.bind(id) if active else Game.equip_decoration.bind(id)
			journal._button(line, tr("WORKSHOP_STOW" if active else "WORKSHOP_EQUIP"), callback)
	_show_selection()


func _select_piece(id: String) -> void:
	selected = id
	var placement: Dictionary = Game.state["boat"]["layout"].get(id, {})
	turn = int(placement.get("rotation", 0))
	_show_selection()


func _show_selection() -> void:
	deck.selected = selected
	deck.quarter_turn = turn
	deck.queue_redraw()
	_clear(actions)
	details.text = tr("WORKSHOP_LAYOUT_HELP")
	if selected.is_empty():
		return
	details.text = tr("WORKSHOP_SELECTION") % [tr(Game.decoration(selected)["name"]), turn * 90]
	journal._button(actions, tr("WORKSHOP_ROTATE"), _rotate)
	if Game.state["boat"]["layout"].has(selected):
		journal._button(actions, tr("WORKSHOP_STOW"), _stow)


func _rotate() -> void:
	turn = (turn + 1) % 4
	var placement: Dictionary = Game.state["boat"]["layout"].get(selected, {})
	if not placement.is_empty() and Game.can_place_decoration(selected, BoatRules.anchor(placement), turn):
		Game.place_decoration(selected, BoatRules.anchor(placement), turn)
	_show_selection()


func _stow() -> void:
	var id := selected
	selected = ""
	Game.stow_decoration(id)
	_show_selection()


func _market() -> void:
	for id: String in Game.catalogue["boat"]["decor"]:
		var item := Game.decoration(id)
		var block: VBoxContainer = journal._block(rows)
		journal._subtitle(block, tr(item["name"]))
		journal._paragraph(block, tr(item["description"]), Style.MUTED)
		if Game.owns_decoration(id):
			journal._paragraph(block, tr("WORKSHOP_OWNED"), Style.TEAL)
		elif int(item["price"]) < 0:
			journal._paragraph(block, tr("WORKSHOP_QUEST_GIFT"), Style.MUTED)
		elif not str(item["unlock"]).is_empty() and item["unlock"] not in Game.state["unlocked"]:
			journal._paragraph(block, tr("WORKSHOP_REGION") % tr(Game.catalogue["islands"][item["unlock"]]["name"]))
		else:
			journal._button(block, tr("WORKSHOP_BUY") % int(item["price"]), _confirm_decor.bind(id), true)


func _upgrades() -> void:
	var upgrades: Dictionary = Game.catalogue["boat"]["upgrades"]
	for id: String in upgrades:
		var item: Dictionary = upgrades[id]
		var level := Game.boat_upgrade_level(id)
		var block: VBoxContainer = journal._block(rows)
		journal._subtitle(block, tr(item["name"]))
		journal._paragraph(block, tr(item["description"]), Style.MUTED)
		journal._paragraph(block, tr("WORKSHOP_LEVEL") % [level, item["levels"].size()])
		if level >= item["levels"].size():
			continue
		var offer: Dictionary = item["levels"][level]
		if int(Game.state["rod"]) < int(offer["rod"]):
			journal._paragraph(block, tr("MAP_ROD_REQUIREMENT") % tr(Game.catalogue["rods"][int(offer["rod"])]["name"]))
		else:
			journal._button(block, tr("ROD_BUY") % int(offer["price"]), _confirm_upgrade.bind(id, level + 1), true)


func _confirm_decor(id: String) -> void:
	var item := Game.decoration(id)
	journal.ui.confirm("WORKSHOP_PURCHASE_TITLE", tr("WORKSHOP_PURCHASE_BODY") % [tr(item["name"]), int(item["price"])], Game.buy_decoration.bind(id))


func _confirm_upgrade(id: String, level: int) -> void:
	var item := Game.catalogue["boat"]["upgrades"][id] as Dictionary
	journal.ui.confirm("WORKSHOP_UPGRADE_TITLE", tr("WORKSHOP_UPGRADE_BODY") % [tr(item["name"]), level, int(item["levels"][level - 1]["price"])], Game.buy_boat_upgrade.bind(id, level))


func _clear(parent: Container) -> void:
	for child: Node in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
