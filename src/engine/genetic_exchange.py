"""v0.4.0-rc1 Anatomy-gated cross-species genetic exchange resolver."""

from dataclasses import dataclass
from enum import Enum


class ExchangeMode(str, Enum):
    SYMBIOSIS = "cooperative_symbiosis"
    PREDATORY = "predatory_extraction"
    CHIMERISM = "hybrid_chimerism"
    INCOMPATIBLE = "incompatible"


SYMBIOTIC_PARTS = {"filter_siphon", "cilia_conduit", "bioluminescent_node"}
PREDATORY_PARTS = {"mandible", "proboscis", "toxin_injector"}


@dataclass(frozen=True)
class SpeciesGenome:
    species_id: str
    equipped_parts: tuple[str, ...]
    unlocked_traits: tuple[str, ...]
    stamina_ratio: float


def classify_anatomy(parts: tuple[str, ...]) -> tuple[bool, bool]:
    part_set = set(parts)
    return bool(part_set & SYMBIOTIC_PARTS), bool(part_set & PREDATORY_PARTS)


def resolve_genetic_exchange(
    initiator: SpeciesGenome,
    target: SpeciesGenome,
    intent: str,
) -> dict[str, object]:
    init_sym, init_pred = classify_anatomy(initiator.equipped_parts)
    targ_sym, targ_pred = classify_anatomy(target.equipped_parts)

    if intent == "symbiosis" and init_sym and targ_sym:
        shared = [t for t in target.unlocked_traits if t not in initiator.unlocked_traits]
        return {
            "mode": ExchangeMode.SYMBIOSIS.value,
            "granted_to_initiator": shared[:1],
            "granted_to_target": [t for t in initiator.unlocked_traits if t not in target.unlocked_traits][:1],
            "ep_bonus": 15,
        }

    if intent == "symbiosis" and ((init_pred and targ_sym) or (init_sym and targ_pred)):
        return {
            "mode": ExchangeMode.CHIMERISM.value,
            "granted_to_initiator": ["chimeric_adaptor_gland"],
            "granted_to_target": ["chimeric_adaptor_gland"],
            "ep_bonus": 25,
        }

    if intent == "extract" and init_pred and target.stamina_ratio <= 0.35:
        harvestable = [t for t in target.unlocked_traits if t not in initiator.unlocked_traits]
        return {
            "mode": ExchangeMode.PREDATORY.value,
            "granted_to_initiator": harvestable[:1],
            "granted_to_target": [],
            "ep_bonus": 10,
        }

    return {
        "mode": ExchangeMode.INCOMPATIBLE.value,
        "granted_to_initiator": [],
        "granted_to_target": [],
        "ep_bonus": 0,
    }
