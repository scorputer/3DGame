extends Node
## Manages active player CreatureDNA, portable .luca.json saves, and PNG creature card exports.

var active_player_dna: CreatureDNA = null


func _ready() -> void:
	if active_player_dna == null:
		active_player_dna = CreatureDNA.create_default()


func save_dna_json(dna: CreatureDNA) -> String:
	if dna == null:
		return ""
	var dir_path := "user://creatures"
	DirAccess.make_dir_recursive_absolute(dir_path)
	var safe_name := dna.species_name.strip_edges().to_lower().replace(" ", "_")
	if safe_name.is_empty():
		safe_name = "specimen"
	var file_path := "%s/%s_%s.luca.json" % [dir_path, safe_name, dna.genome_hash.substr(0, 8)]
	var f := FileAccess.open(file_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(dna.to_dict(), "	"))
		f.close()
	return file_path


func export_png_creature_card(dna: CreatureDNA, img: Image) -> String:
	if dna == null or img == null:
		return ""
	var dir_path := "user://creature_cards"
	DirAccess.make_dir_recursive_absolute(dir_path)
	var safe_name := dna.species_name.strip_edges().to_lower().replace(" ", "_")
	if safe_name.is_empty():
		safe_name = "specimen"
	var file_path := "%s/%s_%s.png" % [dir_path, safe_name, dna.genome_hash.substr(0, 8)]
	img.save_png(file_path)
	return file_path


func list_saved_creatures() -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var dir_path := "user://creatures"
	if not DirAccess.dir_exists_absolute(dir_path):
		return results
	var da := DirAccess.open(dir_path)
	if da == null:
		return results
	da.list_dir_begin()
	var fname: String = da.get_next()
	while not fname.is_empty():
		if not da.current_is_dir() and fname.ends_with(".luca.json"):
			var full_path := "%s/%s" % [dir_path, fname]
			var label := fname.replace(".luca.json", "")
			results.append({"name": label, "path": full_path})
		fname = da.get_next()
	da.list_dir_end()
	results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("name", "")) < str(b.get("name", "")))
	return results


func load_dna_json(file_path: String) -> CreatureDNA:
	if file_path.is_empty() or not FileAccess.file_exists(file_path):
		return null
	var f := FileAccess.open(file_path, FileAccess.READ)
	if f == null:
		return null
	var raw_text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return null
	var d: Dictionary = parsed as Dictionary
	return CreatureDNA.from_dict(d)
