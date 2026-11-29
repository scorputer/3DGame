extends Node
## Global decoupled event bus for creature physiology, social calls, and HUD notifications.

signal vitals_updated(creature_name: String, hp: float, hydration: float, stamina: float, ep: int)
signal desiccation_tick(creature_name: String, hydration: float, loss: float, on_land: bool)
signal social_call_emitted(creature_name: String, pos: Vector3, radius: float, power: float)
signal bio_flash_triggered(creature_name: String, pos: Vector3, radius: float)
signal world_toast(message: String)
