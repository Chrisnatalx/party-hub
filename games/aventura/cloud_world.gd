## Paisaje del capítulo 6: islas con ruinas de piedra y oro sobre un mar de nubes al amanecer.
## Materiales escaneados y luz a contraluz, como el bosque de cine.
class_name CloudWorld
extends AdventureWorld

const THICK := [0.30, 0.55, 0.8, 1.0]  # cuántas plantas según la calidad
const SUN := Vector3(0.61, 0.27, -0.79)  # el mismo rumbo que el sol del cielo
const DAWN := Color(1.0, 0.74, 0.50)
const BLOOM_ALL := 1.0e6
const CRYSTAL_R := 6.5

var _plants: Array = []
var _veils: Array = []  # por puerta: [mallas]
var _wall: Array = []  # la tinta que persigue en el camino
var _fill := DirectionalLight3D.new()
var _six: Array = []  # los cristales del final
var _pools: Array = []  # la luz que cada uno deja en el piso
var _air: ShaderMaterial
var _dim := 0.0
var _dim_sky := -1.0
var ink_x := -999.0
var fade := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _sea_low := 0.0

func build() -> void:
	_rng.seed = 66
	_mats = CloudModels.moody()
	_sky()
	_isles()
	_ruins()
	_gardens()
	_far()
	_gates_of_ink()
	_flight()
	_finale()
	update(0.0, Vector3.ZERO, 8.0)

## Los materiales se comparten entre partidas: quedan como estaban.
func _exit_tree() -> void:
	for m: ShaderMaterial in CloudModels.moody():
		m.set_shader_parameter("ink_x", -999.0)
		m.set_shader_parameter("fade6", PackedFloat32Array([0, 0, 0, 0, 0, 0]))
		m.set_shader_parameter("focus_depth", 0.0)

func _keep(m: ShaderMaterial) -> ShaderMaterial:
	_mats.append(m)
	return m

func _at(p: Vector2, lift := 0.0) -> Vector3:
	return CloudMap.ground(p, lift)

func _sky() -> void:
	_air = ShaderMaterial.new()
	_air.shader = load(CloudModels.DIR + "cloud_sky.gdshader")
	_air.set_shader_parameter("pan", load(CloudModels.TEX + "amanecer.hdr"))
	_air.set_shader_parameter("sun_dir", SUN.normalized())
	var sky := Sky.new()
	sky.sky_material = _air
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.75
	env.ambient_light_color = Color(0.62, 0.53, 0.56)  # rebote de las nubes: que la sombra no sea azul puro
	env.ambient_light_sky_contribution = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.92
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.92, 0.66, 0.56)
	env.fog_light_energy = 0.8
	env.fog_sun_scatter = 0.04
	env.fog_density = 0.0016
	env.fog_height = CloudMap.SEA + 5.0
	env.fog_height_density = 0.045
	env.fog_sky_affect = 0.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0014
	env.volumetric_fog_albedo = Color(1.0, 0.92, 0.86)
	env.volumetric_fog_anisotropy = 0.5
	env.volumetric_fog_length = 80.0
	env.volumetric_fog_ambient_inject = 0.15
	env.volumetric_fog_sky_affect = 0.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.28
	env.adjustment_contrast = 1.20
	var we := WorldEnvironment.new()
	we.environment = env
	we.camera_attributes = _eye
	add_child(we)
	sun.light_color = DAWN
	sun.light_energy = 4.6
	sun.light_angular_distance = 0.7
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.4
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_blend_splits = true
	sun.light_volumetric_fog_energy = 0.42  # con más, tapaba de naranja todo lo que está lejos
	add_child(sun)
	sun.look_at_from_position(SUN, Vector3.ZERO)
	_fill.light_color = Color(0.88, 0.84, 0.96)
	_fill.light_energy = 0.95  # del lado de la cámara: a contraluz, la roca y las hojas se tienen que leer
	_fill.light_volumetric_fog_energy = 0.0
	_fill.light_specular = 0.2
	add_child(_fill)
	_fill.look_at_from_position(Vector3(-0.7, 0.7, 0.6), Vector3.ZERO)

func _disc(n: GeometryInstance3D, c: Vector2, r: float, gold: float) -> void:
	n.set_instance_shader_parameter("disc", Vector4(c.x, c.y, r, gold))

func _isles() -> void:
	for i in CloudMap.ISLES.size():
		var q: Array = CloudMap.ISLES[i]
		var c: Vector2 = q[0]
		var base: float = q[1]
		var deep: float = q[2] * 1.35 + 5.0
		var mesh := CloudModels._once("isle%d" % i, func() -> Mesh:
			return CloudModels.isle_mesh(func(a: float) -> float: return CloudMap.rim(i, a), func(x: float, z: float) -> float: return CloudMap.top(i, c + Vector2(x, z).limit_length(q[2] * 0.99)) - base, q[3], i, deep)) as Mesh
		var n := _put(mesh, Transform3D(Basis(), Vector3(c.x, base, c.y)))
		_disc(n, c, q[2], {"plaza": 1.0, "arena": 1.0, "ruin": 0.7, "garden": 0.0}[q[3]])
	for q in CloudMap.SLABS:
		_put(CloudModels.slab(q[2] - q[0], q[3] - q[1], q[5]), Transform3D(Basis(), Vector3(q[0], q[1], q[4])))
		if q[2] - q[0] > 10.0:
			for sg in [-1.0, 1.0]:
				for j in int((q[2] - q[0]) / 3.0):
					var t: float = (j * 3.0 + 1.5) / (q[2] - q[0])
					_put(CloudModels.rail(), Transform3D(Basis(Vector3.BACK, atan2(q[3] - q[1], q[2] - q[0])), Vector3(q[0] + j * 3.0 + 1.5, lerpf(q[1], q[3], t), q[4] + sg * q[5])), self, 160.0)

func _ruins() -> void:
	var i := 0
	for q in CloudMap.solids():
		var at := Vector3(q[0].x, q[4], q[0].y)
		match q[3]:
			"column": _put(CloudModels.column(), Transform3D(_turn(i * 0.7), at), self, 260.0)
			"stub":
				_put(CloudModels.stub(i % 4), Transform3D(_turn(i * 0.9), at), self, 180.0)
				if i % 2 == 0:
					var b := Basis(Vector3.UP, i * 1.3) * Basis(Vector3.RIGHT, PI * 0.5)
					var p: Vector2 = q[0] + Vector2.from_angle(i * 2.1) * 1.55
					if CloudMap.floor_at(p.x, p.y, 1e6) > q[4] - 0.5:
						_put(CloudModels.drum(), Transform3D(b, at + Vector3(p.x - q[0].x, 0.42, p.y - q[0].y)), self, 120.0)
			"orrery": _put(CloudModels.orrery(), Transform3D(Basis(), at))
			"altar": _put(CloudModels.altar(), Transform3D(_turn(i), at))
			"lamp": _put(CloudModels.brazier(), Transform3D(_turn(i), at))
			"lever": _put(CloudModels.lever(), Transform3D(_turn(i), at))
		i += 1
	for j in CloudMap.ARCHES.size():
		_put(CloudModels.arch(j % 3 == 1), Transform3D(_turn(PI * 0.5), _at(CloudMap.ARCHES[j])))
	for j in CloudMap.CHASMS.size():
		for side in 2:
			for sg in [-1.0, 1.0]:
				_put(CloudModels.pylon(), Transform3D(_turn(PI * 0.25), _at(Vector2(CloudMap.CHASMS[j][0] - 0.4 if side == 0 else CloudMap.CHASMS[j][2] + 0.4, 2.5 * sg))))
	# banderas sueltas y guirnaldas en los arcos
	for j in CloudMap.ARCHES.size():
		var at := _at(CloudMap.ARCHES[j])
		for sg in [-1.0, 1.0]:
			_cloth(CloudModels.drape(1.15, 4.4, CloudModels.CLOTHS[(j + (0 if sg > 0 else 3)) % 6], 0.55), at + Vector3(-0.98, 6.2, 5.2 * sg), -PI * 0.5, j + sg, 1.0)
	# columnata de la arena: rodea todo menos el lado de la cámara
	for j in 16:
		var a := lerpf(PI * 0.96, PI * 2.04, j / 15.0)
		var p := CloudMap.ARENA + Vector2.from_angle(a) * (CloudMap.ARENA_R - 0.7)
		_put(CloudModels.column() if j % 4 != 2 else CloudModels.stub(j % 4), Transform3D(_turn(-a), Vector3(p.x, 0, p.y)))
		if j % 4 == 0:
			_cloth(CloudModels.drape(1.1, 4.6, CloudModels.CLOTHS[(j / 4) % 6], 0.6), Vector3(p.x, 5.9, p.y) - Vector3(cos(a), 0, sin(a)) * 0.95, -a - PI * 0.5, j, 1.0)

func _cloth(m: Mesh, at: Vector3, yaw: float, phase: float, sign_: float) -> MeshInstance3D:
	var n := _put(m, Transform3D(Basis(Vector3.UP, yaw), at), self, 260.0)
	n.set_instance_shader_parameter("cloth", Vector4(1.0, sign_, phase * 1.7, 0.0))
	n.extra_cull_margin = 3.0
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return n

func _tree(p: Vector3, v: int, s: float, bark: Material, crown: Material, far := 0.0) -> void:
	var parts := CineKit.young(v % 4)
	var t := Transform3D(_turn(v * 1.9, s), p)
	_put(parts[0], t, self, far).material_override = bark
	var top := _put(parts[1], t, self, far)
	top.material_override = crown
	top.extra_cull_margin = 1.0
	top.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func _gardens() -> void:
	var bark := _keep(CineKit.solid("bark", 0.4, Color(0.92, 0.86, 0.80)))
	bark.set_shader_parameter("yields", 1.0)
	var crown := _keep(CloudModels.crown())
	var i := 0
	for q in CloudMap.solids():
		if q[3] == "tree":
			_tree(Vector3(q[0].x, q[4] - 0.1, q[0].y), i, 0.95 + 0.12 * (i % 3), bark, crown)
		i += 1
	var grass := {}
	for kind in [["grass", 40.0, Vector2(1.9, 3.1), 12.0, [1, 2, 3, 4]], ["celandine", 34.0, Vector2(1.8, 2.7), 1.8, [0, 1, 3]], ["periwinkle", 34.0, Vector2(2.0, 3.0), 1.5, [1, 2]], ["fern", 60.0, Vector2(0.8, 1.4), 0.22, [0, 1, 2, 3]], ["reed", 34.0, Vector2(1.2, 2.0), 0.35, [0, 2]]]:
		var mat := _keep(CineKit.plant(kind[0], kind[1]))
		mat.set_shader_parameter("yields", 0.0)
		mat.set_shader_parameter("tint", mat.get_shader_parameter("tint") * 1.5)  # a contraluz quedaba como pimienta
		_lawns.append(mat)
		grass[kind[0]] = mat
		for k in CloudMap.ISLES.size() - 1:
			var isle: Array = CloudMap.ISLES[k]
			var garden: bool = isle[3] == "garden"
			if isle[3] == "plaza" or (k >= 24 and k < 36):
				continue
			var lots := {}
			for j in int(PI * isle[2] * isle[2] * kind[3] * (1.0 if garden else 0.22)):
				var a := _rng.randf() * TAU
				var t := sqrt(_rng.randf())
				if not garden:
					t = _rng.randf_range(0.86, 0.985)  # en las ruinas crece en los bordes
				var p: Vector2 = isle[0] + Vector2.from_angle(a) * CloudMap.rim(k, a) * minf(t, 0.985)
				var clump := smoothstep(-0.18, 0.18, CloudMap.n(p.x * 2.6 + kind[1] * 9.0, p.y * 2.6))
				if _rng.randf() > (clump if kind[0] != "grass" else 0.35 + 0.65 * clump) or _bare(p):
					continue
				var mi: int = kind[4][_rng.randi() % kind[4].size()]
				if not lots.has(mi):
					lots[mi] = []
				lots[mi].append(Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(kind[2].x, kind[2].y) * (1.0 if garden else 0.7)), _at(p, -0.03)))
			for mi in lots:
				_lot(CineKit.mesh(kind[0], mi), mat, lots[mi], kind[1] + isle[2], kind[0] == "fern")
	# enredaderas que cuelgan y agua que cae
	var stem := _keep(CineKit.solid("bark", 0.6, Color(0.7, 0.8, 0.5)))
	stem.set_shader_parameter("yields", 0.0)
	var leaf := _keep(CloudModels.crown())
	leaf.set_shader_parameter("yields", 0.0)
	leaf.set_shader_parameter("hang", 1.0)
	for k in CloudMap.ISLES.size() - 1:
		var isle: Array = CloudMap.ISLES[k]
		var many := int(isle[2] * (1.5 if isle[3] == "garden" else 0.8))
		for j in many:
			var a := TAU * (j + _rng.randf()) / many
			var p: Vector2 = isle[0] + Vector2.from_angle(a) * (CloudMap.rim(k, a) + 0.05)
			var t := Transform3D(Basis(Vector3.UP, PI * 0.5 - a).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.15)), Vector3(p.x, CloudMap.top(k, p) - 0.05, p.y))
			var parts := CloudModels.vines(j % 4)
			_put(parts[0], t, self, 70.0).material_override = stem
			var n := _put(parts[1], t, self, 150.0)
			n.material_override = leaf
			n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for w in [[0, 1.9, 0], [3, 2.4, 0], [6, 2.9, 0], [13, 2.5, 1], [15, 2.2, 1], [19, 2.6, 0], [20, 2.3, 0], [21, 2.0, 0], [36, 2.4, 1], [2, 0.2, 0]]:
		var isle: Array = CloudMap.ISLES[w[0]]
		var p: Vector2 = isle[0] + Vector2.from_angle(w[1]) * (CloudMap.rim(w[0], w[1]) - 0.3)
		_cascade(Vector3(p.x, CloudMap.top(w[0], p), p.y), PI * 0.5 - w[1], w[2], 1.0)

func _cascade(at: Vector3, yaw: float, v: int, s: float) -> void:
	var n := _put(CloudModels.waterfall(v), Transform3D(_turn(yaw, s), at))
	n.extra_cull_margin = 4.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

## Lugares que quedan sin plantas: losas, pies de las cosas y por donde más se camina.
func _bare(p: Vector2) -> bool:
	for q in CloudMap.near(p.x):
		if p.distance_to(q[0]) < q[1] + 0.25:
			return true
	for c in CloudMap.CHASMS.size():
		for side in 2:
			for k in 3:
				if p.distance_to(CloudMap.plates(c, side)[k]) < 1.9:
					return true
	return false

func _lot(m: Mesh, mat: Material, list: Array, far: float, shade: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.visibility_range_end = far
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_plants.append(mi)

## Isla con palacio, a lo lejos.
func _palace(at: Vector3, v: int, s: float, yaw: float) -> void:
	_put(CloudModels.loose(1), Transform3D(_turn(yaw, 3.3 * s), at + Vector3(0, -1.6 * s, 0)))
	_put(CloudModels.citadel(v), Transform3D(_turn(yaw * 1.7, s), at))
	for i in 3:
		var a := 2.0 + i * 0.55
		_cascade(at + Vector3(cos(a), -0.05, sin(a)) * 31.5 * s, PI * 0.5 - a, 1, 2.0 * s)

func _far() -> void:
	# del lado hacia donde mira la cámara: siempre hay algo a dónde querer llegar
	_palace(Vector3(118, 2, -128), 0, 1.0, 0.4)
	_palace(Vector3(300, 14, -190), 1, 1.35, 1.2)
	_palace(Vector3(455, 6, -140), 2, 1.0, 2.2)
	_palace(Vector3(620, 22, -120), 0, 1.5, 3.1)
	_palace(Vector3(1560, 6, -190), 1, 1.5, 0.8)
	_palace(Vector3(1400, 0, -150), 2, 1.0, 1.9)
	for x0 in [-40.0, 1380.0]:
		var x: float = x0
		while x < (640.0 if x0 < 0.0 else 1640.0):
			for band in 2:
				var z := -_rng.randf_range(42, 78) if band == 0 else -_rng.randf_range(90, 240)
				var s := _rng.randf_range(0.7, 1.5) * (1.0 if band == 0 else 2.0)
				_loose(Vector3(x + _rng.randf_range(-12, 12), _rng.randf_range(-9, 15), z), s, _rng.randi() % 4)
			if _rng.randf() < 0.4:
				_loose(Vector3(x, _rng.randf_range(-12, -4), _rng.randf_range(38, 60)), _rng.randf_range(0.7, 1.2), _rng.randi() % 4)
			x += 27.0

func _loose(at: Vector3, s: float, v: int) -> void:
	var yaw := _rng.randf() * TAU
	_put(CloudModels.loose(v), Transform3D(_turn(yaw, s), at), self, 520.0)
	var r: float = [7.0, 10.0, 5.0, 13.0][v] * s
	for i in 1 + v % 3:
		var p := at + Vector3(cos(i * 2.2 + yaw), 0, sin(i * 2.2 + yaw)) * r * 0.45
		if (i + v) % 2 == 0:
			_put(CloudModels.column() if i == 0 else CloudModels.stub(i), Transform3D(_turn(i, s), p), self, 300.0)
		else:
			_free_tree(p, i + v, s * 1.1)
	if v % 2 == 1:
		var a := 2.5 + 0.5 * sin(yaw)
		_cascade(at + Vector3(cos(a), -0.02, sin(a)) * r * 0.97, PI * 0.5 - a, 0, s * 1.2)

var _bark_far: ShaderMaterial
var _crown_far: ShaderMaterial
func _free_tree(p: Vector3, v: int, s: float) -> void:
	if _bark_far == null:
		_bark_far = CineKit.solid("bark", 0.4, Color(0.92, 0.86, 0.80))
		_crown_far = CloudModels.crown()
		for m in [_bark_far, _crown_far]:
			m.set_shader_parameter("yields", 0.0)
			m.set_shader_parameter("bloom_x", BLOOM_ALL)
	_tree(p, v, s, _bark_far, _crown_far, 260.0)

func _gates_of_ink() -> void:
	for x in CloudMap.GATES:
		var g := Node3D.new()
		g.position = _at(Vector2(x, 0)) if x < 490.0 else Vector3(x, 17.0, 0)
		add_child(g)
		var row := []
		for j in 3:
			row.append(_veil(g, Vector3(-0.7 + j * 0.7, 3.6, 0), Vector2(11.0 - j, 10.0), j * 0.37))
		_gates.append(g)
		_gate_open.append(0.0)
		_veils.append(row)
		g.visible = x < 490.0
	for j in 4:
		_wall.append(_veil(self, Vector3.ZERO, Vector2(74.0, 60.0), j * 0.29))

func _veil(parent: Node3D, at: Vector3, size: Vector2, phase: float) -> MeshInstance3D:
	var n := _put(CloudModels.veil(), Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(size.x, size.y, 1.0)), at), parent)
	n.set_instance_shader_parameter("veil", Vector4(1.0, phase, 0, 0))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	n.extra_cull_margin = 2.0
	n.sorting_offset = -phase
	return n

func _flight() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 66
	var total := AdventureBase.FLY_LENGTH as float
	var keep := _rng
	_rng = r
	var d := -160.0
	while d < total + 700.0:
		var t := d / total
		for sg in [-1.0, 1.0]:
			var ruins := t > 0.28 and t < 0.64  # avenida de columnas
			if ruins:
				for q in 2:
					var n := _put(CloudModels.giant(r.randi() % 3), Transform3D(_turn(r.randf() * TAU, r.randf_range(0.9, 1.5)), FLIGHT + Vector3(sg * (32.0 + q * 34.0 + r.randf_range(-3, 6)), -44.0 - q * 6.0, -d - q * 21.0)), self, 620.0)
					n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if q == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_loose_far(FLIGHT + Vector3(sg * r.randf_range(44, 120), r.randf_range(-20, 20), -d), r.randf_range(1.0, 2.6), r.randi() % 4)
		d += 52.0
	for q in [[0.06, -1.0, 0], [0.20, 1.0, 2], [0.36, -1.0, 1], [0.52, 1.0, 0], [0.68, -1.0, 2], [0.82, 1.0, 1], [1.05, -0.2, 1]]:
		_palace(FLIGHT + Vector3(q[1] * 130.0, -6.0, -q[0] * total - 200.0), q[2], 1.2, q[0] * 9.0)
	_rng = keep
	var low := PlaneMesh.new()
	low.size = Vector2(1500, 1500)
	low.subdivide_width = 90
	low.subdivide_depth = 90
	_clouds.mesh = low
	_clouds.material_override = _shade("cloudsea")
	var roof := PlaneMesh.new()
	roof.size = Vector2(9000, 9000)
	_volume.mesh = roof
	_volume.material_override = CloudModels.shader("cloud_volume", {"puff_tex": AdventureLook.puffs(), "sun_dir": SUN.normalized()})
	for n in [_clouds, _volume]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(n)

func _loose_far(at: Vector3, s: float, v: int) -> void:
	_loose(at, s, v)

# ---------------------------------------------------------------- el final

## Los seis cristales, cada uno con el color de su capítulo. Si alguno no está, usa el de su recuerdo.
static func tones() -> Array:
	var out := []
	var list := AdventureChapters.all()
	for i in AdventureChapters.CRYSTALS:
		var last: bool = i == AdventureChapters.CRYSTALS - 1
		out.append(list[-1].crystal if last else (list[i].crystal if i < list.size() - 1 else CloudModels.HUES[i % 5]))
	return out

func _finale() -> void:
	for c in tones():
		var n := _put(AdventureModels.crystal(c), Transform3D(_turn(0.0, 1.5), Vector3.ZERO))
		n.visible = false
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var l := OmniLight3D.new()
		l.light_color = c
		l.light_energy = 2.4
		l.omni_range = 9.0
		l.position.y = 1.0
		n.add_child(l)
		_six.append(n)
		_pools.append(CrystalKit.pool(self, Vector3(0, -99, 0), 3.4, c, 0.0))

func crystal_at(i: int, t: float) -> Vector3:
	var a := TAU * i / _six.size() + t * 0.25 - PI * 0.5
	var up := smoothstep(0.0, 1.6, t - i * 0.55)
	return Vector3(CloudMap.ARENA.x + cos(a) * CRYSTAL_R, lerpf(-2.5, 3.4, up) + 0.35 * sin(t * 1.4 + i), CloudMap.ARENA.y + sin(a) * CRYSTAL_R)

func show_crystal(t: float) -> void:
	for i in _six.size():
		_six[i].visible = t > i * 0.55
		_six[i].position = crystal_at(i, t)
		_six[i].rotation.y = t * 0.45 + i  # despacio: así se ve cómo cambia la luz en cada cara
		var a := t - i * 0.55 - 0.9
		var pop := 1.0 + 0.30 * exp(-3.2 * maxf(a, 0.0)) * sin(maxf(a, 0.0) * 13.0)  # rebota al prenderse
		_six[i].scale = Vector3.ONE * 1.5 * maxf(0.02, smoothstep(-0.9, -0.1, a)) * Vector3(1.0 / sqrt(pop), pop, 1.0 / sqrt(pop))
		CrystalKit.react(_six[i], smoothstep(0.0, 1.0, a) * 0.5, clampf(a / 1.1, 0.0, 1.0), exp(-3.0 * absf(a - 1.1)) * 0.9, i * 1.05)
		(_six[i].get_child(0) as OmniLight3D).light_energy = 2.4 * smoothstep(0.0, 1.0, a)
		var under: Variant = _six[i].position
		_pools[i].position = CloudMap.ground(Vector2(under.x, under.z), 0.2)
		_pools[i].emission_energy = 1.3 * smoothstep(0.2, 1.4, a)
	var all := t - _six.size() * 0.55 - 1.4
	CrystalKit.ripple(Vector3(CloudMap.ARENA.x, 2.0, CloudMap.ARENA.y), all * 9.0 if all > 0.0 and all < 6.0 else -1.0, Color("fff2c8"))  # con los seis: una ola los recorre juntos

# ---------------------------------------------------------------- cada cuadro

func update(dt: float, cam: Vector3, focus: float) -> void:
	CrystalKit.tune(self)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("bloom_x", bloom)
		m.set_shader_parameter("breeze", breeze)
		m.set_shader_parameter("gale", gale)
		m.set_shader_parameter("focus_depth", focus)
		m.set_shader_parameter("ink_x", ink_x)
		m.set_shader_parameter("fade6", fade)
	for i in _gates.size():
		if _gate_open[i] > 0.0 and _gates[i].visible:
			_gate_open[i] += dt * 0.7
			for n in _veils[i]:
				n.set_instance_shader_parameter("veil", Vector4(1.0 - smoothstep(1.0, 2.0, _gate_open[i]), 0.3, 0, 0))
			_gates[i].visible = _gate_open[i] < 2.0
	for j in _wall.size():
		_wall[j].visible = ink_x > 300.0
		_wall[j].position = Vector3(ink_x - j * 1.6, 8.0, 0.0)
	var up := FLIGHT.y - 17.0 if cam.x > 2500.0 else (-9.0 if cam.x > 1300.0 else CloudMap.SEA + clampf(cam.x / 480.0, 0.0, 1.0) * 14.0)
	_volume.position = Vector3(cam.x, up, cam.z)
	_clouds.position = Vector3(cam.x, up - 20.0, cam.z)

func open_gate(i: int, now := false) -> void:
	_gate_open[i] = 2.0 if now else maxf(_gate_open[i], 1.0)
	if now:
		_gates[i].visible = false

## "dawn" las islas · "ink" el camino que se borra · "sky" vuelo · "oblivion" con el Olvido · "day" el final
func mood(name: String, k: float) -> void:
	var m: Array = {
		"dawn": [4.4, 0.72, 0.0017, Color(0.76, 0.62, 0.68), 0.0, 1.0],
		"ink": [3.2, 0.60, 0.0040, Color(0.56, 0.46, 0.62), 0.45, 0.75],
		"sky": [4.2, 0.80, 0.0013, Color(0.78, 0.63, 0.68), 0.0, 1.0],
		"oblivion": [2.7, 0.55, 0.0042, Color(0.48, 0.42, 0.58), 0.60, 0.62],
		"day": [3.7, 0.72, 0.0012, Color(0.72, 0.64, 0.72), 0.0, 1.0],
	}[name]
	sun.light_energy = lerpf(sun.light_energy, m[0], k)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, m[1], k)
	env.fog_density = lerpf(env.fog_density, m[2], k)
	env.fog_light_color = env.fog_light_color.lerp(m[3], k)
	_dim = lerpf(_dim, m[4], k)
	env.background_energy_multiplier = lerpf(env.background_energy_multiplier, m[5], k)
	env.fog_light_energy = lerpf(0.50, 0.46, _dim)
	if absf(_dim - _dim_sky) > 0.01:  # tocar el cielo obliga a recalcular su luz
		_dim_sky = _dim
		_air.set_shader_parameter("dark", _dim)
	_volume.material_override.set_shader_parameter("dark", _dim)
	_clouds.material_override.set_shader_parameter("dark", _dim)
	_volume.visible = _level >= 2
	_clouds.visible = _level < 2
	if name != _place:
		_place = name
		env.sdfgi_enabled = _ultra and name in ["dawn", "ink"]

func set_quality(level: int) -> void:
	_ultra = level >= 3
	CrystalKit.set_quality(level)
	_level = level
	_place = ""
	env.sdfgi_enabled = false
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.3
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.4
	env.sdfgi_energy = 1.0
	env.volumetric_fog_enabled = level >= 1
	env.ssao_enabled = level >= 1
	env.ssil_enabled = _ultra
	env.ssil_intensity = 0.7
	_eye.dof_blur_far_enabled = false  # el paisaje se mira, y el puente de luz (transparente) salía borroneado
	sun.shadow_enabled = level >= 1
	_volume.material_override.set_shader_parameter("steps", 56 if _ultra else 40)
	for p: MultiMeshInstance3D in _plants:
		p.multimesh.visible_instance_count = int(p.multimesh.instance_count * THICK[level])

func set_focus(distance: float) -> void:
	_eye.dof_blur_far_distance = distance + 60.0
	_eye.dof_blur_far_transition = 260.0
	_eye.dof_blur_amount = 0.022
