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
