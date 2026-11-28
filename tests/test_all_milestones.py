from src.engine.biome_gradients import BenthicSample, OrganismTraits, evaluate_tick_physiology
from src.engine.benthic_hazards import BenthicHazard, HazardPhase
from src.engine.ik_solver import JointNode, solve_fabrik_chain
from src.engine.buoyancy_physics import AnatomicalPart, compute_hydrostatic_profile
from src.engine.locomotion_energy import LocomotionStats, StaminaState, step_locomotion_energy
from src.engine.genetic_exchange import ExchangeMode, SpeciesGenome, resolve_genetic_exchange
from src.engine.niche_competition import NicheOccupant, evaluate_niche_dynamics
from src.engine.terrestrial_civilization import (
    CivilizationTier,
    TerrestrialAnatomy,
    compute_civilization_stage,
    evaluate_terrestrial_transition,
)
from src.network.coevolution_sync import CoEvolutionSessionBroker


def test_v020_gradients_and_hazards():
    sample = BenthicSample(thermal_c=145.0, nutrient_density=0.9, ph_level=5.2)
    unadapted = evaluate_tick_physiology(sample, OrganismTraits(0.1, 0.1, 0.4), 1.0)
    adapted = evaluate_tick_physiology(sample, OrganismTraits(0.95, 0.95, 0.9), 1.0)
    assert adapted["energy_delta"] > unadapted["energy_delta"]
    assert adapted["ep_gain"] > 0

    hazard = BenthicHazard(hazard_type="tidal_surge")
    t1 = hazard.step(1.0)
    assert t1["phase"] == HazardPhase.TELEGRAPHING.value
    t2 = hazard.step(2.0)
    assert t2["phase"] == HazardPhase.ERUPTING.value
    assert t2["surge_vector"][0] > 0


def test_v030_ik_buoyancy_and_locomotion():
    joints = [
        JointNode(0.0, 0.0, 0.0, 1.0),
        JointNode(0.0, -1.0, 0.0, 1.0),
        JointNode(0.0, -2.0, 0.0, 1.0),
    ]
    solved = solve_fabrik_chain(joints, (1.1, -1.1, 0.0))
    assert abs(((solved[2][0] - 1.1) ** 2 + (solved[2][1] + 1.1) ** 2) ** 0.5) < 0.02

    parts = [
        AnatomicalPart("torso", 0.0, 0.0, 0.0, mass_kg=10.0, volume_l=10.0, drag_cross_section=0.4),
        AnatomicalPart("gas_sac", 0.0, 0.4, 0.0, mass_kg=0.5, volume_l=2.5, drag_cross_section=0.2),
    ]
    profile = compute_hydrostatic_profile(parts)
    assert profile.net_buoyant_force_n > 0
    assert profile.pitch_righting_arm_m > 0

    stats = LocomotionStats(muscle_mass_kg=4.0, propulsion_limb_count=4, total_mass_kg=10.5, frontal_drag_coeff=0.45)
    stamina = StaminaState(current_energy=10.0)
    res1 = step_locomotion_energy(stats, stamina, sprinting=True, delta_sec=2.0)
    assert res1["exhausted"] is True
    res2 = step_locomotion_energy(stats, stamina, sprinting=True, delta_sec=3.0)
    assert res2["exhausted"] is False


def test_v040_genetic_exchange_and_niche_orchestration():
    sym_a = SpeciesGenome("sp_a", ("filter_siphon",), ("thermal_shield",), 0.9)
    sym_b = SpeciesGenome("sp_b", ("cilia_conduit",), ("acid_mucus",), 0.8)
    pred = SpeciesGenome("sp_c", ("mandible",), ("venom_sac",), 0.9)
    weak_prey = SpeciesGenome("sp_d", ("filter_siphon",), ("biolum_lure",), 0.25)

    out_sym = resolve_genetic_exchange(sym_a, sym_b, "symbiosis")
    assert out_sym["mode"] == ExchangeMode.SYMBIOSIS.value

    out_chimera = resolve_genetic_exchange(pred, sym_b, "symbiosis")
    assert out_chimera["mode"] == ExchangeMode.CHIMERISM.value

    broker = CoEvolutionSessionBroker(shard_count=3)
    pkt1 = broker.process_encounter_packet("nonce-1", pred, weak_prey, "extract")
    pkt2 = broker.process_encounter_packet("nonce-1", pred, weak_prey, "extract")
    assert pkt1["accepted"] is True
    assert pkt2["accepted"] is False

    niche = evaluate_niche_dynamics([
        NicheOccupant("sp_a", 60, frozenset({"filter", "detritus"})),
        NicheOccupant("sp_b", 60, frozenset({"filter", "detritus"})),
        NicheOccupant("sp_c", 15, frozenset({"predator"})),
    ], carrying_capacity=100)
    assert niche["sp_c"]["yield_multiplier"] > niche["sp_a"]["yield_multiplier"]
    assert niche["sp_c"]["speciation_ep_bonus"] > niche["sp_a"]["speciation_ep_bonus"]


def test_v050_terrestrial_transition_and_civilization():
    aquatic = TerrestrialAnatomy(gill_capacity=0.95, lung_alveoli_ratio=0.1, limb_load_bearing=0.2, neural_complexity=0.2)
    land_fail = evaluate_terrestrial_transition(aquatic, is_on_land=True)
    assert land_fail["land_viable"] is False
    assert land_fail["suffocation_drain_per_sec"] > 0

    terrestrial = TerrestrialAnatomy(gill_capacity=0.2, lung_alveoli_ratio=0.9, limb_load_bearing=0.85, neural_complexity=0.92)
    land_ok = evaluate_terrestrial_transition(terrestrial, is_on_land=True, weather_storm_intensity=0.4)
    assert land_ok["land_viable"] is True
    assert land_ok["suffocation_drain_per_sec"] == 0.0

    civ = compute_civilization_stage(terrestrial, allied_species_count=4, crafted_tools_count=5, ep_invested=400)
    assert civ["tier"] == CivilizationTier.COSMIC_ASCENDANT.value
    assert civ["cosmic_launch_ready"] is True
