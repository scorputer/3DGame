extends Control
## LUCA: Genesis to Cosmos — Main Lobby Entry Screen.


func _on_open_creator_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/creator/creature_sculpting_lab.tscn")


func _on_enter_world_pressed() -> void:
	if WorldSaveManager.active_world_id.is_empty():
		WorldSaveManager.create_world("Devonian_Sanctuary", "res://resources/ecology/sanctuary_diversity.tres")
	get_tree().change_scene_to_file("res://scenes/world/biome_world.tscn")
