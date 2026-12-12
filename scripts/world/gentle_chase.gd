extends RefCounted
## One short pursuit for the entire local school. A turn, a swim away, a
## contact or a broken sightline ends it. No hit-point or EP deductions.
const LIMIT := 3.6
const REST := 10.0
var rest := 5.0
var active: AICreatureAgent
var elapsed := 0.0
var escaping := 0.0
var bumps := 0
var _scan := 0.0


func update(delta: float, player: CreatureRig, entities: Node3D, allowed: bool) -> void:
	rest = maxf(0.0, rest - delta)
	if not allowed:
		if is_instance_valid(active):
			_finish(player)
		return
	if rest > 0.0:
		return
	if not is_instance_valid(active):
		_scan -= delta
		if _scan > 0.0:
			return
		_scan = 0.24
		var best := 3.1 if player.ocean_life else 6.8
		for animal in entities.get_children():
			if not animal is AICreatureAgent or animal.role != "predator" or animal.is_queued_for_deletion():
				continue
			if animal.stun_timer > 0 or animal.hunt_rest > 0 or animal.retreat_seconds > 0 or is_instance_valid(animal.wild_target):
				continue
			var distance := player.position.distance_to(animal.position)
			if distance < best and animal.perceives(player.position + Vector3.UP * player.body_size * 0.6, best + 0.6, player):
				best = distance
				active = animal
		if not is_instance_valid(active):
			return
		elapsed = 0
		escaping = 0
		active.chasing_player = player
		GameEventBus.world_toast.emit("A predator is chasing you! Swim away to shake it.")
	elapsed += delta
	var offset := player.position - active.position
	var distance := offset.length()
	var toward := offset.slide(Vector3.UP).normalized()
	var sight := 4.0 if player.ocean_life else 8.0
	if active.is_queued_for_deletion() or active.stun_timer > 0 or active.retreat_seconds > 0 or elapsed >= LIMIT or distance > sight or not active.perceives(player.position + Vector3.UP * player.body_size * 0.6, sight + 0.8, player):
		_finish(player)
		return
	var contact := 0.70 * (player.body_size + active.ocean_size)
	if distance < contact:
		if toward.is_zero_approx():
			toward = active.global_basis.z
		player.velocity += toward * (1.1 if player.ocean_life else 2.8)
		bumps += 1
		GameEventBus.predator_bumped.emit()
		GameEventBus.world_toast.emit("A gentle bump! The predator is backing off.")
		_finish(player)
		return
	if player.swimming_intent.dot(toward) > 0.32 or absf(player.depth_control) > 0.2:
		escaping += delta
	else:
		escaping = maxf(0.0, escaping - delta * 2)
	if escaping >= 0.58:
		_finish(player)
		GameEventBus.world_toast.emit("You slipped away!")


func _finish(player: CreatureRig) -> void:
	if is_instance_valid(active):
		active.chasing_player = null
		active.hunt_rest = REST
		active.peel_away = 1.85
		active.peel_direction = (active.position - player.position).slide(Vector3.UP).normalized()
		active.velocity *= 0.15
	rest = REST
	active = null
