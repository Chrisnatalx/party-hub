## El bosque de cine: el mismo lugar y las mismas reglas que el bosque del capítulo 1, con
## suelo, rocas, troncos y plantas escaneados (Poly Haven, CC0) y luz a contraluz entre la bruma.
class_name CineWorld
extends AdventureWorld

const X0 := 62.0
const X1 := 178.0
const PLANT_TILE := 12.0
const SUN := Vector3(0.62, 0.72, -0.52)  # de frente a la cámara: todo se ve a contraluz
const THICK := [0.35, 0.55, 0.8, 1.0]  # cuántas plantas según la calidad

var _solid_mats: Array = []
var _plants: Array = []  # MultiMeshInstance3D
var _canopy: ShaderMaterial
var _bark_mat: ShaderMaterial
var _fill := DirectionalLight3D.new()
var post_mat: ShaderMaterial
var life := CineLife.new()  # hojas, polvo, rayos, pájaros
var rug: ShaderMaterial  # material de las hojas tiradas
var _pools: Array = []  # charcos: [centro, radio, estirado, giro]
var _wakes: Array = []  # por persona: [dónde pisó por última vez, hace cuánto, fuerza]
var _fire: OmniLight3D
var _clock := 0.0
var _low: Array = []  # lo bajito: hace sombra sólo cerca de la cámara
var _turn_shadow := 0

func build() -> void:
	_rng.seed = 21
	ValleyMap.furnish(_furniture())
	_bark_mat = _keep(CineKit.solid("bark", 0.62, Color(0.80, 0.76, 0.70)))
	_bark_mat.set_shader_parameter("painted", 1.0)
	_canopy = _keep(CineKit.canopy())
	_sky()
	_puddles()
	_ground(X0 - 26.0, X1 + 40.0, -92.0, 66.0, 1.0)
	_trees()
	_stones()
	_wood()
	_greens()
	_floor()
	_camp()
	_air()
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
	env.ambient_light_color = Color(0.42, 0.60, 0.95)  # sombra fría contra sol cálido
	env.ambient_light_sky_contribution = 0.62
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.18
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.30, 0.50, 0.62)
	env.fog_light_energy = 0.5
	env.fog_sun_scatter = 0.10
	env.fog_density = 0.0048
	env.fog_height = 3.5
	env.fog_height_density = 0.012
	env.fog_sky_affect = 0.75
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.016
	env.volumetric_fog_albedo = Color(0.90, 0.93, 0.95)
	env.volumetric_fog_anisotropy = 0.72  # más brillo mirando al sol: los rayos
	env.volumetric_fog_length = 72.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_ambient_inject = 0.16
	env.volumetric_fog_sky_affect = 0.6
	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.16
	env.adjustment_contrast = 1.20
	var we := WorldEnvironment.new()
	we.environment = env
	we.camera_attributes = _eye
	add_child(we)
	sun.light_color = Color(1.0, 0.80, 0.54)
	sun.light_energy = 6.4
	sun.light_angular_distance = 0.3
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	sun.directional_shadow_max_distance = 80.0
	sun.directional_shadow_split_1 = 0.10
	sun.directional_shadow_split_2 = 0.25
	sun.directional_shadow_split_3 = 0.52
	sun.directional_shadow_blend_splits = true
	sun.light_volumetric_fog_energy = 0.9
	add_child(sun)
	sun.look_at_from_position(SUN, Vector3.ZERO)
	_fill.light_color = Color(0.62, 0.76, 1.0)
	_fill.light_energy = 0.30
	_fill.light_volumetric_fog_energy = 0.0
	_fill.shadow_enabled = false
	_fill.light_specular = 0.2
	add_child(_fill)
	_fill.look_at_from_position(Vector3(-0.7, 0.6, 0.6), Vector3.ZERO)

## Charcos en las huellas del sendero, nunca pegados a un farol o a un tronco.
func _puddles() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 31
	var x := 90.0
	while x < 151.0:
		var p := Vector2(x, ValleyMap.path_z(x) + r.randf_range(-1.7, 1.7))
		if not _busy(p, 1.6) and p.distance_to(ValleyMap.FIRE) > 4.5:
			_pools.append([p, r.randf_range(0.65, 1.35), r.randf_range(1.0, 1.7), r.randf() * PI])
		x += r.randf_range(3.2, 6.5)

func _pool(p: Vector2) -> float:
	var g := 0.0
	for q in _pools:
		var d: Vector2 = (p - q[0]).rotated(q[3])
		g = maxf(g, 1.0 - 0.5 * Vector2(d.x / q[2], d.y).length() / q[1])
	return g

## Lo que se ve del suelo: el terreno de las reglas con charcos hundidos y el sendero gastado.
func _dent(p: Vector2) -> float:
	return -0.07 * smoothstep(0.40, 0.72, _pool(p)) - 0.03 * smoothstep(1.6, 0.4, absf(absf(p.y - ValleyMap.path_z(p.x)) - 0.55))

func _ground(x0: float, x1: float, z0: float, z1: float, _step: float) -> void:
	var mat := _keep(CineKit.ground())
	_lawns.append(mat)
	var tint := func(px: float, _y: float, pz: float) -> Color:
		var p := Vector2(px, pz)
		var way := smoothstep(2.7, 0.7, absf(pz - ValleyMap.path_z(px)))
		way = maxf(way, smoothstep(6.0, 2.5, p.distance_to(ValleyMap.FIRE)))
		for q in ValleyMap.LANTERNS:
			way = maxf(way, 0.75 * smoothstep(3.0, 1.0, p.distance_to(q)))
		var shade := 0.0
		for q in ValleyMap.near(px):
			if q[3] == "trunk":
				shade = maxf(shade, smoothstep(2.6, 1.0, p.distance_to(q[0])))
		return Color(way, _pool(p), shade * 0.8)
	var near := func(px: float, pz: float) -> float: return ValleyMap.height(px, pz) + _dent(Vector2(px, pz))
	var x := 76.0
	while x < 160.0:  # donde se camina, con más detalle
		_grid(x, x + 21.0, -30.0, 30.0, 0.5, near, tint, mat)
		x += 21.0
	for q in [[x0, 76.0, z0, z1], [160.0, x1, z0, z1], [76.0, 160.0, z0, -30.0], [76.0, 160.0, 30.0, z1]]:
		_grid(q[0], q[1], q[2], q[3], 2.0, ValleyMap.height, tint, mat)
	for c in get_children():
		if c is MeshInstance3D and c.mesh and c.mesh.get_surface_count() > 0 and (c.mesh.surface_get_material(0) == mat or c.material_override == mat):
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Hojas caídas, piedritas, raíces que cruzan y hongos.
func _floor() -> void:
	var box := Rect2(X0, -32.0, 116.0, 64.0)
	rug = _keep(CineLife.leaf_mat(0, CineLife.ground_map(ValleyMap.height, box), box))
	_lawns.append(rug)
	_strew(CineProps.leaf(), rug, 15000, Vector2(0.085, 0.165), 25.0, 0.022, func(p: Vector2) -> float:
		var d := absf(p.y - ValleyMap.path_z(p.x))
		return clampf(0.16 + 0.75 * smoothstep(0.4, 2.2, d) * smoothstep(5.5, 2.6, d) + (0.7 if _near_trunk(p, 1.0, 3.6) else 0.0), 0.0, 1.0) * (0.35 + 0.65 * smoothstep(-0.2, 0.2, ValleyMap._n(p.x * 5.0, p.y * 5.0))))
	var grit := _keep(CineKit.solid("rocks_b", 0.10, Color(0.86, 0.80, 0.74)))
	grit.set_shader_parameter("yields", 0.0)
	_strew(CineProps.pebble(), grit, 2600, Vector2(0.025, 0.095), 24.0, -0.006, func(p: Vector2) -> float: return smoothstep(3.4, 0.6, absf(p.y - ValleyMap.path_z(p.x))) * 0.9 + 0.04)
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var list := []
	for q in ValleyMap.solids():
		var z := ValleyMap.path_z(q[0].x)
		var d := absf(q[0].y - z)
		if q[3] == "trunk" and q[0].x > 82.0 and q[0].x < 153.0 and d < 12.0 and (q.size() < 5 or q[4] == "tree"):
			for i in 2:
				var side := signf(z - q[0].y)
				var a: Vector2 = q[0] + Vector2(r.randf_range(-0.5, 0.5), side * 0.8)
				list.append([a, a + Vector2(r.randf_range(-2.6, 2.6), side * minf(r.randf_range(2.8, 6.0), d + 1.0)), r.randf() * 6.0])
	if not list.is_empty():
		var roots := _solid_put(CineProps.roots(list, ValleyMap.height), _bark_mat, Transform3D.IDENTITY)
		roots.name = "Raices"
	var fungus := CineProps.soft()
	_mats.append(fungus)
	for q in ValleyMap.solids():
		if q[3] == "bounce" and q[0].x > 82.0 and q[0].x < 153.0:
			_solid_put(CineProps.bouncer(), fungus, Transform3D(_turn(0.5), _at(q[0], -0.06)))
	for i in 420:
		var p := Vector2(r.randf_range(84, 152), r.randf_range(-24, 24))
		if _near_trunk(p, 1.35, 2.1) or (absf(p.y - ValleyMap.path_z(p.x)) > 2.4 and absf(p.y - ValleyMap.path_z(p.x)) < 4.0 and i % 5 == 0):
			var fun := _solid_put(CineProps.cluster(i % 3), fungus, Transform3D(_turn(i, r.randf_range(0.9, 1.7)), _at(p, -0.01)), 30.0)
			_lowly(fun, fun.position)

## Desparrama algo chico por baldosas, acostado sobre el terreno.
func _strew(m: Mesh, mat: Material, count: int, size: Vector2, far: float, lift: float, where: Callable) -> void:
	var tiles := {}
	for i in count:
		var p := Vector2(_rng.randf_range(80.0, 156.0), _rng.randf_range(-20, 20))
		if _rng.randf() > where.call(p):
			continue
		var h := 0.3
		var up := Vector3(ValleyMap.height(p.x - h, p.y) - ValleyMap.height(p.x + h, p.y), 2.0 * h, ValleyMap.height(p.x, p.y - h) - ValleyMap.height(p.x, p.y + h)).normalized()
		var b := Basis(Quaternion(Vector3.UP, up)) * _turn(_rng.randf() * TAU, 1.0) * Basis(Vector3.RIGHT, _rng.randf_range(-0.25, 0.25))
		var key := Vector2i(int(floor(p.x / PLANT_TILE)), int(floor(p.y / PLANT_TILE)))
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(Transform3D(b.scaled(Vector3.ONE * lerpf(size.x, size.y, pow(_rng.randf(), 1.6))), _at(p, _dent(p) + lift)))
	for key in tiles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = m
		mm.instance_count = tiles[key].size()
		for i in tiles[key].size():
			mm.set_instance_transform(i, tiles[key][i])
			mm.set_instance_custom_data(i, Color(_rng.randi() % 8, _rng.randf(), 0, 0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = far + PLANT_TILE * 0.7
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_plants.append(mi)

## Hojas que caen, polvo, rayos y pájaros.
func _air() -> void:
	var sunny := []
	var r := RandomNumberGenerator.new()
	r.seed = 14
	for i in 90:
		var p := Vector2(r.randf_range(82, 172), r.randf_range(-30, 22))
		if sunny.size() < 46 and not sunny.any(func(q): return Vector2(q.x, q.z).distance_to(p) < 5.5):
			sunny.append(_at(p, -0.4))
	add_child(life)
	life.setup(ValleyMap.height, Rect2(X0, -32.0, 116.0, 64.0), sunny, SUN)
	_mats.append_array(life.mats)
	_lawns.append_array(life.mats)

func _solid_put(m: Mesh, mat: Material, t: Transform3D, far := 0.0) -> MeshInstance3D:
	var mi := _put(m, t, self, far)
	mi.material_override = mat
	mi.lod_bias = 0.4  # el relieve lo ponen las texturas: con menos puntas no se nota
	return mi

## Piedras chicas, helechos y ramas lejos de la cámara: su sombra mide menos que un punto de la imagen.
func _short_shadows(cam: Vector3) -> void:
	for i in mini(48, _low.size()):
		_turn_shadow = (_turn_shadow + 1) % _low.size()
		var n: GeometryInstance3D = _low[_turn_shadow][0]
		var on := cam.distance_to(_low[_turn_shadow][1]) < 23.0
		if on != (n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON):
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _lowly(n: GeometryInstance3D, at: Vector3) -> void:
	_low.append([n, at])
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Cerca, la copa con todas sus ramitas; lejos y para la sombra, una con muchas menos.
func _tree(parts: Array, t: Transform3D, near := 34.0, end := 0.0) -> void:
	_solid_put(parts[0], _bark_mat, t, end).lod_bias = 0.28
	for i in 3:
		var top := _solid_put(parts[1 if i == 0 else 2], _canopy, t, near if i != 1 else end)
		top.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		top.extra_cull_margin = 1.0
		if i == 1:
			top.visibility_range_begin = near
		else:
			top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if i == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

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
			_tree(CineKit.young(j % 4), Transform3D(_turn(j, _rng.randf_range(0.5, 0.85)), _at(p, -0.1)), 26.0)
	for j in 260:  # arbustos: el verde de media distancia
		var p := Vector2(_rng.randf_range(84, 154), _rng.randf_range(-27, 27))
		if absf(p.y - ValleyMap.path_z(p.x)) > 4.6 and ValleyMap._n(p.x * 2.0 + 25.0, p.y * 2.0 - 25.0) > -0.08 and not _busy(p, 1.9) and p.distance_to(ValleyMap.FIRE) > 7.0:
			_tree(CineKit.shrub(_rng.randi() % 4), Transform3D(_turn(j, _rng.randf_range(0.75, 1.35)), _at(p, -0.05)), 16.0, 62.0)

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
			_solid_put(CineKit.mesh("rocks_a", i % 6), a, Transform3D(_turn(i * 2.1, _rng.randf_range(1.25, 1.5)), _at(q[0], -0.25))).lod_bias = 0.7
			for k in 3:
				var s: Vector2 = q[0] + Vector2.from_angle(i + k * 2.2) * _rng.randf_range(1.7, 2.3)
				var peb := _solid_put(CineKit.mesh("rocks_b", (i + k) % 7), b, Transform3D(_turn(k * 2.0 + i, _rng.randf_range(0.35, 0.7)), _at(s, -0.12)), 60.0)
				_lowly(peb, peb.position)
		elif q[3] == "rock":  # la que se escala para llegar al farol: tapa pareja a la altura de las reglas
			_solid_put(CineKit.mesh("rocks_a", 4), a, Transform3D(Basis(Vector3.UP, 0.4).scaled(Vector3(2.9, q[2] / 1.12, 1.8)), _at(q[0], -0.12))).lod_bias = 0.7
		i += 1
	for wall_x in [79.5, 155.0]:  # paredes de roca que cierran el bosque
		var z := -29.0
		while z < 30.0:
			var big := _rng.randf_range(2.3, 3.4)
			_solid_put(CineKit.mesh("rocks_a", _rng.randi() % 6), a, Transform3D(_turn(_rng.randf() * TAU, big), _at(Vector2(wall_x + _rng.randf_range(-0.8, 0.8), z), -0.6))).lod_bias = 0.7
			z += big * 1.25
	for j in 170:
		var p := Vector2(_rng.randf_range(82, 153), _rng.randf_range(-27, 27))
		if _busy(p, 1.8) or absf(p.y - ValleyMap.path_z(p.x)) < 2.4:
			continue
		var peb := _solid_put(CineKit.mesh("rocks_b", j % 7), b, Transform3D(_turn(j * 1.3, _rng.randf_range(0.12, 0.42)), _at(p, -0.06)), 45.0)
		_lowly(peb, peb.position)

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
		var fallen := _solid_put(CineKit.mesh("log", 0), log_, Transform3D(t.scaled(Vector3.ONE * s), _at(p, 0.02)), 70.0)
		_lowly(fallen, fallen.position)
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
		var key := Vector3i(int(floor(p.x / PLANT_TILE)), int(floor(p.y / PLANT_TILE)), 0)
		key.z = kinds[(key.x * 3 + key.y * 5 + _rng.randi() % 2 + 400) % kinds.size()]  # dos variantes por baldosa: menos dibujos y nadie las cuenta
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
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.lod_bias = 0.6
		if kind == "fern":
			_lowly(mi, _at(Vector2(key.x + 0.5, key.y + 0.5) * PLANT_TILE, 0.0))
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
	wood.set_shader_parameter("yields", 0.0)
	wood.set_shader_parameter("ember", 1.0)
	wood.set_shader_parameter("ember_at", _at(ValleyMap.FIRE, 0.25))
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var t := Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.72)
		_solid_put(CineKit.mesh("log", 0), wood, Transform3D(t.scaled(Vector3.ONE * 0.48), _at(ValleyMap.FIRE + Vector2.from_angle(a) * 0.42, 0.42)))
	var coals := MultiMesh.new()  # brasas y ceniza
	coals.transform_format = MultiMesh.TRANSFORM_3D
	coals.mesh = CineProps.pebble()
	coals.instance_count = 60
	for i in 60:
		var a := i * 2.4
		coals.set_instance_transform(i, Transform3D(_turn(a, 0.045 + 0.05 * fmod(i * 0.37, 1.0)), _at(ValleyMap.FIRE + Vector2.from_angle(a) * 0.085 * sqrt(i), 0.03)))
	var bed := MultiMeshInstance3D.new()
	bed.multimesh = coals
	bed.material_override = wood
	add_child(bed)
	var fire := CineProps.flames(9, Vector2(1.45, 2.15), 0.42, 0.62)
	fire.position = _at(ValleyMap.FIRE, 0.10)
	add_child(fire)
	_fire = _glow(_at(ValleyMap.FIRE, 1.3), Color(1.0, 0.47, 0.16), 4.5, 15.0)
	_fire.shadow_enabled = true
	_fire.light_volumetric_fog_energy = 1.2

# ---------------------------------------------------------------- cada cuadro

func update(dt: float, cam: Vector3, focus: float) -> void:
	_clock += dt
	for i in (1 if dt > 0.0 else 40):  # sin tiempo (una foto) se acomoda todo de una
		_short_shadows(cam)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("bloom_x", bloom)
		m.set_shader_parameter("breeze", breeze)
		m.set_shader_parameter("gale", gale)
		m.set_shader_parameter("focus_depth", focus)
	if _fire:  # el fuego late: la luz y las sombras tiemblan con él
		_fire.light_energy = 4.3 + 0.7 * sin(_clock * 11.0) * sin(_clock * 7.3) + 0.5 * sin(_clock * 23.0 + sin(_clock * 5.0) * 2.0)
		_fire.position = _at(ValleyMap.FIRE, 1.3) + Vector3(sin(_clock * 9.0), sin(_clock * 12.0), cos(_clock * 8.0)) * 0.05

## Además de apartarse, las plantas vuelven: al irse quien pisaba quedan hamacándose un rato.
func trample(heroes: Array) -> void:
	var feet := PackedVector4Array()
	feet.resize(8)
	var step_ := get_process_delta_time()
	for i in mini(heroes.size(), 4):
		var h: AdventureBase.Hero = heroes[i]
		if h.bubble > 0.0:
			continue
		feet[i] = Vector4(h.p.x, h.p.z, h.p.y, 1.0)
		while _wakes.size() <= i:
			_wakes.append([h.p, 9.0, h.p])
		var w: Array = _wakes[i]
		w[1] += step_
		if h.p.distance_to(w[2]) > 0.95:
			w[0] = w[2]
			w[2] = h.p
			w[1] = 0.0
		var k := cos(w[1] * 9.0) * exp(-w[1] * 2.6)
		if absf(k) > 0.03:
			feet[4 + i] = Vector4(w[0].x, w[0].z, w[0].y, k * 0.8)
	for m: ShaderMaterial in _lawns:
		m.set_shader_parameter("feet", feet)
	var folk := PackedVector4Array()
	folk.resize(4)
	for i in mini(heroes.size(), 4):
		folk[i] = Vector4(heroes[i].p.x, heroes[i].p.y + 1.0, heroes[i].p.z, 1.0)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("folk", folk)

func show_crystal(_t: float) -> void:
	pass

func open_gate(_i: int, _now := false) -> void:
	pass

## Un solo lugar: la luz se entibia a medida que el bosque despierta.
func mood(_name: String, k: float) -> void:
	var awake := smoothstep(86.0, 148.0, bloom)
	sun.light_energy = lerpf(sun.light_energy, lerpf(4.6, 7.0, awake), k)
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density, lerpf(0.0046, 0.0023, awake), k)

func set_quality(level: int) -> void:
	_ultra = level >= 3
	_level = level
	env.sdfgi_enabled = _ultra
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.45
	env.sdfgi_energy = 1.1
	_fill.light_energy = 0.34
	env.volumetric_fog_enabled = level >= 1
	env.ssao_enabled = level >= 1
	env.ssil_enabled = _ultra
	env.ssil_intensity = 0.8
	_eye.dof_blur_far_enabled = level >= 2
	env.ssr_enabled = level >= 2  # los charcos reflejan los troncos
	env.ssr_max_steps = 40
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 1.2
	life.set_quality(level)
	sun.shadow_enabled = true
	for p: MultiMeshInstance3D in _plants:
		p.multimesh.visible_instance_count = int(p.multimesh.instance_count * THICK[level])

func set_focus(distance: float) -> void:
	_eye.dof_blur_far_distance = distance + 9.0
	_eye.dof_blur_far_transition = 26.0
	_eye.dof_blur_amount = 0.07
	_eye.dof_blur_near_enabled = false
