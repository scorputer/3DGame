extends Node
## Minecraft-style persistent local world save manager.
## Stores each world in user://worlds/<world_id>/ with clean JSON separation
## so any solo world can be hosted P2P or migrated to a dedicated server later.

const WORLDS_ROOT := "user://worlds"
const PADDLE_SWIM_SECONDS := 12.0

var preview_habitat := "ocean"
var active_world_id: String = ""
var active_world_meta: Dictionary = {}
var active_ruleset: EcologyRuleset = null


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(WORLDS_ROOT)


func list_saved_worlds() -> Array[Dictionary]:
	var worlds: Array[Dictionary] = []
	var dir := DirAccess.open(WORLDS_ROOT)
	if dir == null:
		return worlds
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if dir.current_is_dir() and not entry.begins_with("."):
			var meta_path := "%s/%s/world_meta.json" % [WORLDS_ROOT, entry]
			var meta := _read_json(meta_path)
			if not meta.is_empty():
				worlds.append(meta)
		entry = dir.get_next()
	dir.list_dir_end()
	return worlds


func create_world(world_name: String, preset_path: String, seed_val: int = 0, discovery := false, habitat := "shore") -> String:
	var clean_id := world_name.strip_edges().to_lower().replace(" ", "_")
	if discovery:
		# A separate namespace keeps a same-named Free Play save intact.
		clean_id = "discovery-" + clean_id.sha256_text()
		if load_world(clean_id):
			return clean_id
	if clean_id.is_empty():
		clean_id = "luca_world_%d" % Time.get_unix_time_from_system()
	var world_dir := "%s/%s" % [WORLDS_ROOT, clean_id]
	DirAccess.make_dir_recursive_absolute(world_dir + "/biomes")
	DirAccess.make_dir_recursive_absolute(world_dir + "/players")

	var ruleset := load(preset_path) as EcologyRuleset
	if ruleset == null:
		ruleset = load("res://resources/ecology/coevolutionary_web.tres") as EcologyRuleset

	var actual_seed := seed_val if seed_val != 0 else randi()
	var meta := {
		"discovery": discovery,
		"habitat": habitat,
		"world_id": clean_id,
		"world_name": world_name,
		"seed": actual_seed,
		"epoch": "Early_Ocean" if habitat == "ocean" else "Hadean_Devonian_Transition",
		"created_utc": Time.get_datetime_string_from_system(true),
		"last_saved_utc": Time.get_datetime_string_from_system(true),
		"atmosphere": {
			"o2_pct": 19.5,
			"co2_pct": 0.4,
			"temp_c": 27.0,
		},
		"ecology_preset_path": preset_path,
		"ecology_rules": ruleset.to_dict(),
	}

	_write_json(world_dir + "/world_meta.json", meta)
	_write_json(world_dir + "/species_registry.json", {"species": []})
	_write_json(world_dir + "/biomes/chunk_0_0.json", {
		"chunk": [0, 0],
		"nutrient_nodes": 24,
		"stromatolite_density": 0.75,
	})

	active_world_id = clean_id
	active_world_meta = meta
	active_ruleset = ruleset
	return clean_id


func in_ocean() -> bool:
	return active_world_meta.get("habitat", "shore") == "ocean"


func in_discovery() -> bool:
	return not active_world_id.is_empty() and active_world_meta.get("discovery", false)


func register_lineage(dna: CreatureDNA) -> void:
	if not active_world_id.is_empty() and dna != null and dna.lineage_id.is_empty():
		dna.lineage_id = dna.recompute_hash()


func shared_pigments(dna: CreatureDNA) -> Array:
	var result := []
	if dna == null:
		return result
	var ledger: Dictionary = active_world_meta.get("meetings", {})
	var met: Dictionary = ledger.get(dna.lineage_id, {})
	for color in met.values():
		if color is String and not color.is_empty() and color not in result:
			result.append(color)
	return result


func part_available(kind: String, dna: CreatureDNA) -> bool:
	if kind != "paddle_fin" or not in_discovery():
		return true
	var progress: Dictionary = active_world_meta.get("swim_seconds", {})
	return dna != null and float(progress.get(dna.lineage_id, 0.0)) >= PADDLE_SWIM_SECONDS


func record_powered_swim(seconds: float, dna: CreatureDNA) -> void:
	if not in_discovery() or dna == null or seconds <= 0.0:
		return
	register_lineage(dna)
	var progress: Dictionary = active_world_meta.get("swim_seconds", {})
	var before := float(progress.get(dna.lineage_id, 0.0))
	if before >= PADDLE_SWIM_SECONDS:
		return
	var after := minf(PADDLE_SWIM_SECONDS, before + seconds)
	progress[dna.lineage_id] = after
	active_world_meta["swim_seconds"] = progress
	if floori(before / 3.0) != floori(after / 3.0):
		_write_json("%s/%s/world_meta.json" % [WORLDS_ROOT, active_world_id], active_world_meta)
	if after >= PADDLE_SWIM_SECONDS:
		unlock_paddle(dna, "Swimming")


func unlock_paddle(dna: CreatureDNA, route: String) -> void:
	if not in_discovery() or dna == null:
		return
	register_lineage(dna)
	var sources: Dictionary = active_world_meta.get("fin_discoveries", {})
	if sources.has(dna.lineage_id):
		return
	var progress: Dictionary = active_world_meta.get("swim_seconds", {})
	progress[dna.lineage_id] = PADDLE_SWIM_SECONDS
	active_world_meta["swim_seconds"] = progress
	sources[dna.lineage_id] = route
	active_world_meta["fin_discoveries"] = sources
	_write_json("%s/%s/world_meta.json" % [WORLDS_ROOT, active_world_id], active_world_meta)
	GameEventBus.world_toast.emit("%s revealed a paddle fin in Movement." % route)


func load_world(world_id: String) -> bool:
	var meta_path := "%s/%s/world_meta.json" % [WORLDS_ROOT, world_id]
	var meta := _read_json(meta_path)
	if meta.is_empty():
		return false
	active_world_id = world_id
	active_world_meta = meta
	var preset_path: String = meta.get("ecology_preset_path", "res://resources/ecology/coevolutionary_web.tres")
	active_ruleset = load(preset_path) as EcologyRuleset
	return true


func save_player_state(peer_key: String, state_dict: Dictionary) -> bool:
	if active_world_id.is_empty():
		return false
	var p_path := "%s/%s/players/%s.json" % [WORLDS_ROOT, active_world_id, peer_key]
	if not _write_json(p_path, state_dict):
		return false
	active_world_meta["last_saved_utc"] = Time.get_datetime_string_from_system(true)
	_write_json("%s/%s/world_meta.json" % [WORLDS_ROOT, active_world_id], active_world_meta)
	return true


func load_player_state(peer_key: String) -> Dictionary:
	if active_world_id.is_empty():
		return {}
	return _read_json("%s/%s/players/%s.json" % [WORLDS_ROOT, active_world_id, peer_key])


func save_shore_animals(records: Dictionary) -> void:
	if not active_world_id.is_empty():
		_write_json("%s/%s/shore_animals.json" % [WORLDS_ROOT, active_world_id], records)


func load_shore_animals() -> Dictionary:
	if active_world_id.is_empty():
		return {}
	return _read_json("%s/%s/shore_animals.json" % [WORLDS_ROOT, active_world_id])


func _write_json(path: String, data: Dictionary) -> bool:
	var temporary := path + ".tmp"
	var f := FileAccess.open(temporary, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(temporary, path) == OK


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}
