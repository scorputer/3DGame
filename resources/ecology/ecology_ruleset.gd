class_name EcologyRuleset
extends Resource
## Defines the biological and ecological pressure profile for a saved LUCA world.
## Spans the full "What If" spectrum from Darwinian Crucible to Competition-Free Sanctuary.

enum Mode {
	DARWINIAN_CRUCIBLE,
	COEVOLUTIONARY_WEB,
	SANCTUARY_DIVERSITY,
}

@export var preset_id: String = "coevolutionary_web"
@export var display_name: String = "Co-Evolutionary Web"
@export var mode: Mode = Mode.COEVOLUTIONARY_WEB
@export_multiline var description: String = ""

@export_group("Survival & Scarcity")
@export_range(0.2, 3.0) var nutrient_abundance: float = 1.0
@export_range(0.0, 2.0) var metabolic_drain_mult: float = 1.0
@export_range(0.0, 2.0) var desiccation_rate_mult: float = 1.0
@export var lethal_starvation: bool = true

@export_group("Interaction & Diversity")
@export var allow_predatory_extraction: bool = true
@export var allow_cooperative_symbiosis: bool = true
@export_range(0.5, 3.0) var speciation_ep_bonus_mult: float = 1.0
@export var zero_punishment_sandbox: bool = false


func to_dict() -> Dictionary:
	return {
		"preset_id": preset_id,
		"display_name": display_name,
		"mode": mode,
		"nutrient_abundance": nutrient_abundance,
		"metabolic_drain_mult": metabolic_drain_mult,
		"desiccation_rate_mult": desiccation_rate_mult,
		"lethal_starvation": lethal_starvation,
		"allow_predatory_extraction": allow_predatory_extraction,
		"allow_cooperative_symbiosis": allow_cooperative_symbiosis,
		"speciation_ep_bonus_mult": speciation_ep_bonus_mult,
		"zero_punishment_sandbox": zero_punishment_sandbox,
	}
