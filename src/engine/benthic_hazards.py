"""v0.2.0 Dynamic benthic environmental hazard state machine."""

from dataclasses import dataclass
from enum import Enum


class HazardPhase(str, Enum):
    DORMANT = "dormant"
    TELEGRAPHING = "telegraphing"
    ERUPTING = "erupting"
    COOLDOWN = "cooldown"


@dataclass
class BenthicHazard:
    hazard_type: str  # hydrothermal_plume, tidal_surge, volcanic_vent
    cycle_timer: float = 0.0
    telegraph_duration: float = 2.5
    erupt_duration: float = 3.0
    cooldown_duration: float = 4.5

    @property
    def phase(self) -> HazardPhase:
        t = self.cycle_timer % (self.telegraph_duration + self.erupt_duration + self.cooldown_duration)
        if t < self.telegraph_duration:
            return HazardPhase.TELEGRAPHING
        if t < self.telegraph_duration + self.erupt_duration:
            return HazardPhase.ERUPTING
        return HazardPhase.COOLDOWN

    def step(self, dt: float) -> dict[str, object]:
        self.cycle_timer += dt
        current = self.phase
        return {
            "phase": current.value,
            "telegraph_active": current == HazardPhase.TELEGRAPHING,
            "damage_multiplier": 1.0 if current == HazardPhase.ERUPTING else 0.0,
            "surge_vector": (3.5, 0.4, 0.0) if (self.hazard_type == "tidal_surge" and current == HazardPhase.ERUPTING) else (0.0, 0.0, 0.0),
        }
