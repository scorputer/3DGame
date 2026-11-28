"""v0.2.0 Benthic trench resource gradients and metabolic survival coupling."""

from dataclasses import dataclass


@dataclass(frozen=True)
class BenthicSample:
    thermal_c: float
    nutrient_density: float
    ph_level: float


@dataclass
class OrganismTraits:
    thermoregulation: float = 0.2
    acid_membrane: float = 0.2
    filter_efficiency: float = 0.5


def evaluate_tick_physiology(
    sample: BenthicSample,
    traits: OrganismTraits,
    delta_sec: float,
) -> dict[str, float]:
    thermal_stress = max(0.0, (sample.thermal_c - 45.0) / 100.0)
    net_thermal_dmg = thermal_stress * (1.0 - 0.85 * traits.thermoregulation)

    acid_stress = max(0.0, (6.5 - sample.ph_level) * 1.5)
    net_acid_dmg = acid_stress * (1.0 - 0.85 * traits.acid_membrane)

    harvested = sample.nutrient_density * (0.4 + 0.6 * traits.filter_efficiency)
    energy_delta = (harvested * 4.5 - (1.2 + net_thermal_dmg * 6.0 + net_acid_dmg * 5.0)) * delta_sec
    ep_gain = max(0.0, harvested * 1.8 * delta_sec)

    return {
        "energy_delta": round(energy_delta, 4),
        "ep_gain": round(ep_gain, 4),
        "hazard_intensity": round(min(1.0, (net_thermal_dmg + net_acid_dmg) / 2.0), 3),
    }
