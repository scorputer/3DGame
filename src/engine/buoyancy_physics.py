"""v0.3.0-rc2 Dynamic Center-of-Mass, Archimedes buoyancy, and hydrodynamic drag solver."""

from dataclasses import dataclass


@dataclass(frozen=True)
class AnatomicalPart:
    part_id: str
    x: float
    y: float
    z: float
    mass_kg: float
    volume_l: float
    drag_cross_section: float


@dataclass(frozen=True)
class HydrostaticProfile:
    total_mass_kg: float
    total_volume_l: float
    com: tuple[float, float, float]
    center_of_buoyancy: tuple[float, float, float]
    net_buoyant_force_n: float
    frontal_drag_coeff: float
    pitch_righting_arm_m: float


def compute_hydrostatic_profile(
    parts: list[AnatomicalPart],
    fluid_density_kg_l: float = 1.035,
    gravity_m_s2: float = 9.81,
) -> HydrostaticProfile:
    if not parts:
        return HydrostaticProfile(0.0, 0.0, (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), 0.0, 0.1, 0.0)

    total_mass = sum(p.mass_kg for p in parts)
    total_volume = sum(p.volume_l for p in parts)
    safe_mass = max(total_mass, 1e-5)
    safe_vol = max(total_volume, 1e-5)

    com = (
        sum(p.x * p.mass_kg for p in parts) / safe_mass,
        sum(p.y * p.mass_kg for p in parts) / safe_mass,
        sum(p.z * p.mass_kg for p in parts) / safe_mass,
    )
    cob = (
        sum(p.x * p.volume_l for p in parts) / safe_vol,
        sum(p.y * p.volume_l for p in parts) / safe_vol,
        sum(p.z * p.volume_l for p in parts) / safe_vol,
    )

    displaced_mass = total_volume * fluid_density_kg_l
    net_buoyancy = (displaced_mass - total_mass) * gravity_m_s2

    raw_area = sum(p.drag_cross_section for p in parts)
    frontal_drag = round(max(0.05, raw_area / (1.0 + 0.15 * len(parts))), 4)
    pitch_righting_arm = round(cob[1] - com[1], 4)

    return HydrostaticProfile(
        total_mass_kg=round(total_mass, 4),
        total_volume_l=round(total_volume, 4),
        com=(round(com[0], 4), round(com[1], 4), round(com[2], 4)),
        center_of_buoyancy=(round(cob[0], 4), round(cob[1], 4), round(cob[2], 4)),
        net_buoyant_force_n=round(net_buoyancy, 4),
        frontal_drag_coeff=frontal_drag,
        pitch_righting_arm_m=pitch_righting_arm,
    )
