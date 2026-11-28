"""v0.4.0-rc2 Shared niche competitive dynamics, carrying capacity, and speciation."""

from dataclasses import dataclass


@dataclass(frozen=True)
class NicheOccupant:
    species_id: str
    population_count: int
    feeding_traits: frozenset[str]


def evaluate_niche_dynamics(
    occupants: list[NicheOccupant],
    carrying_capacity: int = 100,
) -> dict[str, dict[str, float]]:
    if not occupants:
        return {}

    total_pop = sum(o.population_count for o in occupants)
    crowding_ratio = total_pop / max(carrying_capacity, 1)
    results: dict[str, dict[str, float]] = {}

    for target in occupants:
        overlap_pressure = 0.0
        for other in occupants:
            if other.species_id == target.species_id:
                continue
            union = target.feeding_traits | other.feeding_traits
            jaccard = len(target.feeding_traits & other.feeding_traits) / max(len(union), 1)
            overlap_pressure += jaccard * (other.population_count / max(carrying_capacity, 1))

        yield_multiplier = max(0.25, round(1.0 - 0.45 * crowding_ratio - 0.55 * overlap_pressure, 3))
        speciation_ep_bonus = round(max(0.0, (1.0 - overlap_pressure) * 12.0), 2)

        results[target.species_id] = {
            "yield_multiplier": yield_multiplier,
            "speciation_ep_bonus": speciation_ep_bonus,
            "crowding_ratio": round(crowding_ratio, 3),
        }

    return results
