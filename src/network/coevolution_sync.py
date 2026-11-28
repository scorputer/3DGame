"""v0.4.0 WebSocket encounter handshake and deterministic shard routing."""

import hashlib
from src.engine.genetic_exchange import SpeciesGenome, resolve_genetic_exchange


class CoEvolutionSessionBroker:
    def __init__(self, shard_count: int = 3) -> None:
        self._consumed_nonces: set[str] = set()
        self.shard_count = max(1, shard_count)

    def route_biome_shard(self, biome_id: str) -> int:
        digest = hashlib.sha256(biome_id.encode("utf-8")).hexdigest()
        return int(digest, 16) % self.shard_count

    def process_encounter_packet(
        self,
        encounter_nonce: str,
        initiator: SpeciesGenome,
        target: SpeciesGenome,
        intent: str,
    ) -> dict[str, object]:
        if encounter_nonce in self._consumed_nonces:
            return {"accepted": False, "reason": "duplicate_encounter_nonce"}

        outcome = resolve_genetic_exchange(initiator, target, intent)
        if outcome["mode"] == "incompatible":
            return {"accepted": False, "reason": "anatomy_or_stamina_gate_failed"}

        self._consumed_nonces.add(encounter_nonce)
        return {"accepted": True, "payload": outcome}
