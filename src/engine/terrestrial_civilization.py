"""v0.5.0 Terrestrial transition, atmospheric respiration, gravity gait, and tribal progression."""

from dataclasses import dataclass
from enum import Enum


class CivilizationTier(str, Enum):
    BENTHIC_AQUATIC = "benthic_aquatic"
    LITTORAL_AMPHIBIOUS = "littoral_amphibious"
    TERRESTRIAL_NOMAD = "terrestrial_nomad"
    TRIBAL_SETTLEMENT = "tribal_settlement"
    COSMIC_ASCENDANT = "cosmic_ascendant"


@dataclass(frozen=True)
class TerrestrialAnatomy:
    gill_capacity: float        # 0.0 - 1.0
    lung_alveoli_ratio: float   # 0.0 - 1.0
    limb_load_bearing: float    # 0.0 - 1.0 (ossified skeletal strength)
    neural_complexity: float    # 0.0 - 1.0 (tool & social cognition)


def evaluate_terrestrial_transition(
    anatomy: TerrestrialAnatomy,
    is_on_land: bool,
    atmospheric_o2_pct: float = 21.0,
    weather_storm_intensity: float = 0.0,
) -> dict[str, object]:
    """Compute respiration efficiency, land gravity speed factor, and storm exposure."""
    if is_on_land:
        o2_factor = min(1.2, atmospheric_o2_pct / 21.0)
        respiration_eff = round(min(1.0, anatomy.lung_alveoli_ratio * o2_factor), 3)
        # Without ossified limbs, full 1G terrestrial gravity slows movement dramatically
        gravity_speed_mult = round(max(0.20, 0.25 + 0.75 * anatomy.limb_load_bearing), 3)
    else:
        respiration_eff = round(min(1.0, max(anatomy.gill_capacity, anatomy.lung_alveoli_ratio * 0.75)), 3)
        gravity_speed_mult = 1.0

    suffocation_drain = round(max(0.0, (0.60 - respiration_eff) * 14.0), 3)
    storm_exposure = round(weather_storm_intensity * (1.0 - 0.5 * anatomy.limb_load_bearing), 3)

    return {
        "respiration_efficiency": respiration_eff,
        "gravity_speed_multiplier": gravity_speed_mult,
        "suffocation_drain_per_sec": suffocation_drain,
        "storm_exposure": storm_exposure,
        "land_viable": is_on_land and respiration_eff >= 0.60 and anatomy.limb_load_bearing >= 0.45,
    }


def compute_civilization_stage(
    anatomy: TerrestrialAnatomy,
    allied_species_count: int,
    crafted_tools_count: int,
    ep_invested: int,
) -> dict[str, object]:
    """Advance organism from littoral amphibious life to tribal and cosmic civilization."""
    social_score = (
        anatomy.neural_complexity * 40.0
        + allied_species_count * 10.0
        + crafted_tools_count * 8.0
        + (ep_invested / 25.0)
    )

    if anatomy.lung_alveoli_ratio < 0.35:
        tier = CivilizationTier.BENTHIC_AQUATIC
    elif anatomy.limb_load_bearing < 0.45 or social_score < 35.0:
        tier = CivilizationTier.LITTORAL_AMPHIBIOUS
    elif social_score < 65.0:
        tier = CivilizationTier.TERRESTRIAL_NOMAD
    elif social_score < 110.0:
        tier = CivilizationTier.TRIBAL_SETTLEMENT
    else:
        tier = CivilizationTier.COSMIC_ASCENDANT

    return {
        "tier": tier.value,
        "civilization_index": round(social_score, 2),
        "cosmic_launch_ready": tier == CivilizationTier.COSMIC_ASCENDANT,
    }
