extends RefCounted
## Latitude runs from the crown through the rim to the underside. The angle
## travels in the horizontal plane, so PI - angle still mirrors across X.
static func radius(dna: CreatureDNA, angle: float) -> float:
	if dna.body_plan == "bell":
		return 0.63 * (1.0 + 0.045 * cos(12.0 * angle)) * dna.body_girth_scale
	var lobe := 0.5 + 0.5 * cos((angle + PI * 0.5) * dna.arm_count)
	return (0.37 + dna.arm_reach * pow(lobe, 2.65)) * dna.body_girth_scale


static func _height(dna: CreatureDNA, r: float) -> float:
	if dna.body_plan == "bell":
		return 0.89 - 0.67 * r * r / dna.body_girth_scale
	var tip := (0.37 + dna.arm_reach) * dna.body_girth_scale
	return 0.21 - 0.065 * pow(r / tip, 2)


static func _thickness(dna: CreatureDNA) -> float:
	return 0.32 if dna.body_plan == "bell" else 0.166


static func point(dna: CreatureDNA, t: float, angle: float) -> Vector3:
	var r := maxf(0.0, sin(PI * t)) * radius(dna, angle)
	var y := _height(dna, r) + _thickness(dna) * cos(PI * t)
	return Vector3(r * cos(angle), y, -r * sin(angle))


static func coordinates(dna: CreatureDNA, p: Vector3) -> Vector2:
	var r := Vector2(p.x, p.z).length()
	var angle := atan2(-p.z, p.x) if r > 0.0001 else -PI * 0.5
	var t := atan2(r / radius(dna, angle), (p.y - _height(dna, r)) / _thickness(dna)) / PI
	return Vector2(t, angle)
