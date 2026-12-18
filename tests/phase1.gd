extends Node

const SaveStore = preload("res://scripts/core/save_store.gd")
const MainScene = preload("res://scenes/main/main.tscn")
const PhaseTwoChecks = preload("res://tests/phase2_checks.gd")

var checks: int = 0
var failures: int = 0
var scratch: String
var now: int


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	now = Game.timestamp()
	scratch = "user://tests/%s-%s" % [OS.get_process_id(), Time.get_ticks_usec()]
	Game.random.seed = 50624
	_check(OS.get_cmdline_user_args().has("--test-save"), "test mode bypasses the normal save")
	Game.open_game(scratch.path_join("campaign"), now)
	var native := DisplayServer.get_name() != "headless"
	var main := MainScene.instantiate()
	add_child(main)
	await get_tree().process_frame
	_campaign(main)
	_storage()
	_offline()
	_language_and_data(main)
	_migration_and_recovery()
	var phase_two := PhaseTwoChecks.new()
	await phase_two.run(self, main, scratch)
	if native:
		await _windows(main)
	await Sound.finish()
	main.queue_free()
	await get_tree().process_frame
	var directory := DirAccess.open(scratch)
	if directory != null:
		_clean(directory)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(scratch))
	print("Miko's Mailboat gameplay suite: %s checks, %s failures (%s)." % [checks, failures, DisplayServer.get_name()])
	get_tree().quit(0 if failures == 0 else 1)


func _campaign(main: Control) -> void:
	_check(Game.state["coins"] == 100, "new player has 100 coins")
	_check(Game.state["rod"] == 0 and Game.state["unlocked"] == ["bay"], "basic equipment and starting island")
	_check(main.coins.text == "100", "normal scene shows the starting purse")
	_check(not Game.buy_rod(1) and Game.state["coins"] == 100, "unaffordable purchase preserves balance")
	_check(not Game.buy_rod(2), "rod upgrades cannot be skipped")
	Game.steer(-1.0, 2.0)
	_check(is_equal_approx(float(Game.state["boat_position"]), -1.0), "manual steering reaches and respects the deep-water boundary")
	main.hero_action.pressed.emit()
	_check("bay" in Game.state["visited"] and "bay" in Game.state["postcards"], "shore button discovers bay and postcard")
	_check(Game.state["coins"] == 115, "first shore exploration earns its configured reward")
	main.nav_buttons["fishing"].pressed.emit()
	_check(main.journal.section == "fishing" and main.cast_button.visible, "fishing toolbar opens the real controls")
	main.cast_button.pressed.emit()
	_check(Game.fishing_stage == "waiting", "cast button enters waiting phase")
	Game.update_fishing(5.0, false)
	_check(Game.fishing_stage == "bite", "cast timer creates a bite")
	main.cast_button.pressed.emit()
	_check(Game.fishing_stage == "reeling", "hooking the bite enters the reeling phase")
	for step in range(700):
		if Game.fishing_stage != "reeling":
			break
		Game.update_fishing(0.02, Game.tension < 0.69)
	_check(Game.fishing_stage == "ready" and Game.inventory_count() == 1, "balanced reeling grants one fish")
	_check(Game.state["records"].size() == 1, "fish encyclopedia records the catch")
	var species: String = Game.state["inventory"].keys()[0] if Game.inventory_count() == 1 else "dune_darter"
	var market := int(Game.item(species)["price"])
	main.nav_buttons["inventory"].pressed.emit()
	_check(main.journal.section == "inventory", "inventory toolbar opens")
	var sell := _find_button(main.journal.content, Game.tr("SELL_ONE") % market)
	_check(sell != null, "inventory offers the catch for sale")
	if sell != null:
		sell.pressed.emit()
	_check(Game.state["coins"] == 115 + market and Game.inventory_count() == 0, "selling one fish earns coins once")
	_check(not Game.sell(species, 1) and not Game.sell(species, -1), "selling absent or negative quantities is rejected")
	main.nav_buttons["shop"].pressed.emit()
	var upgrade := _find_button(main.journal.content, Game.tr("ROD_BUY") % 110)
	_check(upgrade != null, "shop offers the next rod")
	if upgrade != null:
		upgrade.pressed.emit()
		main.overlay.confirmed.emit()
		main.overlay.hide()
	_check(Game.state["rod"] == 1 and Game.state["coins"] == 5 + market, "confirmed rod purchase equips it and debits the purse")
	_check(not Game.buy_rod(1), "a previously purchased rod cannot be bought again")
	_check(not Game.unlock_island("mist"), "required delivery gates island access")
	main.board_action.pressed.emit()
	var accept := _find_button(main.journal.content, Game.tr("MAIL_ACCEPT"))
	_check(accept != null, "post office offers the first delivery")
	if accept != null:
		accept.pressed.emit()
	_check(not Game.accept_mail("first_post"), "active letter cannot be accepted twice")
	var deliver := _find_button(main.journal.content, Game.tr("MAIL_DELIVER"))
	_check(deliver != null, "visited destination offers handoff")
	var before := int(Game.state["coins"])
	if deliver != null:
		deliver.pressed.emit()
	_check("first_post" in Game.state["delivered"] and Game.state["coins"] == before + 75, "delivery button records the quest and grants its reward")
	_check(not Game.deliver_mail() and not Game.accept_mail("first_post"), "finished quest cannot pay again")
	before = int(Game.state["coins"])
	_check(Game.unlock_island("mist") and Game.state["coins"] == before - 35, "earned chart unlocks and charges once")
	_check(not Game.unlock_island("mist"), "duplicate chart purchase is rejected")
	_check(Game.start_voyage("mist"), "newly unlocked island is a valid route")
	var sailing: Dictionary = Game.state["voyage"].duplicate()
	_check(Game.save_at(now), "write voyage to local storage")
	Game.open_game(scratch.path_join("campaign"), now)
	_check(Game.state["voyage"] == sailing, "a voyage resumes after save and reload")
	_check(Game.state["rod"] == 1 and Game.state["mail"].is_empty(), "equipment and completed mail persist")
	var arrival := Game.advance(now + 30)
	_check(arrival.get("voyages") == 1 and Game.state["island"] == "mist", "elapsed-time update completes the active voyage")
	_check(Game.accept_mail("fog_post") and not Game.deliver_mail(), "new island opens its letter and requires going ashore")
	_check(Game.explore() and Game.deliver_mail(), "second island has a complete delivery")


func _storage() -> void:
	Game.open_game(scratch.path_join("inventory"), now)
	Game.state["inventory"] = {"shell": Game.capacity()}
	Game.cast_action()
	_check(Game.fishing_stage == "ready", "a full creel blocks casting")
	_check(Game.explore() and not Game.explore(), "a postcard needs no creel slot; foraging validates free space")
	_check(Game.sell("shell", 1) and Game.explore(), "selling opens a slot for the island resource")
	_check(Game.inventory_count() == Game.capacity(), "foraging cannot overflow capacity")
	Game.state["inventory"] = {}
	Game.cast_action()
	Game.update_fishing(6.0, false)
	Game.update_fishing(6.0, false)
	_check(Game.fishing_stage == "ready" and Game.inventory_count() == 0, "missing a bite grants no fish")
	Game.cast_action()
	Game.update_fishing(6.0, false)
	Game.cast_action()
	for index in range(180):
		Game.update_fishing(0.02, true)
	_check(Game.fishing_stage == "ready" and Game.inventory_count() == 0, "holding the reel too long snaps the line")


func _offline() -> void:
	var path := scratch.path_join("offline")
	Game.open_game(path, now)
	Game.set_automation("auto_fish", true)
	var interval := int(Game.rod()["interval"])
	var started := int(Game.state["last_active"])
	var active := Game.advance(started + interval * 2)
	_check(active.get("fish") == 2 and Game.inventory_count() == 2, "active automation respects the rod interval")
	_check(Game.save_at(started + interval * 2), "save the automation timestamp")
	Game.open_game(path, started + interval * 5)
	_check(Game.inventory_count() == 5 and Game.state["offline_report"].get("fish") == 3, "three eligible offline catches reach inventory and the report")
	Game.open_game(path, started + interval * 5)
	_check(Game.inventory_count() == 5 and Game.state["offline_report"].get("fish") == 3, "reopening cannot duplicate rewards or summary counts")
	Game.dismiss_report()
	Game.open_game(path, started + interval * 5)
	_check(Game.state["offline_report"].is_empty(), "dismissing the summary persists")
	Game.open_game(path, started + interval)
	Game.open_game(path, started + interval * 5)
	_check(Game.inventory_count() == 5, "setting the clock backward cannot replay already processed catches")
	Game.open_game(path, now + interval * 10000)
	_check(Game.inventory_count() == Game.capacity(), "long absences respect inventory capacity")

	var voyage := scratch.path_join("offline-voyage")
	Game.open_game(voyage, now)
	Game.state["unlocked"].append("mist")
	Game.set_automation("auto_fish", true)
	Game.start_voyage("mist")
	_check(Game.save_at(now), "persist an eligible offline voyage fixture")
	Game.open_game(voyage, now + 30)
	_check(Game.state["island"] == "bay" and Game.inventory_count() == 0, "disabled offline sailing leaves the route paused and fishing ineligible")
	Game.set_automation("auto_sail", true)
	_check(Game.save_at(now + 30), "persist the offline sailing setting")
	Game.open_game(voyage, now + 100)
	_check(Game.state["island"] == "mist" and Game.state["offline_report"].get("voyages") == 1, "enabled offline sailing completes exactly one voyage")
	_check(Game.inventory_count() == 1, "offline fishing only starts after the voyage arrives")


func _language_and_data(main: Control) -> void:
	Game.open_game(scratch.path_join("language"), now)
	Game.set_setting("language", "id")
	_check(TranslationServer.get_locale() == "id" and Game.tr("INVENTORY") == "Inventaris", "Godot switches to Indonesian live")
	main._open("inventory")
	_check(main.journal.heading.text == "Inventaris" and "Teluk Kerang" in main.place_title.text, "open UI and world text use the new locale")
	Game.open_game(scratch.path_join("language"), now)
	_check(TranslationServer.get_locale() == "id", "language survives reloading")
	Game.set_setting("language", "en")
	_check(main.journal.heading.text == "Inventory", "switch back to English in an open panel")
	main._open("credits")
	_check(main.journal.heading.text == "Engine licenses" and main.journal.content.get_child_count() > 3, "licenses open inside the game")
	_check(Game.catalogue["fish"].size() == 30 and Game.catalogue["islands"].size() == 5, "catalogue meets the authored content counts")
	var fish_data: Dictionary = Game.catalogue["fish"]
	for id: String in fish_data:
		var fish := fish_data[id] as Dictionary
		var valid := fish.has_all(["name", "description", "rarity", "min", "max", "price", "habitat", "weather", "time", "shape", "color"])
		_check(valid and fish["min"] < fish["max"] and id in Game.catalogue["islands"][fish["habitat"]]["fish"], "complete fish record: " + id)


func _migration_and_recovery() -> void:
	var store := SaveStore.new(scratch.path_join("recovery"))
	var snapshot := Game.defaults(now)
	_check(store.save(snapshot), "write first atomic save slot")
	snapshot["coins"] = 150
	_check(store.save(snapshot), "alternate into the other atomic save slot")
	_check(int(store.load_latest()["coins"]) == 150, "latest valid snapshot wins")
	var newest := store.folder.path_join("voyage-%s.json" % store.active_slot)
	var damaged := FileAccess.open(newest, FileAccess.WRITE)
	damaged.store_string("damaged")
	damaged.close()
	_check(int(store.load_latest()["coins"]) == 100, "corrupt latest save recovers the previous valid snapshot")
	var migrated := SaveStore.migrate({"version": 1, "auto_seconds": 19.5})
	_check(migrated["version"] == SaveStore.VERSION and migrated["fish_time"] == 19.5 and not migrated.has("auto_seconds"), "version-one automation progress migrates")


func _windows(main: Control) -> void:
	var window := get_window()
	window.size = Vector2i(1280, 720)
	Game.open_game(scratch.path_join("phase2-boat"), now)
	main._open("workshop")
	main.toast.hide()
	await get_tree().create_timer(0.22).timeout
	await RenderingServer.frame_post_draw
	_capture("phase2-workshop.png")
	var workshop: Control = main.journal.content.get_child(0)
	_check(workshop.deck.visible and workshop.deck.size.x > 300.0, "expanded workshop deck renders at Windows gameplay size")
	Game.open_game(scratch.path_join("phase2-quests"), now)
	main._open("villager")
	main.toast.hide()
	await get_tree().create_timer(0.22).timeout
	await RenderingServer.frame_post_draw
	_capture("phase2-villager.png")
	_check(_find_button(main.journal.content, Game.tr("VILLAGER_TALK")) != null, "resident dialogue controls render in the native game")
	Game.open_game(scratch.path_join("phase2-boat"), now)
	main._open("")
	main.toast.hide()
	await get_tree().create_timer(1.0).timeout
	var full := await _sample(2.0)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_capture("main-preview.png")
	_check(main.full.visible and window.mode == Window.MODE_WINDOWED, "Windows renders the full game window")
	Game.set_setting("top", true)
	Game.set_setting("clickthrough", true)
	main.toggle_companion()
	await get_tree().create_timer(0.5).timeout
	var compact := await _sample(2.0)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_capture("companion-preview.png")
	_check(main.companion and window.borderless and window.always_on_top, "Windows companion is borderless and always on top")
	_check(window.transparent_bg and window.transparent and window.content_scale_size == Vector2i(560, 200), "Windows companion enables per-pixel transparency and compact layout")
	_check(window.size.y < 0.3 * DisplayServer.screen_get_usable_rect(window.current_screen).size.y, "default companion stays in the bottom desktop strip")
	var pointer_check := await _pointer_regions(window)
	_check(pointer_check, "Windows excludes the transparent corner and includes the restore control in the native hit region")
	main._toggle_compact_menu()
	_check(main.compact_actions.visible, "companion action menu expands")
	_check(is_instance_valid(main.tray) and main.tray.visible, "Windows companion exposes the tray restore control")
	if is_instance_valid(main.tray):
		main.tray.pressed.emit(MOUSE_BUTTON_LEFT, Vector2i.ZERO)
	else:
		main.toggle_companion()
	_check(not main.companion and not window.borderless and not window.always_on_top and not window.transparent, "restore returns to the normal Windows window")
	window.mode = Window.MODE_MINIMIZED
	var minimized := await _sample(1.7)
	_check(Engine.max_fps == 8 and OS.low_processor_usage_mode, "minimized mode lowers frame limit and idles rendering")
	_check(not main.artwork.companion, "restored scene owns normal-world rendering")
	window.mode = Window.MODE_WINDOWED
	for resolution: Vector2i in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		window.size = resolution
		await get_tree().process_frame
		_check(main.full.size.is_equal_approx(Vector2(1280, 720)), "full UI fits the design canvas at %s" % [resolution])
	print("Windows smoke performance: full %s; companion %s; minimized %s" % [full, compact, minimized])


func _pointer_regions(window: Window) -> bool:
	if DisplayServer.get_name() != "Windows":
		return true
	var handle := DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE)
	var script := ProjectSettings.globalize_path("res://tests/window_hit_test.ps1")
	var arguments := PackedStringArray(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", script, str(handle), str(window.size.x), str(window.size.y)])
	var worker := Thread.new()
	var started := worker.start(_native_hit_test.bind(arguments))
	if started != OK:
		return false
	while worker.is_alive():
		await get_tree().process_frame
	return bool(worker.wait_to_finish())


func _native_hit_test(arguments: PackedStringArray) -> bool:
	var output: Array = []
	var result := OS.execute("powershell.exe", arguments, output, true)
	if not output.is_empty():
		print(output[0].strip_edges())
	return result == 0


func _sample(seconds: float) -> String:
	var timestamp := Time.get_ticks_msec()
	var frames := Engine.get_process_frames()
	await get_tree().create_timer(seconds).timeout
	var passed := (Time.get_ticks_msec() - timestamp) / 1000.0
	return "%.1f FPS, %.1f ms/frame process" % [(Engine.get_process_frames() - frames) / passed, Performance.get_monitor(Performance.TIME_PROCESS) * 1000]


func _capture(filename: String) -> void:
	var destination := ProjectSettings.globalize_path("res://build")
	DirAccess.make_dir_recursive_absolute(destination)
	var screenshot := get_viewport().get_texture().get_image()
	screenshot.save_png(destination.path_join(filename))


func _find_button(node: Node, title: String) -> Button:
	for child: Node in node.get_children():
		if child is Button and child.text == title:
			return child
		var nested := _find_button(child, title)
		if nested != null:
			return nested
	return null


func _clean(directory: DirAccess) -> void:
	for name: String in directory.get_files():
		directory.remove(name)
	for name: String in directory.get_directories():
		_clean(DirAccess.open(directory.get_current_dir().path_join(name)))
		directory.remove(name)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
