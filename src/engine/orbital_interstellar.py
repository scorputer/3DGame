"""v0.6.0 Orbital Launch, Multi-Body Gravity Slingshot, Dyson Energy & Interstellar Expansion."""

from dataclasses import dataclass
from enum import Enum
import math


class CosmicPhase(str, Enum):
    SUBORBITAL_ASCENT = "suborbital_ascent"
    LOW_PLANETARY_ORBIT = "low_planetary_orbit"
    SOLAR_SYSTEM_EXPANSION = "solar_system_expansion"
    INTERSTELLAR_EXODUS = "interstellar_exodus"


@dataclass(frozen=True)
class OrbitalCraftSpec:
    dry_mass_tons: float
    propellant_mass_tons: float
    specific_impulse_s: float
    radiation_shielding: float     # 0.0 - 1.0 (protects against cosmic rays & coronal ejections)
    biosphere_closed_loop: float   # 0.0 - 1.0 (multi-generation life support sustainability)


def compute_delta_v(spec: OrbitalCraftSpec, gravity_m_s2: float = 9.81) -> float:
    """Tsiolkovsky rocket equation delta-v in m/s."""
    if spec.dry_mass_tons <= 0 or spec.propellant_mass_tons < 0:
        return 0.0
    m0 = spec.dry_mass_tons + spec.propellant_mass_tons
    return round(spec.specific_impulse_s * gravity_m_s2 * math.log(m0 / spec.dry_mass_tons), 2)


def evaluate_orbital_progression(
    spec: OrbitalCraftSpec,
    escape_velocity_m_s: float = 11186.0,
    solar_flux_kw_m2: float = 1.36,
    star_systems_colonized: int = 0,
) -> dict[str, object]:
    """Evaluate launch capability, radiation survival, solar harvest, and interstellar phase."""
    dv = compute_delta_v(spec)
    orbit_velocity = escape_velocity_m_s / math.sqrt(2.0)

    # Radiation dose scales with solar proximity; mitigated by shielding
    net_rad_stress = max(0.0, (solar_flux_kw_m2 / 2.5) * (1.0 - 0.90 * spec.radiation_shielding))
    crew_viability = round(max(0.0, min(1.0, spec.biosphere_closed_loop * (1.0 - 0.5 * net_rad_stress))), 3)

    if dv < orbit_velocity:
        phase = CosmicPhase.SUBORBITAL_ASCENT
    elif dv < escape_velocity_m_s or crew_viability < 0.65:
        phase = CosmicPhase.LOW_PLANETARY_ORBIT
    elif star_systems_colonized == 0:
        phase = CosmicPhase.SOLAR_SYSTEM_EXPANSION
    else:
        phase = CosmicPhase.INTERSTELLAR_EXODUS

    dyson_output_mw = round(solar_flux_kw_m2 * 12.5 * (1.0 + 0.4 * star_systems_colonized), 2)

    return {
        "delta_v_m_s": dv,
        "orbital_velocity_m_s": round(orbit_velocity, 2),
        "crew_viability": crew_viability,
        "cosmic_phase": phase.value,
        "dyson_output_mw": dyson_output_mw,
        "interstellar_capable": dv >= escape_velocity_m_s and crew_viability >= 0.75,
    }
