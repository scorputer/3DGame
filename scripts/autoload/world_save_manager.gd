extends Node
## Tracks the active world session and loaded EcologyRuleset.

var active_world_id: String = ""
var active_ruleset: EcologyRuleset = null


func _ready() -> void:
	if active_ruleset == null:
		active_ruleset = EcologyRuleset.new()


func create_world(world_name: String, ruleset_path: String) -> void:
	active_world_id = world_name
	if not ruleset_path.is_empty() and ResourceLoader.exists(ruleset_path):
		var loaded: Resource = load(ruleset_path)
		if loaded is EcologyRuleset:
			active_ruleset = loaded
			return
	active_ruleset = EcologyRuleset.new()
