extends RefCounted

const FighterArt = preload("res://scripts/fighter_art.gd")
const Survival = preload("res://scripts/survival.gd")
const FORMAT := "international-kumite-player"
const MAX_BYTES := 65536
const MAX_NAME := 20

var directory := "user://player-profiles"
var players: Dictionary = {}
var error_key := ""

func load_profiles() -> void:
	players.clear()
	if not DirAccess.dir_exists_absolute(directory):
		return
	for file in DirAccess.get_files_at(directory):
		if file.get_extension() != "json":
			continue
		var player := decode(read_backup(directory.path_join(file)))
		if not player.is_empty() and file == player.id + ".json":
			players[player.id] = player

func create_profile(display_name: String, records: Dictionary = {}) -> String:
	var name := display_name.strip_edges()
	if not valid_name(name):
		error_key = "PROFILE_BAD_NAME"
		return ""
	if name_taken(name):
		error_key = "PROFILE_DUPLICATE"
		return ""
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	var player := {"format": FORMAT, "version": 1, "id": id, "name": name, "style": "Japan", "records": records}
	return id if save(player) else ""

func name_taken(name: String) -> bool:
	for player in players.values():
		if name.nocasecmp_to(player.name) == 0:
			return true
	return false

static func valid_name(name: String) -> bool:
	if name.is_empty() or name.length() > MAX_NAME or name != name.strip_edges():
		return false
	for index in name.length():
		if name.unicode_at(index) < 32 or name.unicode_at(index) == 127:
			return false
	return true

static func read_backup(path: String) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_BYTES:
		return ""
	return file.get_as_text()

static func decode(contents: String) -> Dictionary:
	if contents.is_empty() or contents.to_utf8_buffer().size() > MAX_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(contents) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	if data.get("format") != FORMAT or data.get("version") != 1:
		return {}
	var id: Variant = data.get("id")
	if not id is String or id.length() != 32:
		return {}
	for character in id:
		if character not in "0123456789abcdef":
			return {}
	if not data.get("name") is String or not valid_name(data.name):
		return {}
	if not data.get("style") is String or not FighterArt.STYLES.has(data.style):
		return {}
	if not data.get("records") is Dictionary:
		return {}
	var records := {}
	for key in data.records:
		var value: Variant = data.records[key]
		if key not in Survival.KEYS or typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
			return {}
		if not is_finite(value) or value != floor(value) or value < 0 or value > 2147483647:
			return {}
		records[key] = int(value)
	return {"format": FORMAT, "version": 1, "id": id, "name": data.name, "style": data.style, "records": records}

func import_profile(contents: String) -> String:
	var player := decode(contents)
	if player.is_empty():
		error_key = "PROFILE_INVALID"
		return ""
	var id: String = player.id
	if players.has(id):
		var current := current_profile(id)
		if current.is_empty():
			return ""
		for key in current.records:
			player.records[key] = maxi(current.records[key], player.records.get(key, 0))
		player.name = current.name
		player.style = current.style
	elif name_taken(player.name):
		var original: String = player.name
		var number := 2
		while name_taken(player.name):
			var suffix := " (%d)" % number
			player.name = original.left(MAX_NAME - suffix.length()) + suffix
			number += 1
	return id if save(player) else ""

func export_profile(id: String) -> String:
	var player := current_profile(id)
	return "" if player.is_empty() else JSON.stringify(player, "\t")

func current_profile(id: String) -> Dictionary:
	if not players.has(id):
		return {}
	var player := decode(read_backup(directory.path_join(id + ".json")))
	if player.get("id") != id:
		error_key = "PROFILE_READ_ERROR"
		return {}
	return player

func set_style(id: String, country: String) -> bool:
	var player := current_profile(id)
	if player.is_empty() or not FighterArt.STYLES.has(country):
		return false
	player.style = country
	return save(player)

func set_record(id: String, key: String, frames: int) -> bool:
	var player := current_profile(id)
	if player.is_empty() or key not in Survival.KEYS or frames <= player.records.get(key, 0):
		return false
	player.records[key] = frames
	return save(player)

func save(player: Dictionary) -> bool:
	var path := directory.path_join(str(player.id) + ".json")
	if DirAccess.make_dir_recursive_absolute(directory) != OK or not write_json(path, JSON.stringify(player, "\t")):
		error_key = "PROFILE_WRITE_ERROR"
		return false
	players[player.id] = player
	error_key = ""
	return true

static func write_json(path: String, contents: String) -> bool:
	var temporary := path + "." + Crypto.new().generate_random_bytes(8).hex_encode() + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return false
	var written := file.store_string(contents)
	file.flush()
	var ok := written and file.get_error() == OK
	file.close()
	if ok and DirAccess.rename_absolute(temporary, path) == OK:
		return true
	DirAccess.remove_absolute(temporary)
	return false
