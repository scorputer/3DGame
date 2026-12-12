extends Node
## Central typed signal hub decoupling all 6 parallel game-experience modules.
## Also registers core InputMap bindings programmatically so project.godot stays minimal.

signal creature_fed(actor_id: String, ep_gained: int, world_pos: Vector3)
signal food_eaten(eater: Node3D, food: String)
signal social_call_emitted(actor_id: String, world_pos: Vector3, radius: float, social_power: float)
signal bio_flash_triggered(actor_id: String, world_pos: Vector3, radius: float)
signal geyser_launched(actor_id: String, world_pos: Vector3, impulse: Vector3)
signal desiccation_tick(actor_id: String, hydration: float, drain_rate: float, on_land: bool)
signal vitals_updated(actor_id: String, hp: float, hydration: float, atp: float, ep: int)
signal species_encountered(actor_id: String, other_species: String, attitude: String)
signal offspring_arrived
signal predator_bumped
signal close_encounter(actor_id: String, ep: int, pigment: String)
signal biome_loaded(profile: Resource)
signal world_toast(message: String)


func _ready() -> void:
	_ensure_input_actions()


func _ensure_input_actions() -> void:
	var bindings := {
		"move_forward": KEY_W,
		"move_back": KEY_S,
		"move_left": KEY_A,
		"move_right": KEY_D,
		"sprint": KEY_SPACE,
		"social_call": KEY_C,
		"bio_flash": KEY_F,
		"feed": KEY_E,
		"swim_up": KEY_R,
		"swim_down": KEY_V,
	}
	for action_name in bindings.keys():
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		var key_code: Key = bindings[action_name]
		var already_bound := false
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventKey and ev.physical_keycode == key_code:
				already_bound = true
				break
		if not already_bound:
			var ev := InputEventKey.new()
			ev.physical_keycode = key_code
			InputMap.action_add_event(action_name, ev)
