extends Node
## Portable CreatureDNA storage manager.
## Supports .luca.json files in user://creatures/, Base64 share codes, and
## Spore-style PNG Creature Cards (embedding a CRC32-verified LUCA_DNA tEXt chunk).

const CREATURES_ROOT := "user://creatures"
const PNG_CHUNK_KEYWORD := "LUCA_DNA"

var opening_offspring := false
var active_player_dna: CreatureDNA = null
var _crc_table: PackedInt64Array = PackedInt64Array()


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(CREATURES_ROOT)
	_build_crc32_table()
	active_player_dna = CreatureDNA.create_default()


func save_dna_json(dna: CreatureDNA) -> String:
	dna.recompute_hash()
	var slug := _slugify(dna.species_name)
	var short_hash := dna.genome_hash.substr(0, 8)
	var path := "%s/%s_%s.luca.json" % [CREATURES_ROOT, slug, short_hash]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(dna.to_dict(), "	"))
	f.close()
	return path


func load_dna_json(path: String) -> CreatureDNA:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return CreatureDNA.from_dict(parsed)


func list_saved_creatures() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	var dir := DirAccess.open(CREATURES_ROOT)
	if dir == null:
		return items
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not dir.current_is_dir() and entry.ends_with(".luca.json"):
			var full := "%s/%s" % [CREATURES_ROOT, entry]
			var dna := load_dna_json(full)
			if dna:
				items.append({"path": full, "name": dna.species_name, "hash": dna.genome_hash.substr(0, 8)})
		entry = dir.get_next()
	dir.list_dir_end()
	return items


func export_png_creature_card(dna: CreatureDNA, portrait_image: Image) -> String:
	## Embeds the CreatureDNA Base64 payload inside a standard PNG tEXt chunk
	## right before the IEND chunk so any player can drag-and-drop the PNG to import.
	if portrait_image == null:
		return ""
	dna.recompute_hash()
	var png_bytes := portrait_image.save_png_to_buffer()
	if png_bytes.size() < 24:
		return ""
	var payload := dna.to_base64_code()
	var injected := _inject_png_text_chunk(png_bytes, PNG_CHUNK_KEYWORD, payload)
	var slug := _slugify(dna.species_name)
	var short_hash := dna.genome_hash.substr(0, 8)
	var path := "%s/%s_%s_card.png" % [CREATURES_ROOT, slug, short_hash]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(injected)
	f.close()
	return path


func import_png_creature_card(png_path: String) -> CreatureDNA:
	if not FileAccess.file_exists(png_path):
		return null
	var bytes := FileAccess.get_file_as_bytes(png_path)
	var code := _extract_png_text_chunk(bytes, PNG_CHUNK_KEYWORD)
	if code.is_empty():
		return null
	return CreatureDNA.from_base64_code(code)


func _inject_png_text_chunk(png_bytes: PackedByteArray, keyword: String, value: String) -> PackedByteArray:
	# Find IEND chunk (last 12 bytes of a valid PNG)
	var iend_pos := png_bytes.size() - 12
	var before_iend := png_bytes.slice(0, iend_pos)
	var iend_chunk := png_bytes.slice(iend_pos, png_bytes.size())

	var data := PackedByteArray()
	data.append_array(keyword.to_ascii_buffer())
	data.append(0) # Null separator per PNG tEXt spec
	data.append_array(value.to_utf8_buffer())

	var chunk_type := "tEXt".to_ascii_buffer()
	var crc_input := PackedByteArray()
	crc_input.append_array(chunk_type)
	crc_input.append_array(data)
	var crc := _crc32(crc_input)

	var out := PackedByteArray()
	out.append_array(before_iend)
	out.append_array(_u32_be(data.size()))
	out.append_array(chunk_type)
	out.append_array(data)
	out.append_array(_u32_be(crc))
	out.append_array(iend_chunk)
	return out


func _extract_png_text_chunk(png_bytes: PackedByteArray, keyword: String) -> String:
	if png_bytes.size() < 24:
		return ""
	var pos := 8 # Skip 8-byte PNG signature
	while pos + 12 <= png_bytes.size():
		var length := (png_bytes[pos] << 24) | (png_bytes[pos + 1] << 16) | (png_bytes[pos + 2] << 8) | png_bytes[pos + 3]
		var ctype := png_bytes.slice(pos + 4, pos + 8).get_string_from_ascii()
		var data_start := pos + 8
		var data_end := data_start + length
		if data_end > png_bytes.size():
			break
		if ctype == "tEXt":
			var data := png_bytes.slice(data_start, data_end)
			var sep := data.find(0)
			if sep > 0:
				var k := data.slice(0, sep).get_string_from_ascii()
				if k == keyword:
					return data.slice(sep + 1, data.size()).get_string_from_utf8()
		pos = data_end + 4 # Skip CRC
	return ""


func _u32_be(val: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(4)
	b[0] = (val >> 24) & 0xFF
	b[1] = (val >> 16) & 0xFF
	b[2] = (val >> 8) & 0xFF
	b[3] = val & 0xFF
	return b


func _build_crc32_table() -> void:
	_crc_table.resize(256)
	for n in range(256):
		var c := n
		for _k in range(8):
			if (c & 1) != 0:
				c = 0xEDB88320 ^ (c >> 1)
			else:
				c = c >> 1
		_crc_table[n] = c


func _crc32(buf: PackedByteArray) -> int:
	var c := 0xFFFFFFFF
	for byte_val in buf:
		c = _crc_table[(c ^ byte_val) & 0xFF] ^ (c >> 8)
	return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF


func _slugify(text: String) -> String:
	var s := text.strip_edges().to_lower().replace(" ", "_")
	return s if not s.is_empty() else "organism"
