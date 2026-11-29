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
