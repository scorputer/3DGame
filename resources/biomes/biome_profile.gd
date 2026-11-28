class_name BiomeProfile
extends Resource
## Shared Biome specification consumed by Biome Creator, Chief Scientist, Interactions, and Audio.

@export var biome_id: String = "devonian_tidal_shore"
@export var display_name: String = "Devonian Tidal Shoreline"
@export var epoch_label: String = "Devonian (385 MYA)"
@export var water_level_y: float = 0.25
@export var gravity_m_s2: float = 9.81

@export_group("Atmospheric & Water Chemistry")
@export var o2_pct: float = 19.5
@export var co2_pct: float = 0.4
@export var temperature_c: float = 27.0
@export var atp_recovery_mult: float = 1.05

@export_group("Ecology Spawn Tables")
@export var cooksonia_flora_count: int = 120
@export var stromatolite_dome_count: int = 24
@export var nutrient_spore_count: int = 20
@export var geyser_count: int = 3
@export var ai_creature_count: int = 6
