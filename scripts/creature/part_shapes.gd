extends RefCounted
## Small organic parts in socket coordinates. Tubes carry two sets of UVs.
## The first follows the skin. The second stores distance along each arm and
## a strand phase so a group of filaments can drift independently in one mesh.

var root: Node3D
var skin: Material
var _surface := SurfaceTool.new()
var _count := 0
const DARK := Color("#10213d")
const CORAL := Color("#e56551")
const BONE := Color("#ffdfa0")
const ICE := Color("#77f8ea")


func build(holder: Node3D, id: String, side: int, material: Material, pattern := 0) -> void:
	root = holder
	skin = material
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	match CreatureDNA.rig_kind(id):
		"tentacle": _tentacle(id)
		"tail": _tail(id)
		"sensor": _sensor(id)
		"mouth": _mouth(id)
		"guard", "shell": _guard(id, pattern if CreatureDNA.rig_kind(id) == "shell" else 0)
		"fin":
			for i in range(7):
				var angle := -0.75 + 0.22 * i
				var tip := Vector3(side * cos(angle), 0, sin(angle) - 0.4) * (0.69 - i * 0.042)
				_blade(Vector3.ZERO, tip, 0.087, Vector3.UP, 0.19)
	if _count > 0:
		_surface.generate_normals()
		_surface.generate_tangents()
		var body := _add(_surface.commit(), Vector3.ZERO, skin)
		if CreatureDNA.rig_kind(id) in ["tentacle", "tail"]:
			body.extra_cull_margin = 0.34
			body.set_meta("flexible", true)


func _add(mesh: Mesh, point: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = point
	node.material_override = mat
	root.add_child(node)
	return node


func _color(color: Color, light := false) -> Material:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.27
	if light:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.25
	return mat


func _oval(point: Vector3, axes: Vector3, mat: Material) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 18
	sphere.rings = 10
	var node := _add(sphere, point, mat)
	node.scale = axes
	return node


func _ring(z: float, radius: float, thickness: float, mat: Material) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = radius - thickness
	ring.outer_radius = radius + thickness
	ring.rings = 24
	ring.ring_segments = 10
	_add(ring, Vector3(0, 0, z), mat).rotation.x = PI * 0.5


# Sweep a closed oval section around a smooth path with a parallel-transported
# frame. Each strand can start partway along its parent for attached barbs.
func _tube(path: Callable, radius: Callable, up := Vector3.UP, flat := 1.0,
		phase := 0.0, start := 0.0, finish := 1.0, steps := 24) -> void:
	const SIDES := 12
	var y := up
	for i in range(steps + 1):
		var u := float(i) / steps
		var center: Vector3 = path.call(u)
		var forward: Vector3 = (path.call(minf(1.0, u + 0.002)) - path.call(maxf(0.0, u - 0.002))).normalized()
		var x := y.cross(forward).normalized()
		if x.is_zero_approx():
			x = forward.cross(Vector3.RIGHT if absf(forward.x) < 0.95 else Vector3.UP).normalized()
		y = forward.cross(x)
		var r: float = radius.call(u)
		var base := _count
		for j in range(SIDES + 1):
			var v := float(j) / SIDES
			var rim := x * cos(TAU * v) + y * flat * sin(TAU * v)
			_surface.set_uv(Vector2(v, u))
			_surface.set_uv2(Vector2(lerpf(start, finish, u), phase))
			_surface.add_vertex(center + rim * r)
			_count += 1
			if i > 0 and j > 0:
				var b := base + j
				var a := b - SIDES - 1
				for index in [a - 1, b - 1, a, a, b - 1, b]:
					_surface.add_index(index)


func _blade(a: Vector3, b: Vector3, width: float, up := Vector3.UP, flat := 0.24,
		start := 0.0, end := 1.0) -> void:
	_tube(func(t: float): return a.lerp(b, t),
		func(t: float): return width * (0.02 + pow(maxf(0.0, sin(t * PI)), 0.72)),
		up, flat, 0.0, start, end, 14)


func _tentacle(id: String) -> void:
	match id:
		"octo_arm":
			_tube(func(t: float): return Vector3(0.17 * sin(t * 6.1), -0.09 * sin(t * PI), t * 1.20),
				func(t: float): return 0.008 + 0.12 * pow(1.0 - t, 1.15), Vector3.UP, 0.87, 0, 0, 1, 40)
		"jelly_trail":
			for i in range(5):
				var side := float(i - 2)
				_tube(func(t: float): return Vector3(side * (0.022 + 0.075 * t) + 0.064 * sin(10 * t + i) * t,
						0.042 * sin(8 * t + i), t * (1.64 - 0.17 * absf(side))),
					func(t: float): return 0.004 + 0.020 * (1.0 - t), Vector3.UP, 1.0, i * 0.18, 0, 1, 36)
		"coil_arm":
			_tube(func(t: float):
				var phi := t * 6.75
				var r := 0.54 - 0.43 * t
				return Vector3(0.12 - r * cos(phi) + 0.42 * (1.0 - t), 0.1 * t, 0.65 * t + r * sin(phi)),
				func(t: float): return 0.01 + 0.092 * (1.0 - t), Vector3.UP, 1.0, 0, 0, 1, 54)
		"ribbon_arm":
			_tube(func(t: float): return Vector3(0.15 * sin(t * 8.5), 0.06 * sin(t * 6.0), t * 1.32),
				func(t: float): return 0.012 + 0.145 * sin(t * PI * 0.92 + 0.24), Vector3.UP, 0.18, 0, 0, 1, 42)
		"club_arm":
			_tube(func(t: float): return Vector3(-0.13 * sin(4.4 * t), 0, t * 1.16),
				func(t: float): return (0.042 + 0.12 * exp(-pow((t - 0.86) * 8.0, 2))) * (1.0 - smoothstep(0.92, 1, t)),
				Vector3.UP, 0.64, 0, 0, 1, 36)
		"plume_arm":
			_tube(func(t: float): return Vector3(0, 0, t * 1.1), func(t: float): return 0.042 - t * 0.037)
			for i in range(9):
				var t := 0.08 + i * 0.09
				var p := Vector3(0, 0, t * 1.1)
				for s in [-1.0, 1.0]:
					_blade(p, p + Vector3(s * (0.2 - 0.11 * t), 0, 0.22), 0.031, Vector3.UP, 0.55, t, t + 0.18)


func _tail(id: String) -> void:
	if id == "whip_tail":
		_tube(func(t: float): return Vector3(0.21 * sin(t * 5.5), 0, t * 1.55),
			func(t: float): return 0.006 + 0.105 * pow(1 - t, 2))
		return
	_tube(func(t: float): return Vector3(0, 0, 0.62 * t), func(t: float): return 0.12 - t * 0.089, Vector3.UP, 1, 0, 0, 0.55)
	var stem := Vector3(0, 0, 0.4)
	match id:
		"fork_tail":
			for s in [-1,1]:
				_blade(stem, Vector3(0.52 * s, 0, 0.97), 0.148, Vector3.UP, 0.27, 0.35)
		"fan_tail":
			for j in range(-4, 5):
				_blade(stem, stem + Vector3(sin(j * 0.21), 0, cos(j * 0.21)) * 0.61, 0.085, Vector3.UP, 0.3, 0.35)
		"leaf_tail":
			_blade(Vector3(0,0,0.14), Vector3(0,0,1.27), 0.33, Vector3.RIGHT, 0.22, 0.12)
		"club_tail":
			_blade(stem, Vector3(0,0,0.99), 0.226, Vector3.UP, 0.93, 0.35)
			for s in [-1,1]:
				_blade(Vector3(0,0,0.6), Vector3(s * 0.31,0,0.87), 0.076, Vector3.UP, 0.95, 0.5, 0.88)
		"streamers":
			for s in [-1,1]:
				_tube(func(t: float): return stem + Vector3(s * (0.31 * t + 0.08 * sin(t * 7.0)), 0.06 * sin(t * 6.0), t * 1.06),
					func(t: float): return 0.072 - 0.068 * t, Vector3.UP, 0.42, 0, 0.35)


func _sensor(id: String) -> void:
	match id:
		"stalk_eye":
			_tube(func(t: float): return Vector3(0,0.13 * t * t,0.36 * t), func(t: float): return 0.078 - 0.03 * sin(t * PI))
			_oval(Vector3(0,0.13,0.36), Vector3.ONE * 0.135, skin)
			_oval(Vector3(0,0.14,0.443), Vector3(0.115,0.115,0.084), _color(ICE))
			_oval(Vector3(0,0.15,0.505), Vector3(0.059,0.086,0.04), _color(DARK))
		"feelers":
			for side in [-1,1]:
				_tube(func(t: float): return Vector3(side * 0.26 * t, 0.16 * sin(t * PI), t * 0.63),
					func(t: float): return 0.036 - 0.021 * t)
				_oval(Vector3(side * 0.26,0,0.63), Vector3.ONE * 0.043, _color(BONE))
		"lure":
			_tube(func(t: float): return Vector3(0,0.39 * (1.0 - cos(t * PI)) * 0.5,0.46 * sin(t * 2.65)),
				func(t: float): return 0.046 - 0.028 * t)
			_oval(Vector3(0,0.39,0.21), Vector3(0.093,0.093,0.128), _color(ICE, true))


func _mouth(id: String) -> void:
	var lip := _color(CORAL)
	var tooth := _color(BONE)
	_oval(Vector3(0,0,0.04), Vector3(0.19,0.15,0.116), skin)
	match id:
		"beak":
			for s in [-1.0,1.0]:
				var half := _oval(Vector3(0,s * 0.082,0.2),Vector3(0.158,0.092,0.179),tooth)
				half.rotation.x = s * 0.26
			_oval(Vector3(0,0.016,0.361), Vector3(0.05,0.075,0.043),lip)
		"sucker":
			_ring(0.149,0.175,0.05,skin)
			_ring(0.163,0.119,0.033,lip)
			_oval(Vector3(0,0,0.145),Vector3(0.114,0.114,0.02),_color(DARK))
			for i in range(12):
				_oval(Vector3(0.116 * cos(i * TAU/12),0.116 * sin(i * TAU/12),0.193),Vector3.ONE * 0.018,tooth)
		"grazer":
			_oval(Vector3(0,0,0.115), Vector3(0.244,0.097,0.075),lip)
			for i in range(-5,6):
				_oval(Vector3(i * 0.037,0,0.205),Vector3(0.015,0.052,0.077 + 0.025 * cos(i)),tooth)
		"proboscis":
			_tube(func(t: float): return Vector3(0,-0.062 * sin(t * PI),0.53 * t),func(t: float): return 0.107 - 0.058 * t)
			_ring(0.53,0.075,0.024,lip)
			_oval(Vector3(0,0,0.518), Vector3(0.067,0.067,0.02),_color(DARK))


# The shell grows from the center to its lip in one expanding whorl. The
# surface tracks the growth lines so the markings turn with the shell.
func _nautilus(pattern: int) -> void:
	const ROWS := 156
	const SIDES := 32
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ivory := Color(CreatureDNA.SHELL_COLORS[pattern][0])
	var ochre := Color(CreatureDNA.SHELL_COLORS[pattern][1])
	var bands := float([24, 13, 18, 29][pattern])
	for i in range(ROWS + 1):
		var u := float(i) / ROWS
		var angle := -2.43 + (u - 1.0) * TAU * 2.08
		var growth := exp(2.4 * (u - 1.0))
		var radius := 0.317 * growth
		var radial := Vector3(0, cos(angle), sin(angle))
		var center := Vector3(0, 0, 0.286) + radial * radius
		var lip := smoothstep(0.976, 1.0, u)
		for j in range(SIDES + 1):
			var v := TAU * j / SIDES
			var wave := TAU * (bands * u + 0.22 * cos(v * (1 + pattern)))
			var ridge := 1.0 + 0.018 * cos(wave) + 0.08 * lip
			var rim := radial * cos(v) * radius * 0.556 + Vector3.RIGHT * sin(v) * 0.241 * pow(growth, 0.74)
			var band := smoothstep(0.24, 0.85, sin(wave))
			if pattern == 2:
				band = maxf(band * 0.45, smoothstep(1.1, 1.75, cos(wave) + cos(v*8)))
			var seam := pow(maxf(0, -cos(v)), 4)
			var pigment := ivory.lerp(ochre, maxf(band, seam)).lerp(Color("#f3c790"), lip)
			surface.set_color(pigment)
			surface.add_vertex(center + rim * ridge)
			if i > 0 and j > 0:
				var b := i * (SIDES + 1) + j
				var a := b - SIDES - 1
				for index in [a-1, a, b-1, a, b, b-1]:
					surface.add_index(index)
	surface.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.43
	_add(surface.commit(), Vector3.ZERO, mat)
	_oval(Vector3(0, 0, 0.286), Vector3(0.056,0.045,0.045), _color(ochre))
	# Recess the dark mouth a little inside the flared outer edge.
	var opening := _oval(Vector3(0,-0.23,0.086),Vector3(0.241,0.177,0.037),_color(Color("#402331")))
	opening.rotation.x = -2.43


func _guard(id: String, pattern: int) -> void:
	var enamel := _color(Color("#dbac77"))
	var accent := _color(Color("#a84537"))
	if pattern > 0:
		enamel = _color(Color(CreatureDNA.SHELL_COLORS[pattern][0]))
		accent = _color(Color(CreatureDNA.SHELL_COLORS[pattern][1]))
	match id:
		"boss":
			_ring(0.037, 0.157, 0.051, skin)
			_oval(Vector3(0,0,0.075), Vector3(0.135,0.135,0.15), enamel)
		"spiral_shell":
			_nautilus(pattern)
		"turtle":
			_oval(Vector3(0,0,0.024),Vector3(0.48,0.59,0.22),skin)
			for i in range(8):
				var a := i * TAU / 8
				var tile := _oval(Vector3(0.298 * cos(a),0.376 * sin(a),0.131), Vector3(0.18,0.14,0.075),enamel)
				tile.rotation.z = a
			_oval(Vector3(0,0,0.197),Vector3(0.25,0.31,0.081),accent)
		"conch":
			for i in range(6):
				var r := 0.275 - 0.042 * i
				_oval(Vector3(0,0,0.085 + 0.32 * sin(i * 0.24) + i * 0.044), Vector3(r,r,r * 0.81),enamel if i % 2 == 0 else accent)
			_oval(Vector3(0.192,0,0.093), Vector3(0.16,0.18,0.11),skin)
		"bivalve":
			for i in range(-5,6):
				var a := i * 0.194
				var ridge := _oval(Vector3(0.20 * sin(a),0.20 * cos(a) - 0.155,0.062),Vector3(0.057,0.236,0.095),enamel if i % 2 == 0 else accent)
				ridge.rotation.z = -a
		"limpet":
			_ring(0.035,0.256,0.047,skin)
			for i in range(6):
				var r := 0.268 - i * 0.037
				_oval(Vector3(0,i * 0.012,0.052 + 0.034*i), Vector3(r,r,0.068),enamel if i % 2 == 0 else accent)
		"shell":
			_oval(Vector3.ZERO,Vector3(0.41,0.34,0.19),skin)
			for i in range(-2,3):
				_oval(Vector3(i * 0.126,0,0.10),Vector3(0.114,0.34 - absf(i) * 0.05,0.12 - absf(i) * 0.021),accent)
		"quills", "horns":
			var count := 2 if id == "horns" else 7
			for i in range(count):
				var s := float(i) / (count - 1) * 2.0 - 1.0
				var h := 0.54 if count == 2 else 0.45 - absf(s) * 0.11
				_tube(func(t: float): return Vector3(s * (0.104 + 0.2 * sin(t * 2.6)), 0.09 * t * t, t * h),
					func(t: float): return 0.003 + (0.095 if count == 2 else 0.044) * (1.0 - t))
				_oval(Vector3(s * 0.104,0,0),Vector3.ONE * (0.10 if count == 2 else 0.052),enamel)
		"scute":
			for i in range(-1,2):
				for j in range(2):
					_oval(Vector3(i * 0.16, j * 0.16 - 0.08,0.057 - j * 0.032),Vector3(0.104,0.157,0.068),skin)
		"ruff":
			for i in range(13):
				var a := i * TAU / 13
				_blade(Vector3.ZERO,Vector3(0.36 * cos(a),0.36 * sin(a),0.2),0.087,Vector3(0,0,1))
			_oval(Vector3(0,0,0.092),Vector3(0.127,0.127,0.09),accent)
