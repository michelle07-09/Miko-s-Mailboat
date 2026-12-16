extends Node

const TRACKS: Dictionary = {
	"music": "harbor_theme", "sea": "tide", "rain": "rain",
	"tap": "tap", "bite": "bite", "catch": "catch", "pet": "pet", "sail": "sail"
}

var players: Dictionary = {}
var companion: bool = false
var _weather: String = ""
var _closing: bool = false


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for key: String in TRACKS:
		var player := AudioStreamPlayer.new()
		var filename := "res://assets/audio/%s.wav" % TRACKS[key]
		var stream := load(filename) as AudioStreamWAV
		if stream == null:
			continue
		if key in ["music", "sea", "rain"]:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = stream.data.size() / (4 if stream.stereo else 2)
		player.stream = stream
		add_child(player)
		players[key] = player
	Game.changed.connect(refresh)
	refresh()


func play_effect(key: String) -> void:
	if _closing or not players.has(key) or (companion and Game.state["settings"]["silent"]):
		return
	var player: AudioStreamPlayer = players[key]
	player.play()


func refresh() -> void:
	if _closing or players.is_empty():
		return
	var preferences: Dictionary = Game.state["settings"]
	var silent := companion and bool(preferences["silent"])
	var master := float(preferences["master"]) if not silent else 0.0
	_weather = Game.weather(Game.timestamp())
	for key: String in players:
		var player: AudioStreamPlayer = players[key]
		var channel := "effects"
		match key:
			"music":
				channel = "music"
			"sea", "rain":
				channel = "ambient"
		var playing := (key != "rain" or _weather == "rain") and master > 0.0 and float(preferences[channel]) > 0.0
		player.volume_db = linear_to_db(maxf(0.0001, master * float(preferences[channel])))
		if channel != "effects":
			if playing and not player.playing:
				player.play()
			elif not playing and player.playing:
				player.stop()
		elif not playing and player.playing:
			player.stop()


func finish() -> void:
	_stop_streams()
	if not players.is_empty():
		# Let the native mixer retire the stopped playbacks before Godot exits.
		await get_tree().create_timer(0.12, true, false, true).timeout


func _exit_tree() -> void:
	_stop_streams()


func _stop_streams() -> void:
	if _closing:
		return
	_closing = true
	for player: AudioStreamPlayer in players.values():
		if is_instance_valid(player):
			player.stop()
			player.stream = null
