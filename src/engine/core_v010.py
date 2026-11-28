"""v0.1.0 Baseline: Cosmic initialization, RNA strand assembly, and EP allocation."""

from dataclasses import dataclass

COMPLEMENTARY_BASES = {"A": "U", "U": "A", "G": "C", "C": "G"}


def initialize_cosmos(seed: int) -> dict[str, object]:
    return {
        "seed": seed,
        "epoch": "Hadean_Hydrothermal",
        "vents_spawned": max(3, (seed % 7) + 3),
        "ambient_temp_c": 42.0,
    }


def validate_rna_strand(template: str, candidate: str) -> bool:
    if len(template) != len(candidate) or not template:
        return False
    return all(COMPLEMENTARY_BASES.get(t) == c for t, c in zip(template, candidate))


@dataclass
class EvolutionWallet:
    points: int = 50
    unlocked_parts: list[str] = None

    def __post_init__(self) -> None:
        if self.unlocked_parts is None:
            self.unlocked_parts = []

    def unlock_part(self, part_name: str, cost: int) -> bool:
        if cost < 0 or self.points < cost or part_name in self.unlocked_parts:
            return False
        self.points -= cost
        self.unlocked_parts.append(part_name)
        return True
