from src.engine.core_v010 import EvolutionWallet, initialize_cosmos, validate_rna_strand


def test_v010_cosmos_initialization():
    world = initialize_cosmos(42)
    assert world["seed"] == 42
    assert world["vents_spawned"] >= 3


def test_v010_rna_strand_complementary_match():
    assert validate_rna_strand("AUGC", "UACG") is True


def test_v010_rna_strand_rejects_mismatch():
    assert validate_rna_strand("AUGC", "UUUU") is False


def test_v010_ep_wallet_unlock_success():
    wallet = EvolutionWallet(points=50)
    assert wallet.unlock_part("flagellum", 20) is True
    assert wallet.points == 30


def test_v010_ep_wallet_blocks_insufficient_or_duplicate():
    wallet = EvolutionWallet(points=15)
    assert wallet.unlock_part("carapace", 25) is False
    assert wallet.unlock_part("cilia", 10) is True
    assert wallet.unlock_part("cilia", 5) is False


def test_v010_world_and_settings_defaults():
    world = initialize_cosmos(7)
    assert world["ambient_temp_c"] == 42.0
