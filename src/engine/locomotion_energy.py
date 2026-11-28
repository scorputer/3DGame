"""v0.3.0 Muscular energy consumption, sprint burst thrust, and exhaustion solver."""

from dataclasses import dataclass


@dataclass
class LocomotionStats:
    muscle_mass_kg: float
    propulsion_limb_count: int
    total_mass_kg: float
    frontal_drag_coeff: float


@dataclass
class StaminaState:
    current_energy: float = 100.0
    max_energy: float = 100.0
    exhausted: bool = False


def step_locomotion_energy(
    stats: LocomotionStats,
    state: StaminaState,
    sprinting: bool,
    delta_sec: float,
) -> dict[str, float | bool]:
    base_thrust = 12.0 + stats.muscle_mass_kg * 3.4 + stats.propulsion_limb_count * 2.5
    can_sprint = sprinting and not state.exhausted and state.current_energy > 0.0

    if can_sprint:
        thrust = base_thrust * 1.85
        burn_rate = (6.5 + stats.total_mass_kg * 0.45) * (1.0 + stats.frontal_drag_coeff)
        state.current_energy = max(0.0, state.current_energy - burn_rate * delta_sec)
        if state.current_energy == 0.0:
            state.exhausted = True
    else:
        thrust = base_thrust * (0.65 if state.exhausted else 1.0)
        regen_rate = 9.0 + stats.muscle_mass_kg * 0.6
        state.current_energy = min(state.max_energy, state.current_energy + regen_rate * delta_sec)
        if state.exhausted and state.current_energy >= state.max_energy * 0.30:
            state.exhausted = False

    return {
        "thrust_n": round(thrust, 3),
        "current_energy": round(state.current_energy, 3),
        "exhausted": state.exhausted,
        "sprint_active": can_sprint,
    }
