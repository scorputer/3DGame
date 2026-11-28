@tool
class_name ProceduralGaitModifier
extends SkeletonModifier3D
## Procedural spine undulation and limb gait driver built on Godot 4's SkeletonModifier3D.
## Runs after AnimationMixer in the skeleton evaluation stack.

@export var swim_speed: float = 0.0
@export var is_terrestrial: bool = false
@export var spine_wave_amplitude: float = 0.22
@export var limb_stride_amplitude: float = 0.45

var _phase: float = 0.0


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return

	var dt := get_physics_process_delta_time() if not Engine.is_editor_hint() else 0.016
	var cadence := 2.4 + clampf(swim_speed, 0.0, 12.0) * 0.9
	_phase += dt * cadence

	for bone_idx in range(skeleton.get_bone_count()):
		var b_name := skeleton.get_bone_name(bone_idx)
		var rest := skeleton.get_bone_rest(bone_idx)
		if b_name.begins_with("spine_"):
			var seg_num := int(b_name.get_slice("_", 1))
			var wave := sin(_phase - seg_num * 0.75) * spine_wave_amplitude
			var rot := Quaternion(Vector3.UP, wave)
			skeleton.set_bone_pose_rotation(bone_idx, rest.basis.get_rotation_quaternion() * rot)
		elif b_name.begins_with("limb_"):
			var side := 1.0 if b_name.ends_with("_r") else -1.0
			var swing := sin(_phase + (0.0 if side > 0.0 else PI)) * limb_stride_amplitude
			var axis := Vector3.RIGHT if is_terrestrial else Vector3.UP
			var rot := Quaternion(axis, swing * side)
			skeleton.set_bone_pose_rotation(bone_idx, rest.basis.get_rotation_quaternion() * rot)
