class_name OceanWater
extends RefCounted
## Both the physics and the terrain builder sample the same seeded water and bed.
const START := Vector2(-2.0, 1.0)


static func bed(x: float, z: float, seed_value: int) -> float:
	var phase := float(posmod(seed_value, 4093)) * 0.019
	return -8.0 + 1.9 * sin(x * 0.031 + phase) * cos(z * 0.047 - phase) + 0.75 * sin(z * 0.16 + x * 0.08) + 0.26 * cos(x * 0.43 - z * 0.24)


static func current(point: Vector3, seed_value: int) -> Vector3:
	var phase := float(posmod(seed_value, 179)) * 0.034
	var direction := 0.55 * sin(point.z * 0.095 + phase) + 0.65 * cos(point.x * 0.053 - phase)
	return Vector3(cos(direction), 0, sin(direction)) * (0.41 + 0.09 * sin(point.z * 0.12 + phase))


## Both controllers turn the body before applying propulsion along its long axis.
## Current is added separately so a drifting hatchling does not aim downstream.
static func stroke(body: Node3D, desired: Vector3, delta: float, burst: bool) -> Vector3:
	var speed := desired.length()
	if speed < 0.0001:
		return Vector3.ZERO
	var target_yaw := atan2(desired.x, desired.z)
	var turn_rate := deg_to_rad(115.0 if burst else 88.0)
	body.rotation.y = rotate_toward(body.rotation.y, target_yaw, delta * turn_rate)
	var forward := Vector3(sin(body.rotation.y), 0.0, cos(body.rotation.y))
	var alignment := maxf(0.0, forward.dot(desired / speed))
	return forward * speed * lerpf(0.24, 1.0, alignment)
