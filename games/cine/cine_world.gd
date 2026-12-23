## El bosque de cine: el mismo lugar y las mismas reglas que el bosque del capítulo 1, con
## suelo, rocas, troncos y plantas escaneados (Poly Haven, CC0) y luz a contraluz entre la bruma.
class_name CineWorld
extends AdventureWorld

const X0 := 62.0
const X1 := 178.0
const PLANT_TILE := 12.0
const THICK := [0.35, 0.55, 0.8, 1.0]  # cuántas plantas según la calidad

var _solid_mats: Array = []
var _plants: Array = []  # MultiMeshInstance3D
var _canopy: ShaderMaterial
var _bark_mat: ShaderMaterial
var _fill := DirectionalLight3D.new()
var post_mat: ShaderMaterial

func build() -> void:
	_rng.seed = 21
	ValleyMap.furnish(_furniture())
	_bark_mat = _keep(CineKit.solid("bark", 0.62, Color(0.80, 0.76, 0.70)))
	_bark_mat.set_shader_parameter("painted", 1.0)
	_canopy = _keep(CineKit.canopy())
	_sky()
	_ground(X0 - 26.0, X1 + 40.0, -92.0, 66.0, 1.0)
	_trees()
	_stones()
	_wood()
	_greens()
	_camp()
	for i in ValleyMap.GATES.size():  # acá el final del camino es una pared de roca
		_gates.append(Node3D.new())
		_gate_open.append(0.0)
	update(0.0, Vector3.ZERO, 8.0)

func _exit_tree() -> void:
	ValleyMap.furnish([])
	for g: Node3D in _gates:
		g.queue_free()

func _keep(m: ShaderMaterial) -> ShaderMaterial:
	_mats.append(m)
	return m

## Árboles y rocas grandes en la mitad que en el capítulo 1 es prado.
func _furniture() -> Array:
	ValleyMap.furnish([])
	var out := []
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for i in 420:
		var p := Vector2(r.randf_range(86, 149), r.randf_range(-24, 24))
		var rock := i % 3 == 0
		var free := absf(p.y - ValleyMap.path_z(p.x)) > (5.0 if rock else 5.8) and p.distance_to(ValleyMap.FIRE) > 9.0
		for q in ValleyMap.LANTERNS + [Vector2(129, -7)]:
			free = free and p.distance_to(q) > 5.2
		for q in ValleyMap.solids() + out:
			free = free and p.distance_to(q[0]) > (5.2 if rock else 8.0)
		if free:
			out.append([p, 1.75 if rock else 1.25, 40.0, "trunk", "rock" if rock else "tree"])
	return out

func _sky() -> void:
	var pan := PanoramaSkyMaterial.new()
	pan.panorama = load("res://games/cine/sky/bosque.hdr")
	pan.energy_multiplier = 0.9
	var sky := Sky.new()
	sky.sky_material = pan
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.sky_rotation.y = 2.2
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.25
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.40, 0.56, 0.62)
	env.fog_light_energy = 0.5
	env.fog_sun_scatter = 0.35
	env.fog_density = 0.0065
	env.fog_height = 3.5
	env.fog_height_density = 0.012
	env.fog_sky_affect = 0.75
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.016
	env.volumetric_fog_albedo = Color(0.95, 0.93, 0.86)
	env.volumetric_fog_anisotropy = 0.62  # más brillo mirando al sol: los rayos
	env.volumetric_fog_length = 72.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_sky_affect = 0.6
	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.16
	env.adjustment_contrast = 1.18
	var we := WorldEnvironment.new()
	we.environment = env
	we.camera_attributes = _eye
	add_child(we)
	sun.light_color = Color(1.0, 0.80, 0.54)
	sun.light_energy = 5.2
	sun.light_angular_distance = 0.6
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_split_1 = 0.10
	sun.directional_shadow_split_2 = 0.25
	sun.directional_shadow_split_3 = 0.52
	sun.directional_shadow_blend_splits = true
	sun.light_volumetric_fog_energy = 1.7
	add_child(sun)
	sun.look_at_from_position(Vector3(0.62, 0.72, -0.52), Vector3.ZERO)  # de frente a la cámara
	_fill.light_color = Color(0.62, 0.76, 1.0)
	_fill.light_energy = 0.35
	_fill.light_volumetric_fog_energy = 0.0
	_fill.shadow_enabled = false
	_fill.light_specular = 0.2
	add_child(_fill)
	_fill.look_at_from_position(Vector3(-0.7, 0.6, 0.6), Vector3.ZERO)

func _ground(x0: float, x1: float, z0: float, z1: float, step: float) -> void:
	var mat := _keep(CineKit.ground())
	var x := x0
	while x < x1:
		_grid(x, minf(x + 31.0, x1), z0, z1, step, ValleyMap.height, func(px: float, _y: float, pz: float) -> Color:
			var way := smoothstep(2.7, 0.7, absf(pz - ValleyMap.path_z(px)))
			way = maxf(way, smoothstep(6.0, 2.5, Vector2(px, pz).distance_to(ValleyMap.FIRE)))
			for q in ValleyMap.LANTERNS:
				way = maxf(way, 0.75 * smoothstep(3.0, 1.0, Vector2(px, pz).distance_to(q)))
			return Color(way, 0, 0), mat)
		x += 31.0

func _solid_put(m: Mesh, mat: Material, t: Transform3D, far := 0.0) -> MeshInstance3D:
	var mi := _put(m, t, self, far)
	mi.material_override = mat
	return mi

func _tree(parts: Array, t: Transform3D) -> void:
	_solid_put(parts[0], _bark_mat, t)
	var top := _solid_put(parts[1], _canopy, t)
	top.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	top.extra_cull_margin = 1.0

func _trees() -> void:
	var i := 0
	for q in ValleyMap.solids():
		if q[3] == "trunk" and q[0].x < X1 and (q.size() < 5 or q[4] == "tree"):
			_tree(CineKit.giant(i % 4), Transform3D(_turn(i * 1.7, 0.94 + 0.05 * (i % 4)), _at(q[0], -0.1)))
		i += 1
	var spots := []
	for j in 700:  # el bosque sigue afuera de donde se camina
		var p := Vector2(_rng.randf_range(X0 - 20.0, X1 + 34.0), _rng.randf_range(-74, 52))
		if absf(p.y) < 27.0 and p.x > 80.0 and p.x < 155.0:
			continue
		var gap := 6.5
		if spots.any(func(s): return s.distance_to(p) < gap):
			continue
		spots.append(p)
		if j % 5 < 3:
			_tree(CineKit.giant(j % 4), Transform3D(_turn(j, _rng.randf_range(0.85, 1.25)), _at(p, -0.2)))
		else:
			_tree(CineKit.young(j % 4), Transform3D(_turn(j, _rng.randf_range(0.9, 1.6)), _at(p, -0.1)))
	for j in 60:  # árboles jóvenes pegados a los gigantes, donde no se pasa
		var p := Vector2(_rng.randf_range(88, 150), _rng.randf_range(-25, 25))
		if absf(p.y - ValleyMap.path_z(p.x)) > 12.0 and _near_trunk(p, 1.6, 3.2) and not _busy(p, 1.5):
			_tree(CineKit.young(j % 4), Transform3D(_turn(j, _rng.randf_range(0.5, 0.85)), _at(p, -0.1)))

func _near_trunk(p: Vector2, from: float, to: float) -> bool:
	for q in ValleyMap.near(p.x):
		var d: float = p.distance_to(q[0])
		if q[3] == "trunk" and d > from and d < to:
			return true
	return false

func _stones() -> void:
	var a := _keep(CineKit.solid("rocks_a", 0.72, Color(0.80, 0.82, 0.84)))
	var b := _keep(CineKit.solid("rocks_b", 0.60, Color(0.88, 0.90, 0.92)))
	b.set_shader_parameter("yields", 0.0)
	_solid_mats = [a, b]
	var i := 0
	for q in ValleyMap.solids():
		if q[0].x > X1:
			continue
		if q.size() > 4 and q[4] == "rock":
			_solid_put(CineKit.mesh("rocks_a", i % 6), a, Transform3D(_turn(i * 2.1, _rng.randf_range(1.25, 1.5)), _at(q[0], -0.25)))
			for k in 3:
				var s: Vector2 = q[0] + Vector2.from_angle(i + k * 2.2) * _rng.randf_range(1.7, 2.3)
				_solid_put(CineKit.mesh("rocks_b", (i + k) % 7), b, Transform3D(_turn(k * 2.0 + i, _rng.randf_range(0.35, 0.7)), _at(s, -0.12)), 60.0)
		elif q[3] == "rock":  # la que se escala para llegar al farol: tapa pareja a la altura de las reglas
			_solid_put(CineKit.mesh("rocks_a", 4), a, Transform3D(Basis(Vector3.UP, 0.4).scaled(Vector3(2.9, q[2] / 1.12, 1.8)), _at(q[0], -0.12)))
		i += 1
	for wall_x in [79.5, 155.0]:  # paredes de roca que cierran el bosque
		var z := -29.0
		while z < 30.0:
			var big := _rng.randf_range(2.3, 3.4)
			_solid_put(CineKit.mesh("rocks_a", _rng.randi() % 6), a, Transform3D(_turn(_rng.randf() * TAU, big), _at(Vector2(wall_x + _rng.randf_range(-0.8, 0.8), z), -0.6)))
			z += big * 1.25
	for j in 170:
		var p := Vector2(_rng.randf_range(82, 153), _rng.randf_range(-27, 27))
		if _busy(p, 1.8) or absf(p.y - ValleyMap.path_z(p.x)) < 2.4:
			continue
		_solid_put(CineKit.mesh("rocks_b", j % 7), b, Transform3D(_turn(j * 1.3, _rng.randf_range(0.12, 0.42)), _at(p, -0.06)), 45.0)

func _wood() -> void:
	var log_ := _keep(CineKit.solid("log", 0.80, Color(0.92, 0.88, 0.82)))
	post_mat = log_
	var twig := _keep(CineKit.solid("twigs", 0.25))
	log_.set_shader_parameter("yields", 0.0)
	twig.set_shader_parameter("yields", 0.0)
	for i in 90:
		var p := Vector2(_rng.randf_range(84, 152), _rng.randf_range(-26, 26))
		if absf(p.y - ValleyMap.path_z(p.x)) < 6.0 or not _near_trunk(p, 2.0, 3.6):
			continue
		var s := _rng.randf_range(1.0, 1.7)
		var t := Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.FORWARD, _rng.randf_range(-0.05, 0.05))
		_solid_put(CineKit.mesh("log", 0), log_, Transform3D(t.scaled(Vector3.ONE * s), _at(p, 0.02)), 70.0)
	for i in 260:
		var p := Vector2(_rng.randf_range(82, 153), _rng.randf_range(-26, 26))
		_solid_put(CineKit.mesh("twigs", i % 3), twig, Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.7, 1.4)), _at(p, -0.02)), 28.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Siembra plantas por baldosas. `where` devuelve 0..1: qué tan probable es que crezca ahí.
func _sow(kind: String, count: int, size: Vector2, far: float, where: Callable, only: Array = []) -> void:
	var mat := _keep(CineKit.plant(kind, far))
	mat.set_shader_parameter("yields", 0.0)
	_lawns.append(mat)
	var tiles := {}
	var kinds: Array = only if not only.is_empty() else range(CineKit.PLANTS[kind][0])
	for i in count:
		var p := Vector2(_rng.randf_range(78.0, 158.0), _rng.randf_range(-29, 29))
		if _rng.randf() > where.call(p):
			continue
		var h := 0.4
		var up := Vector3(ValleyMap.height(p.x - h, p.y) - ValleyMap.height(p.x + h, p.y), 2.0 * h, ValleyMap.height(p.x, p.y - h) - ValleyMap.height(p.x, p.y + h)).normalized()
		var b := Basis(Quaternion(Vector3.UP, up)) * _turn(_rng.randf() * TAU, _rng.randf_range(size.x, size.y))
		var key := Vector3i(int(floor(p.x / PLANT_TILE)), int(floor(p.y / PLANT_TILE)), kinds[_rng.randi() % kinds.size()])
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(Transform3D(b, _at(p, -0.02)))
	for key in tiles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = CineKit.mesh(kind, key.z)
		mm.instance_count = tiles[key].size()
		for i in tiles[key].size():
			mm.set_instance_transform(i, tiles[key][i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = far + PLANT_TILE
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind == "fern" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_plants.append(mi)

func _greens() -> void:
	var off := func(p: Vector2) -> float: return smoothstep(1.5, 3.4, absf(p.y - ValleyMap.path_z(p.x))) * smoothstep(3.6, 6.0, p.distance_to(ValleyMap.FIRE))
	var patch := func(p: Vector2, f: float, o: float) -> float: return smoothstep(-0.12, 0.22, ValleyMap._n(p.x * f + o, p.y * f - o))
	_sow("grass", 42000, Vector2(2.0, 3.4), 30.0, func(p: Vector2) -> float: return off.call(p) * (0.25 + 0.75 * patch.call(p, 3.0, 0.0)), [1, 2, 2, 3, 3, 4, 4])
	_sow("reed", 4200, Vector2(1.5, 2.6), 34.0, func(p: Vector2) -> float: return off.call(p) * patch.call(p, 2.4, 60.0), [0, 2])
	_sow("fern", 6500, Vector2(1.1, 2.2), 62.0, func(p: Vector2) -> float: return smoothstep(2.6, 4.6, absf(p.y - ValleyMap.path_z(p.x))) * smoothstep(4.0, 7.0, p.distance_to(ValleyMap.FIRE)) * maxf(0.75 if _near_trunk(p, 1.3, 3.4) else 0.0, 0.8 * patch.call(p, 2.0, 25.0)))
	_sow("weed", 4200, Vector2(1.5, 2.6), 22.0, func(p: Vector2) -> float: return 0.7 * smoothstep(0.9, 2.2, absf(p.y - ValleyMap.path_z(p.x))))
	_sow("celandine", 3000, Vector2(1.6, 2.4), 26.0, func(p: Vector2) -> float: return off.call(p) * patch.call(p, 3.6, 130.0), [0, 1, 3])
	_sow("periwinkle", 1500, Vector2(1.8, 2.8), 28.0, func(p: Vector2) -> float: return off.call(p) * patch.call(p, 3.0, 210.0) * 0.8, [1, 2])
	_sow("nettle", 700, Vector2(2.2, 3.4), 26.0, func(p: Vector2) -> float: return off.call(p) * (0.6 if _near_trunk(p, 1.4, 3.0) else 0.1))

func _camp() -> void:
	var b: Material = _solid_mats[1]
	for i in 11:
		var a := TAU * i / 11.0
		_solid_put(CineKit.mesh("rocks_b", i % 7), b, Transform3D(_turn(a * 3.0, 0.34), _at(ValleyMap.FIRE + Vector2.from_angle(a) * 1.35, -0.05)))
	var wood := _keep(CineKit.solid("log", 0.0, Color(0.42, 0.36, 0.32)))
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var t := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.72)
		_solid_put(CineKit.mesh("log", 0), wood, Transform3D(t.scaled(Vector3.ONE * 0.48), _at(ValleyMap.FIRE + Vector2.from_angle(a) * 0.42, 0.42)))
	var l := _glow(_at(ValleyMap.FIRE, 1.3), Color(1.0, 0.52, 0.20), 4.5, 15.0)
	l.shadow_enabled = true
	l.light_volumetric_fog_energy = 1.6

# ---------------------------------------------------------------- cada cuadro

func update(_dt: float, _cam: Vector3, focus: float) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("bloom_x", bloom)
		m.set_shader_parameter("breeze", breeze)
		m.set_shader_parameter("gale", gale)
		m.set_shader_parameter("focus_depth", focus)

func show_crystal(_t: float) -> void:
	pass

func open_gate(_i: int, _now := false) -> void:
	pass

## Un solo lugar: la luz se entibia a medida que el bosque despierta.
func mood(_name: String, k: float) -> void:
	var awake := smoothstep(86.0, 148.0, bloom)
	sun.light_energy = lerpf(sun.light_energy, lerpf(4.4, 5.8, awake), k)
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density, lerpf(0.0070, 0.0045, awake), k)

func set_quality(level: int) -> void:
	_ultra = level >= 3
	_level = level
	env.sdfgi_enabled = _ultra
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.45
	env.sdfgi_energy = 1.1
	env.volumetric_fog_enabled = level >= 1
	env.ssao_enabled = level >= 1
	env.ssil_enabled = _ultra
	env.ssil_intensity = 0.8
	_eye.dof_blur_far_enabled = level >= 2
	sun.shadow_enabled = true
	for p: MultiMeshInstance3D in _plants:
		p.multimesh.visible_instance_count = int(p.multimesh.instance_count * THICK[level])

func set_focus(distance: float) -> void:
	_eye.dof_blur_far_distance = distance + 9.0
	_eye.dof_blur_far_transition = 26.0
	_eye.dof_blur_amount = 0.07
	_eye.dof_blur_near_enabled = false
