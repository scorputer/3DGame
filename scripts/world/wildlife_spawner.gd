extends Node3D
class_name WildlifeSpawner
## Spawns a balanced Devonian ecosystem of procedural AI wildlife (grazers, schoolers, predators).

var _agents: Array[NPCWildlifeAgent] = []


func spawn_devonian_ecosystem() -> void:
	for old_agent in _agents:
		if is_instance_valid(old_agent):
			old_agent.queue_free()
	_agents.clear()

	var specs: Array[Dictionary] = [
		{"name": "Trilo-Grazer", "role": "grazer", "skin": "chitin", "pos": Vector3(-5.0, 0.1, 4.0), "segs": 6, "girth": 1.15},
		{"name": "Mud-Forager", "role": "grazer", "skin": "mucous", "pos": Vector3(6.5, 1.4, -12.0), "segs": 5, "girth": 1.05},
		{"name": "Azure Dart", "role": "schooler", "skin": "biolum", "pos": Vector3(4.5, 0.0, 7.5), "segs": 7, "girth": 0.78},
		{"name": "Reef Glider", "role": "schooler", "skin": "scales", "pos": Vector3(-6.5, 0.0, 9.0), "segs": 7, "girth": 0.82},
		{"name": "Dunkleo-Stalker", "role": "predator", "skin": "scales", "pos": Vector3(0.0, 2.6, -20.0), "segs": 8, "girth": 1.35},
	]

	for i in range(specs.size()):
		var sp: Dictionary = specs[i]
		var dna := _build_preset_dna(
			str(sp.get("name", "Specimen")),
			str(sp.get("role", "grazer")),
			str(sp.get("skin", "scales")),
			int(sp.get("segs", 6)),
			float(sp.get("girth", 1.0))
		)
		var agent := NPCWildlifeAgent.new()
		agent.name = "Wildlife_%d_%s" % [i, str(sp.get("role", "npc"))]
		add_child(agent)
		agent.setup_species(dna, str(sp.get("role", "grazer")), sp.get("pos", Vector3.ZERO) as Vector3)
		_agents.append(agent)


func get_wildlife_agents() -> Array[NPCWildlifeAgent]:
	return _agents


func _build_preset_dna(sp_name: String, role: String, skin: String, segs: int, girth: float) -> CreatureDNA:
	var dna := CreatureDNA.create_default()
	dna.species_name = sp_name
	dna.spine_segment_count = segs
	dna.body_girth_scale = girth
	dna.apply_skin_defaults(skin)
	dna.parts = [
		{"part_id": "eye", "bone_name": "spine_0", "side": 1, "offset": [0.12, 0.10, 0.0], "rot_deg": [0, 0, 0], "scale": 0.9},
		{"part_id": "eye", "bone_name": "spine_0", "side": -1, "offset": [-0.12, 0.10, 0.0], "rot_deg": [0, 0, 0], "scale": 0.9},
	]
	if role == "schooler":
		dna.parts.append({"part_id": "fin", "bone_name": "spine_2", "side": 1, "offset": [0.15, 0.0, 0.0], "rot_deg": [0, 0, 0], "scale": 1.1})
		dna.parts.append({"part_id": "fin", "bone_name": "spine_2", "side": -1, "offset": [-0.15, 0.0, 0.0], "rot_deg": [0, 0, 0], "scale": 1.1})
	elif role == "predator":
		dna.parts.append({"part_id": "mandible", "bone_name": "spine_0", "side": 1, "offset": [0.0, -0.05, 0.1], "rot_deg": [0, 0, 0], "scale": 1.25})
		dna.parts.append({"part_id": "plate", "bone_name": "spine_2", "side": 1, "offset": [0.0, 0.15, 0.0], "rot_deg": [0, 0, 0], "scale": 1.1})
		dna.parts.append({"part_id": "limb", "bone_name": "spine_3", "side": 1, "offset": [0.15, -0.1, 0.0], "rot_deg": [0, 0, 0], "scale": 1.0})
		dna.parts.append({"part_id": "limb", "bone_name": "spine_3", "side": -1, "offset": [-0.15, -0.1, 0.0], "rot_deg": [0, 0, 0], "scale": 1.0})
	else:
		dna.parts.append({"part_id": "limb", "bone_name": "spine_2", "side": 1, "offset": [0.12, -0.1, 0.0], "rot_deg": [0, 0, 0], "scale": 0.9})
		dna.parts.append({"part_id": "limb", "bone_name": "spine_2", "side": -1, "offset": [-0.12, -0.1, 0.0], "rot_deg": [0, 0, 0], "scale": 0.9})
	return dna
