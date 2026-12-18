extends RefCounted

const SaveStore = preload("res://scripts/core/save_store.gd")

var runner: Node


func run(host: Node, main: Control, root: String) -> void:
	runner = host
	_migrate(root.path_join("phase2-migration"))
	await _customization(main, root.path_join("phase2-boat"))
	_residents(main, root.path_join("phase2-quests"))
	_parcels(root.path_join("phase2-parcel"))


func _migrate(path: String) -> void:
	var now := Game.timestamp()
	var original := Game.defaults(now)
	for key in ["boat", "villagers", "quests"]:
		original.erase(key)
	original["version"] = 2
	original["generation"] = 4
	original["coins"] = 219
	original["rod"] = 1
	original["inventory"] = {"shell": 2}
	original["relationships"] = {"bay": 2}
	original["mail"] = {"id": "first_post"}
	original["settings"]["language"] = "id"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	var payload := JSON.stringify(original)
	var slot := FileAccess.open(path.path_join("voyage-0.json"), FileAccess.WRITE)
	slot.store_string(JSON.stringify({"payload": payload, "digest": payload.sha256_text()}))
	slot.close()
	Game.open_game(path, now)
	runner._check(Game.state["version"] == SaveStore.VERSION and Game.deck_size() == Vector2i(5, 2) and Game.state["quests"].is_empty(), "real Phase 1 slot migrates to the Phase 2 deck and quest state")
	runner._check(Game.state["coins"] == 219 and Game.state["rod"] == 1 and Game.state["inventory"]["shell"] == 2, "migration preserves purse, gear, and creel")
	runner._check(Game.trust("bay") == 2 and Game.state["mail"]["id"] == "first_post" and TranslationServer.get_locale() == "id", "migration preserves active story mail, resident trust, and language")


func _customization(main: Control, path: String) -> void:
	Game.open_game(path, Game.timestamp())
	main.nav_buttons["workshop"].pressed.emit()
	var workshop: Control = main.journal.content.get_child(0)
	runner._check(main.journal.heading.text == "Workshop" and workshop.deck.visible, "Workshop toolbar opens the deck editor")
	workshop.tabs["decor_shop"].pressed.emit()
	var buy: Button = runner._find_button(workshop.rows, Game.tr("WORKSHOP_BUY") % 38)
	runner._check(is_instance_valid(buy), "decor shop lists the harbor bench")
	if is_instance_valid(buy):
		buy.pressed.emit()
		main.overlay.confirmed.emit()
		main.overlay.hide()
	runner._check(Game.owns_decoration("harbor_bench") and Game.state["coins"] == 62, "confirmed decor purchase charges once and enters the locker")
	runner._check(not Game.buy_decoration("harbor_bench") and not Game.buy_decoration("round_window") and not Game.buy_decoration("shell_cushion"), "duplicate, route-locked, and reward-only purchases are rejected")
	runner._check(Game.buy_decoration("dune_pot") and Game.buy_decoration("salmon_hull"), "additional floor pieces and finishes can be bought")
	runner._check(not Game.buy_decoration("pine_deck") and Game.state["coins"] == 14, "unaffordable decor does not change the purse")
	workshop.tabs["layout"].pressed.emit()
	await runner.get_tree().process_frame
	workshop._select_piece("harbor_bench")
	workshop.deck._activate(Vector2i(0, 0))
	runner._check(Game.state["boat"]["layout"].has("harbor_bench"), "placing from the locker writes a deck placement")
	runner._check(not Game.place_decoration("dune_pot", Vector2i(1, 0), 0), "a two-cell bench blocks both squares")
	runner._check(not Game.place_decoration("harbor_bench", Vector2i(4, 0), 0) and not Game.place_decoration("dune_pot", Vector2i.ZERO, -1), "edge and rotation validation reject invalid placing")
	workshop._rotate()
	runner._check(int(Game.state["boat"]["layout"]["harbor_bench"]["rotation"]) == 1 and Game.can_place_decoration("dune_pot", Vector2i(1, 0), 0), "rotation persists and changes the collision footprint")
	var payload := {"id": "harbor_bench", "rotation": 1, "offset": Vector2i.ZERO}
	var destination: Vector2 = workshop.deck._rect(Rect2i(3, 0, 1, 1)).get_center()
	runner._check(workshop.deck._can_drop_data(destination, payload), "deck drop handler validates an open destination")
	workshop.deck._drop_data(destination, payload)
	runner._check(int(Game.state["boat"]["layout"]["harbor_bench"]["x"]) == 3, "drop handler moves the existing piece")
	runner._check(Game.equip_decoration("salmon_hull") and not Game.equip_decoration("dune_pot"), "finishes equip to their named slot and furniture cannot fill it")
	runner._check(Game.place_decoration("dune_pot", Vector2i(1, 1), 0) and Game.stow_decoration("dune_pot") and Game.owns_decoration("dune_pot"), "stowing clears the deck and keeps ownership")
	Game.state["coins"] = 900
	runner._check(not Game.buy_boat_upgrade("hull", 2) and Game.buy_boat_upgrade("hull", 1) and not Game.buy_boat_upgrade("hull", 2), "hull upgrades must be sequential and respect the rod requirement")
	runner._check(Game.deck_size() == Vector2i(6, 2) and Game.place_decoration("dune_pot", Vector2i(5, 1), 0), "expanded hull exposes usable new deck squares")
	runner._check(Game.buy_boat_upgrade("hold", 1) and Game.capacity() == 36, "cargo hold increases actual storage")
	runner._check(Game.buy_boat_upgrade("sail", 1) and Game.travel_seconds("mist") == 11, "sail changes the next voyage duration")
	runner._check(Game.buy_boat_upgrade("chart", 1) and Game.chart_price("mist") == 31, "chart table discounts actual permits")
	runner._check(Game.buy_rod(1) and Game.buy_boat_upgrade("rig", 1) and is_equal_approx(Game.auto_fish_interval(), 32.3), "fishing rig shortens automatic catch intervals")
	Game.open_game(path, Game.timestamp())
	var boat: Dictionary = Game.state["boat"]
	runner._check(int(boat["layout"]["harbor_bench"]["x"]) == 3 and int(boat["layout"]["harbor_bench"]["rotation"]) == 1 and boat["finishes"]["paint"] == "salmon_hull", "layout position, orientation, and finish round-trip")
	runner._check(Game.deck_size() == Vector2i(6, 2) and Game.capacity() == 48, "hull and hold survive restart")


func _residents(main: Control, path: String) -> void:
	var now := Game.timestamp()
	Game.open_game(path, now)
	runner._check(not Game.talk_to_villager() and not Game.accept_quest("shell_stitch"), "shore and introduction gate resident interactions")
	Game.explore()
	main.villager_action.pressed.emit()
	var talk: Button = runner._find_button(main.journal.content, Game.tr("VILLAGER_TALK"))
	if is_instance_valid(talk):
		talk.pressed.emit()
	runner._check(Game.trust("bay") == 1 and Game.state["villagers"]["bay"]["last_line"] == "meet", "talk button meets Pip and records the introduction")
	runner._check(Game.talk_to_villager() and Game.trust("bay") == 1, "repeat dialogue does not farm trust")
	var accept: Button = runner._find_button(main.journal.content, Game.tr("QUEST_ACCEPT"))
	if is_instance_valid(accept):
		accept.pressed.emit()
	runner._check(Game.quest_status("shell_stitch") == "active" and not Game.accept_quest("shell_stitch"), "villager offers the real request and cannot accept it twice")
	runner._check(not Game.turn_in_quest("shell_stitch"), "gather quest checks missing supplies")
	Game.explore()
	Game.state["last_forage"]["bay"] = 0
	Game.explore()
	runner._check(Game.quest_progress("shell_stitch") == 2, "foraging supplies count toward the quest")
	var before := int(Game.state["coins"])
	var finish: Button = runner._find_button(main.journal.content, Game.tr("QUEST_TURN_IN"))
	if is_instance_valid(finish):
		finish.pressed.emit()
	runner._check(Game.quest_status("shell_stitch") == "done" and Game.inventory_count() == 0 and Game.state["coins"] == before + 34, "turn-in consumes resources and records its exact reward")
	runner._check(Game.owns_decoration("shell_cushion") and not Game.turn_in_quest("shell_stitch"), "quest furniture rewards cannot be replayed")
	Game.accept_mail("first_post")
	Game.deliver_mail()
	runner._check(Game.talk_to_villager() and Game.state["villagers"]["bay"]["last_line"] == "after_mail", "story mail unlocks follow-up dialogue")
	runner._check(Game.talk_to_villager() and Game.state["villagers"]["bay"]["last_line"] == "trusted", "trust threshold unlocks the personal story")
	Game._add_item("shell")
	Game._add_item("shell")
	runner._check(Game.give_villager_gift() and not Game.give_villager_gift() and Game.inventory_count() == 1, "a gift consumes one item and has a saved cooldown")
	Game._award_fish("dune_darter")
	runner._check(Game.accept_quest("bay_tally") and Game.quest_progress("bay_tally") == 0, "catch requests ignore existing fishing records")
	Game.set_automation("auto_fish", true)
	now = int(Game.state["last_active"])
	Game.save_at(now)
	Game.open_game(path, now + 144)
	runner._check(Game.quest_progress("bay_tally") == 3 and Game.quest_status("bay_tally") == "active", "offline fishing counts new catches without claiming the quest automatically")
	runner._check(not Game.give_villager_gift() and Game.owns_decoration("shell_cushion") and Game.turn_in_quest("bay_tally"), "gift cooldown, quest reward, and active fishing objective survive reload")
	main.nav_buttons["quests"].pressed.emit()
	runner._check(main.journal.heading.text == "Quests", "quest journal is reachable from the main toolbar")
	Game.set_setting("language", "id")
	runner._check(main.journal.heading.text == "Misi" and Game.tr(Game.quest("shell_stitch")["title"]) == "Jahitan untuk ambang jendela", "Phase 2 panels and content switch languages live")
	Game.set_setting("language", "en")


func _parcels(path: String) -> void:
	var now := Game.timestamp()
	Game.open_game(path, now)
	Game.state["unlocked"].append("mist")
	Game.state["visited"].assign(["bay", "mist"])
	Game.state["delivered"].assign(["first_post", "fog_post"])
	Game.state["island"] = "mist"
	Game.talk_to_villager()
	runner._check(Game.accept_quest("spare_clapper") and Game.mail_used() == 1 and not Game.turn_in_quest("spare_clapper"), "parcel reserves a mail slot and cannot be turned in at its origin")
	Game.state["unlocked"].append("moon")
	runner._check(not Game.accept_mail("reef_post"), "parcel slot blocks other mail when the locker is full")
	Game.state["coins"] = 200
	runner._check(Game.buy_boat_upgrade("satchel", 1) and Game.accept_mail("reef_post") and Game.mail_used() == 2, "locker upgrade enables carrying the parcel and a story letter")
	runner._check(Game.abandon_quest("spare_clapper") and Game.mail_used() == 1 and Game.accept_quest("spare_clapper"), "abandoning an active parcel frees its slot and allows a fresh attempt")
	Game.start_voyage("bay")
	Game.set_automation("auto_sail", true)
	now = int(Game.state["last_active"])
	Game.save_at(now)
	Game.open_game(path, now + 20)
	runner._check(Game.quest_progress("spare_clapper") == 1 and Game.mail_used() == 2, "a parcel survives a saved voyage and can be handed off after offline arrival")
	runner._check(Game.turn_in_quest("spare_clapper") and Game.mail_used() == 1 and not Game.turn_in_quest("spare_clapper"), "parcel completes once and releases only its own slot")
