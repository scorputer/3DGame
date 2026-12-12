extends Control
## Minecraft-style World Selector, 3D Creature Lab Entry & P2P Listen-Server Lobby.

const PRESETS := [
	"res://resources/ecology/darwinian_crucible.tres",
	"res://resources/ecology/coevolutionary_web.tres",
	"res://resources/ecology/sanctuary_diversity.tres",
]

@onready var world_name_input: LineEdit = $CenterContainer/PanelContainer/VBox/WorldNameInput
@onready var preset_option: OptionButton = $CenterContainer/PanelContainer/VBox/PresetOption
@onready var ip_input: LineEdit = $CenterContainer/PanelContainer/VBox/JoinRow/IpInput
@onready var status_label: Label = $CenterContainer/PanelContainer/VBox/StatusLabel


@onready var reproduction: OptionButton = $CenterContainer/PanelContainer/VBox/Reproduction


func _ready() -> void:
	reproduction.add_item("New lineage · Find a mate")
	reproduction.add_item("New lineage · Bud alone (asexual)")
	reproduction.selected = int(DNAStorage.active_player_dna.budding)
	var habitat := $CenterContainer/PanelContainer/VBox/Habitat as OptionButton
	habitat.add_item("Early Ocean · drifting hatchling")
	habitat.add_item("Devonian Shore · amphibious sandbox")
	preset_option.add_item("Darwinian Crucible (Survival of the Fittest)")
	preset_option.add_item("Co-Evolutionary Web (Balanced)")
	preset_option.add_item("Sanctuary (Competition-Free Diversity)")
	preset_option.selected = 1
	var existing := WorldSaveManager.list_saved_worlds()
	var creatures := DNAStorage.list_saved_creatures()
	status_label.text = "Saved worlds: %d | Portable creatures: %d" % [existing.size(), creatures.size()]


func _on_sculpt_lab_pressed() -> void:
	WorldSaveManager.preview_habitat = "ocean" if $CenterContainer/PanelContainer/VBox/Habitat.selected == 0 else "shore"
	if WorldSaveManager.in_discovery() or (not WorldSaveManager.active_world_id.is_empty() and WorldSaveManager.active_world_meta.get("habitat", "shore") != WorldSaveManager.preview_habitat):
		WorldSaveManager.active_world_id = ""
		WorldSaveManager.active_world_meta = {}
		WorldSaveManager.active_ruleset = null
	get_tree().change_scene_to_file("res://scenes/creator/creature_sculpting_lab.tscn")


func _on_discovery_pressed() -> void:
	var world_name := world_name_input.text.strip_edges()
	if world_name.is_empty():
		world_name = "First Ocean" if $CenterContainer/PanelContainer/VBox/Habitat.selected == 0 else "Discovery Shore"
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer or multiplayer.multiplayer_peer is WebRTCMultiplayerPeer:
		NetworkManager.close_session()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	WorldSaveManager.create_world(world_name, PRESETS[preset_option.selected], 0, true, "ocean" if $CenterContainer/PanelContainer/VBox/Habitat.selected == 0 else "shore")
	var saved := WorldSaveManager.load_player_state("peer_1")
	if saved.get("dna") is Dictionary and not saved.dna.is_empty():
		DNAStorage.active_player_dna = CreatureDNA.from_dict(saved.dna)
	else:
		var first := DNAStorage.active_player_dna.duplicate(true) as CreatureDNA
		first.budding = reproduction.selected == 1
		first.lineage_id = ""
		DNAStorage.active_player_dna = first
	WorldSaveManager.register_lineage(DNAStorage.active_player_dna)
	if not saved.has("dna"):
		saved["dna"] = DNAStorage.active_player_dna.to_dict()
		WorldSaveManager.save_player_state("peer_1", saved)
	get_tree().change_scene_to_file("res://scenes/world/biome_world.tscn")


func _on_host_pressed() -> void:
	var w_name := world_name_input.text.strip_edges()
	if w_name.is_empty():
		w_name = "Genesis_World"
	var preset_path: String = PRESETS[preset_option.selected]
	WorldSaveManager.create_world(w_name, preset_path)
	var err := NetworkManager.host_lan_world()
	if err == OK:
		get_tree().change_scene_to_file("res://scenes/world/biome_world.tscn")
	else:
		status_label.text = "Failed to host LAN session: %s" % error_string(err)


func _on_join_pressed() -> void:
	var ip := ip_input.text.strip_edges()
	if ip.is_empty():
		ip = "127.0.0.1"
	var err := NetworkManager.join_lan_world(ip)
	if err == OK:
		get_tree().change_scene_to_file("res://scenes/world/biome_world.tscn")
	else:
		status_label.text = "Could not connect to %s" % ip


func _on_multiscale_timeline_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/simulation/multiscale_timeline.tscn")

func _on_habitat_sandbox_pressed() -> void:
	var result := get_tree().change_scene_to_file("res://scenes/simulation/habitat_sandbox.tscn")
	if result != OK:
		status_label.text = "Could not open the Habitat Sandbox."
