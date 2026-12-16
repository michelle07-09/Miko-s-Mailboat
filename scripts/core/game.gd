extends Node

signal changed
signal announcement(key: String, arguments: Array)
signal cast_changed(stage: String)
signal catch_made(species: String)

const SaveStore = preload("res://scripts/core/save_store.gd")
const OFFLINE_LIMIT: int = 8 * 60 * 60
const AUTOSAVE_SECONDS: int = 12

var catalogue: Dictionary
var state: Dictionary
var store: SaveStore
var random := RandomNumberGenerator.new()
var fishing_stage: String = "ready"
var fishing_time: float = 0.0
var tension: float = 0.0
var reel_progress: float = 0.0
var fish_pull: float = 0.0
var _reel_time: float = 0.0
var _last_save: int = 0
var _test_mode: bool = false


func _ready() -> void:
	catalogue = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	_load_languages()
	_test_mode = OS.get_cmdline_user_args().has("--test-save")
	open_game("user://mailboat-test" if _test_mode else "user://mailboat", timestamp())
	if not _test_mode:
		var clock := Timer.new()
		clock.wait_time = 1.0
		clock.timeout.connect(_tick)
		add_child(clock)
		clock.start()


func defaults(now: int) -> Dictionary:
	return {
		"version": SaveStore.VERSION, "last_active": now,
		"profile": {"name": "Miko"}, "coins": int(catalogue["starting_coins"]),
		"inventory": {}, "records": {}, "rod": 0, "friendship": 0,
		"island": "bay", "unlocked": ["bay"], "visited": [], "postcards": [],
		"voyage": {}, "mail": {}, "delivered": [], "relationships": {},
		"auto_fish": false, "auto_sail": false, "fish_time": 0.0,
		"boat_position": 0.0,
		"offline_report": {}, "last_pet": 0, "last_forage": {},
		"settings": {
			"language": "en", "fps": 60, "time_mode": "game",
			"master": 0.65, "music": 0.45, "ambient": 0.6, "effects": 0.75,
			"silent": true, "top": true, "clickthrough": false, "opacity": 1.0,
			"companion_scale": 1.0, "companion_position": [], "fullscreen": false,
			"full_position": [], "full_size": []
		}
	}


func open_game(folder: String, now: int) -> void:
	store = SaveStore.new(folder)
	state = defaults(now)
	var loaded := store.load_latest()
	for key: String in state:
		if loaded.has(key) and typeof(loaded[key]) == typeof(state[key]):
			if key == "settings":
				state[key].merge(loaded[key], true)
			else:
				state[key] = loaded[key]
		elif loaded.has(key) and state[key] is int and loaded[key] is float:
			state[key] = int(loaded[key])
	var voyage: Dictionary = state["voyage"]
	if not voyage.is_empty():
		voyage["remaining"] = int(voyage["remaining"])
		voyage["total"] = int(voyage["total"])
	_apply_language()
	reset_fishing()
	if not loaded.is_empty():
		var report := advance(now, true)
		var previous: Dictionary = state["offline_report"]
		for key: String in report:
			previous[key] = int(previous.get(key, 0)) + int(report[key])
		save_at(now)
	_last_save = now
	changed.emit()


func timestamp() -> int:
	return int(Time.get_unix_time_from_system())


func save_at(now: int) -> bool:
	if state.is_empty():
		return false
	var ok := store.save(state)
	if ok:
		_last_save = now
	return ok


func save_now() -> bool:
	var now := timestamp()
	advance(now)
	return save_at(now)


func _tick() -> void:
	var now := timestamp()
	var results := advance(now)
	if int(results.get("fish", 0)) > 0:
		announce("NOTICE_AUTO_FISH", [results["fish"]])
	if int(results.get("voyages", 0)) > 0:
		announce("NOTICE_ARRIVED", [tr(island()["name"])])
	if now >= _last_save + AUTOSAVE_SECONDS or now < _last_save:
		if not save_at(now):
			announce("ERROR_SAVE")
	changed.emit()


func advance(now: int, offline: bool = false) -> Dictionary:
	var previous := int(state["last_active"])
	var elapsed := clampi(now - previous, 0, OFFLINE_LIMIT)
	var results: Dictionary = {}
	if elapsed == 0:
		return results
	state["last_active"] = now
	var voyage: Dictionary = state["voyage"]
	if not voyage.is_empty() and (not offline or bool(state["auto_sail"])):
		var sailed := mini(elapsed, int(voyage["remaining"]))
		voyage["remaining"] = int(voyage["remaining"]) - sailed
		elapsed -= sailed
		if int(voyage["remaining"]) <= 0:
			state["island"] = str(voyage["target"])
			state["boat_position"] = 0.0
			state["voyage"] = {}
			results["voyages"] = 1
	if not bool(state["auto_fish"]) or not state["voyage"].is_empty():
		return results
	if not offline and fishing_stage != "ready":
		return results
	var interval := float(rod()["interval"])
	var fish_time := float(state["fish_time"]) + elapsed
	var attempts := int(fish_time / interval)
	state["fish_time"] = fmod(fish_time, interval)
	for index in range(mini(attempts, capacity() - inventory_count())):
		var catch_at := now - int(fish_time + (attempts - index - 1) * interval)
		if _award_fish(_choose_fish(catch_at, false)) != "":
			results["fish"] = int(results.get("fish", 0)) + 1
	return results


func dismiss_report() -> void:
	state["offline_report"] = {}
	_commit()


func island() -> Dictionary:
	return catalogue["islands"][state["island"]]


func rod() -> Dictionary:
	return catalogue["rods"][int(state["rod"])]


func capacity() -> int:
	return int(rod()["storage"])


func inventory_count() -> int:
	var total: int = 0
	for count: Variant in state["inventory"].values():
		total += int(count)
	return total


func buy_rod(level: int) -> bool:
	var rods: Array = catalogue["rods"]
	if level != int(state["rod"]) + 1 or level >= rods.size() or level < 1:
		return _reject("ERROR_ROD_ORDER")
	if not _take_coins(int(rods[level]["price"])):
		return false
	state["rod"] = level
	state["fish_time"] = 0.0
	announce("NOTICE_ROD", [tr(rods[level]["name"])])
	_commit()
	return true


func sell(item_id: String, quantity: int) -> bool:
	var entry := item(item_id)
	var held := int(state["inventory"].get(item_id, 0))
	if entry.is_empty() or quantity <= 0 or held < quantity:
		return _reject("ERROR_INVENTORY")
	if held == quantity:
		state["inventory"].erase(item_id)
	else:
		state["inventory"][item_id] = held - quantity
	var price := quantity * int(entry["price"])
	_gain_coins(price)
	announce("NOTICE_SOLD", [quantity, tr(entry["name"]), price])
	_commit()
	return true


func item(id: String) -> Dictionary:
	var fish: Dictionary = catalogue["fish"]
	if fish.has(id):
		return fish[id]
	return catalogue["items"].get(id, {})


func unlock_island(id: String) -> bool:
	var islands: Dictionary = catalogue["islands"]
	if not islands.has(id) or id in state["unlocked"]:
		return _reject("ERROR_ISLAND")
	var destination: Dictionary = islands[id]
	if not str(destination["requires"]) in state["delivered"]:
		return _reject("ERROR_ISLAND_MAIL")
	if int(state["rod"]) < int(destination["level"]):
		return _reject("ERROR_ISLAND_ROD")
	if not _take_coins(int(destination["price"])):
		return false
	state["unlocked"].append(id)
	announce("NOTICE_UNLOCK", [tr(destination["name"])])
	_commit()
	return true


func start_voyage(id: String) -> bool:
	if not id in state["unlocked"] or not state["voyage"].is_empty():
		return _reject("ERROR_ROUTE")
	if id == state["island"]:
		return _reject("ERROR_HERE")
	if fishing_stage != "ready":
		return _reject("ERROR_CAST_ACTIVE")
	advance(timestamp())
	var seconds := int(catalogue["islands"][id]["travel"])
	state["voyage"] = {"target": id, "remaining": seconds, "total": seconds}
	announce("NOTICE_SAIL", [tr(catalogue["islands"][id]["name"])])
	_commit()
	return true


func explore() -> bool:
	if not state["voyage"].is_empty():
		return _reject("ERROR_AT_SEA")
	var id: String = state["island"]
	var place := island()
	if id not in state["visited"]:
		state["visited"].append(id)
		state["postcards"].append(id)
		_gain_coins(int(catalogue["explore_reward"]))
		announce("NOTICE_POSTCARD", [tr(place["name"]), int(catalogue["explore_reward"])])
		_commit()
		return true
	var now := timestamp()
	var last := int(state["last_forage"].get(id, 0))
	if now - last < int(catalogue["forage_interval"]):
		return _reject("ERROR_FORAGE")
	var resource: String = place["resource"]
	if not _add_item(resource):
		return false
	state["last_forage"][id] = now
	announce("NOTICE_FORAGE", [tr(item(resource)["name"])])
	_commit()
	return true


func accept_mail(id: String) -> bool:
	var requests: Dictionary = catalogue["mail"]
	if not requests.has(id) or id in state["delivered"] or not state["mail"].is_empty():
		return _reject("ERROR_MAIL_ACCEPT")
	var request: Dictionary = requests[id]
	if not request["island"] in state["unlocked"]:
		return _reject("ERROR_ISLAND")
	if not str(request["requires"]).is_empty() and not request["requires"] in state["delivered"]:
		return _reject("ERROR_ISLAND_MAIL")
	state["mail"] = {"id": id}
	announce("NOTICE_MAIL_ACCEPT")
	_commit()
	return true


func deliver_mail() -> bool:
	var active: Dictionary = state["mail"]
	if active.is_empty() or not state["voyage"].is_empty():
		return _reject("ERROR_MAIL_DELIVER")
	var id: String = active["id"]
	var request: Dictionary = catalogue["mail"][id]
	var destination: String = request["island"]
	if destination != state["island"] or not destination in state["visited"]:
		return _reject("ERROR_MAIL_DELIVER")
	if id in state["delivered"]:
		return _reject("ERROR_MAIL_ACCEPT")
	state["mail"] = {}
	state["delivered"].append(id)
	var relationships: Dictionary = state["relationships"]
	relationships[destination] = int(relationships.get(destination, 0)) + 1
	var reward := int(request["reward"])
	_gain_coins(reward)
	state["friendship"] = int(state["friendship"]) + 5
	announce("NOTICE_DELIVERY", [reward])
	_commit()
	return true


func pet() -> bool:
	var now := timestamp()
	if now - int(state["last_pet"]) < 12:
		return _reject("ERROR_PET")
	state["last_pet"] = now
	state["friendship"] = int(state["friendship"]) + 1
	announce("NOTICE_PET")
	_commit()
	return true


func set_automation(key: String, active: bool) -> void:
	if key not in ["auto_fish", "auto_sail"]:
		return
	advance(timestamp())
	state[key] = active
	_commit()


func steer(direction: float, delta: float) -> void:
	if state["voyage"].is_empty() and fishing_stage == "ready":
		state["boat_position"] = clampf(float(state["boat_position"]) + direction * delta * 0.55, -1.0, 1.0)


func set_setting(key: String, value: Variant) -> void:
	var settings: Dictionary = state["settings"]
	if not settings.has(key):
		return
	settings[key] = value
	if key == "language":
		_apply_language()
	_commit()


func cast_action() -> void:
	match fishing_stage:
		"ready":
			if not state["voyage"].is_empty():
				announce("ERROR_AT_SEA")
				return
			if inventory_count() >= capacity():
				announce("ERROR_FULL")
				return
			fishing_time = random.randf_range(2.3, 4.8)
			_set_cast_stage("waiting")
		"waiting":
			reset_fishing()
			announce("NOTICE_RECAST")
		"bite":
			tension = 0.42
			reel_progress = 0.0
			_reel_time = 0.0
			fishing_time = 15.0 + int(state["rod"]) * 2.0
			_set_cast_stage("reeling")


func update_fishing(delta: float, held: bool) -> void:
	if fishing_stage == "ready":
		return
	fishing_time -= delta
	if fishing_time <= 0.0:
		match fishing_stage:
			"waiting":
				fishing_time = 2.3 + int(state["rod"]) * 0.18
				_set_cast_stage("bite")
			"bite", "reeling":
				fail_catch("NOTICE_ESCAPE")
		return
	if fishing_stage != "reeling":
		return
	_reel_time += delta
	fish_pull = 0.5 + 0.5 * sin(_reel_time * 2.4)
	var change := (0.27 + fish_pull * 0.13 - int(state["rod"]) * 0.025) if held else -0.43
	tension = clampf(tension + change * delta, 0.0, 1.0)
	if tension >= 1.0:
		fail_catch("NOTICE_LINE")
		return
	if tension >= 0.24 and tension <= 0.83 and held:
		reel_progress = minf(1.0, reel_progress + delta * (0.28 + int(state["rod"]) * 0.03))
	if reel_progress >= 1.0:
		var species := _award_fish(_choose_fish(timestamp(), true))
		reset_fishing()
		if not species.is_empty():
			announce("NOTICE_CATCH", [tr(item(species)["name"])])
			catch_made.emit(species)
			_commit()


func fail_catch(key: String) -> void:
	reset_fishing()
	announce(key)


func reset_fishing() -> void:
	tension = 0.0
	reel_progress = 0.0
	fishing_time = 0.0
	fish_pull = 0.0
	_set_cast_stage("ready")


func day_hour(now: int) -> float:
	if state["settings"]["time_mode"] == "local":
		var timezone := Time.get_time_zone_from_system()
		return fposmod((now + int(timezone["bias"]) * 60) / 3600.0, 24.0)
	return fposmod(now / 150.0, 24.0)


func weather(now: int) -> String:
	var place := str(state["island"])
	var period := int(now / 220.0) + absi(place.hash())
	match period % 9:
		0:
			return "rain"
		1, 5:
			return "fog"
		_:
			return "calm"


func announce(key: String, arguments: Array = []) -> void:
	announcement.emit(key, arguments)


func _choose_fish(now: int, manual: bool) -> String:
	var weights: Array[float] = []
	var species: Array = island()["fish"]
	var hour := day_hour(now)
	var sky := weather(now)
	var total := 0.0
	for id: String in species:
		var fish := item(id)
		var weight := float(fish["chance"])
		var depth := float(state["boat_position"])
		weight *= 1.0 + depth * (0.38 if float(fish["chance"]) >= 19.0 else -0.38)
		if fish["weather"] == sky:
			weight *= 1.55
		if fish["time"] == ("night" if hour < 6.0 or hour >= 19.0 else "day"):
			weight *= 1.35
		if float(fish["chance"]) < 15.0:
			weight *= 1.0 + int(state["rod"]) * 0.14 + (0.2 if manual else 0.0)
		total += weight
		weights.append(total)
	var roll := random.randf() * total
	for index in range(species.size()):
		if roll <= weights[index]:
			return species[index]
	return species.back()


func _award_fish(id: String) -> String:
	if not _add_item(id):
		return ""
	var species := item(id)
	var weight := snappedf(random.randf_range(float(species["min"]), float(species["max"])), 0.01)
	var previous: Dictionary = state["records"].get(id, {})
	state["records"][id] = {
		"count": int(previous.get("count", 0)) + 1,
		"best": maxf(weight, float(previous.get("best", 0.0)))
	}
	return id


func _add_item(id: String) -> bool:
	if item(id).is_empty():
		return _reject("ERROR_INVENTORY")
	if inventory_count() >= capacity():
		return _reject("ERROR_FULL")
	state["inventory"][id] = int(state["inventory"].get(id, 0)) + 1
	return true


func _take_coins(price: int) -> bool:
	if price < 0 or int(state["coins"]) < price:
		return _reject("ERROR_COINS")
	state["coins"] = int(state["coins"]) - price
	return true


func _gain_coins(amount: int) -> void:
	state["coins"] = int(state["coins"]) + maxi(0, amount)


func _set_cast_stage(stage: String) -> void:
	fishing_stage = stage
	cast_changed.emit(stage)


func _reject(key: String) -> bool:
	announce(key)
	return false


func _commit() -> void:
	if not save_at(timestamp()):
		announce("ERROR_SAVE")
	changed.emit()


func _load_languages() -> void:
	var messages: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://localization/messages.json"))
	for locale: String in ["en", "id"]:
		var translation := Translation.new()
		translation.locale = locale
		for key: String in messages:
			translation.add_message(key, messages[key][locale])
		TranslationServer.add_translation(translation)


func _apply_language() -> void:
	TranslationServer.set_locale(str(state["settings"]["language"]))
