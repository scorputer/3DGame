from src.engine.orbital_interstellar import (
    CosmicPhase,
    OrbitalCraftSpec,
    compute_delta_v,
    evaluate_orbital_progression,
)


def test_v060_suborbital_insufficient_delta_v():
    hopper = OrbitalCraftSpec(
        dry_mass_tons=20.0,
        propellant_mass_tons=18.0,
        specific_impulse_s=310.0,
        radiation_shielding=0.4,
        biosphere_closed_loop=0.5,
    )
    res = evaluate_orbital_progression(hopper)
    assert res["cosmic_phase"] == CosmicPhase.SUBORBITAL_ASCENT.value
    assert res["interstellar_capable"] is False


def test_v060_low_orbit_to_solar_expansion():
    cruiser = OrbitalCraftSpec(
        dry_mass_tons=15.0,
        propellant_mass_tons=260.0,
        specific_impulse_s=450.0,
        radiation_shielding=0.85,
        biosphere_closed_loop=0.90,
    )
    assert compute_delta_v(cruiser) > 12000.0
    res = evaluate_orbital_progression(cruiser, star_systems_colonized=0)
    assert res["cosmic_phase"] == CosmicPhase.SOLAR_SYSTEM_EXPANSION.value
    assert res["interstellar_capable"] is True


def test_v060_interstellar_exodus_and_dyson_scaling():
    ark = OrbitalCraftSpec(
        dry_mass_tons=40.0,
        propellant_mass_tons=900.0,
        specific_impulse_s=520.0,
        radiation_shielding=0.95,
        biosphere_closed_loop=0.96,
    )
    res = evaluate_orbital_progression(ark, solar_flux_kw_m2=2.0, star_systems_colonized=3)
    assert res["cosmic_phase"] == CosmicPhase.INTERSTELLAR_EXODUS.value
    assert res["dyson_output_mw"] == 55.0
