extends RefCounted

const Style = preload("res://scripts/ui/theme.gd")

var journal: Control


func _init(panel: Control) -> void:
	journal = panel


func villager() -> void:
	var parent: VBoxContainer = journal.content
	var id: String = Game.state["island"]
	if not Game.at_villager(id):
		journal._paragraph(parent, tr("ERROR_VILLAGER_SHORE"))
		if Game.state["voyage"].is_empty():
			journal._button(parent, tr("GO_ASHORE"), journal.ui._explore, true)
		return
	var place := Game.island()
	var person := Game.resident(id)
	var notes: Dictionary = Game.state["villagers"].get(id, {})
	var block: VBoxContainer = journal._block(parent)
	var header: HBoxContainer = journal._row(block)
	journal._icon(header, "resident", {"island": id})
	journal._subtitle(header, tr(place["villager"]), true)
	journal._paragraph(block, tr("VILLAGER_TRUST") % [Game.trust(id), int(person["trust"])], Style.TEAL)
	var line: String = notes.get("last_line", "")
	journal._paragraph(block, tr("VILLAGER_INTRO") if line.is_empty() else tr(person["dialogue"][line]))
	journal._button(block, tr("VILLAGER_TALK"), _talk, true)
	if "meet" in notes.get("seen", []):
		var gift: String = person["gift"]
		var name := tr(Game.item(gift)["name"])
		var ready := Game.gift_ready(id, Game.timestamp())
		var available := int(Game.state["inventory"].get(gift, 0)) > 0
		var button: Button = journal._button(block, tr("VILLAGER_GIFT") % name, _gift)
		button.disabled = not ready or not available
		if not ready:
			journal._paragraph(block, tr("VILLAGER_GIFT_COOLDOWN"), Style.MUTED)
	journal._subtitle(parent, tr("QUESTS"))
	var count: int = 0
	for quest_id: String in Game.catalogue["quests"]:
		var status := Game.quest_status(quest_id)
		var entry := Game.quest(quest_id)
		if status == "active" and Game.quest_destination(quest_id) == id:
			_card(parent, quest_id)
			count += 1
		elif status.is_empty() and entry["giver"] == id and Game.quest_discovered(quest_id):
			_card(parent, quest_id)
			count += 1
	if count == 0:
		journal._paragraph(parent, tr("QUEST_NO_LOCAL"), Style.MUTED)
	journal._button(parent, tr("QUEST_VIEW_LOG"), journal.ui._open.bind("quests"))


func log() -> void:
	var parent: VBoxContainer = journal.content
	journal._paragraph(parent, tr("QUEST_MAIL_SPACE") % [Game.mail_used(), Game.mail_capacity()], Style.MUTED)
	var count: int = 0
	for group: String in ["active", "", "done"]:
		var headed := false
		for id: String in Game.catalogue["quests"]:
			if Game.quest_status(id) != group:
				continue
			if group.is_empty() and not Game.quest_discovered(id):
				continue
			if not headed:
				var heading := "AVAILABLE" if group.is_empty() else group.to_upper()
				journal._subtitle(parent, tr("QUEST_GROUP_" + heading))
				headed = true
			_card(parent, id)
			count += 1
	if count == 0:
		journal._paragraph(parent, tr("QUEST_LOG_EMPTY"))
		journal._button(parent, tr("VILLAGER"), journal.ui._open.bind("villager"), true)


func _card(parent: VBoxContainer, id: String) -> void:
	var entry := Game.quest(id)
	var status := Game.quest_status(id)
	var block: VBoxContainer = journal._block(parent)
	journal._subtitle(block, tr(entry["title"]))
	if status == "done":
		journal._paragraph(block, tr(entry["ending"]))
		return
	journal._paragraph(block, tr(entry["description"]))
	journal._paragraph(block, _objective(entry), Style.MUTED)
	var reward := tr("QUEST_REWARD") % [int(entry["coins"]), int(entry["trust"])]
	if not str(entry["decoration"]).is_empty():
		reward += " · " + tr(Game.decoration(entry["decoration"])["name"])
	journal._paragraph(block, reward, Style.TEAL)
	if status.is_empty():
		var error := Game.quest_offer_error(id)
		if error.is_empty():
			journal._button(block, tr("QUEST_ACCEPT"), Game.accept_quest.bind(id), true)
		elif error != "ERROR_QUEST_OFFER":
			journal._paragraph(block, tr(error), Style.MUTED)
		else:
			journal._paragraph(block, tr("QUEST_RETURN") % tr(Game.catalogue["islands"][entry["giver"]]["name"]), Style.MUTED)
		return
	var destination := Game.quest_destination(id)
	journal._paragraph(block, tr("QUEST_PROGRESS") % [Game.quest_progress(id), int(entry["quantity"]), tr(Game.catalogue["islands"][destination]["name"])])
	var row: HBoxContainer = journal._row(block)
	if Game.at_villager(destination) and Game.quest_progress(id) >= int(entry["quantity"]):
		journal._button(row, tr("QUEST_TURN_IN"), _turn_in.bind(id), true)
	if journal.section == "quests":
		journal._button(row, tr("QUEST_ABANDON"), _confirm_abandon.bind(id))


func _objective(entry: Dictionary) -> String:
	match entry["kind"]:
		"gather":
			return tr("QUEST_GATHER") % [int(entry["quantity"]), tr(Game.item(entry["target"])["name"])]
		"catch":
			return tr("QUEST_CATCH") % [int(entry["quantity"]), tr(Game.catalogue["islands"][entry["target"]]["name"])]
		"parcel":
			var place: Dictionary = Game.catalogue["islands"][entry["target"]]
			return tr("QUEST_PARCEL") % [tr(place["villager"]), tr(place["name"])]
	return ""


func _talk() -> void:
	if Game.talk_to_villager():
		journal.ui.artwork.react("looking")
		Sound.play_effect("tap")


func _gift() -> void:
	if Game.give_villager_gift():
		journal.ui.artwork.react("celebrating")
		Sound.play_effect("pet")


func _turn_in(id: String) -> void:
	if Game.turn_in_quest(id):
		journal.ui.artwork.react("celebrating")
		Sound.play_effect("catch")


func _confirm_abandon(id: String) -> void:
	journal.ui.confirm("QUEST_ABANDON_TITLE", tr("QUEST_ABANDON_BODY") % tr(Game.quest(id)["title"]), Game.abandon_quest.bind(id))
