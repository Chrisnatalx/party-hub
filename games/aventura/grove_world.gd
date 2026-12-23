## El paisaje del capítulo 5: el suelo del bosque visto por un bicho. Musgo, tréboles, pastos
## como árboles, piedritas como cerros, un charco, y el claro donde duerme la reina tejedora.
class_name GroveWorld
extends AdventureWorld

const THICK := [0.35, 0.55, 0.8, 1.0]
const PATCH := 24.0
const FLOOR_Y := -26.0  # suelo del vuelo, bajo la senda

var _fill := DirectionalLight3D.new()
var _plants: Array = []
var _rings: Array = []  # ondas del charco: [Vector2, edad, fuerza]
var _pond_mat: ShaderMaterial
var _flown: Array = []  # lo que sólo se ve al volar
var _rock_a: ShaderMaterial
var _rock_b: ShaderMaterial

func build() -> void:
	_rng.seed = 31
	_rock_a = _keep(CineKit.solid("rocks_a", 0.66, Color(0.86, 0.84, 0.80)))
	_rock_b = _keep(CineKit.solid("rocks_b", 0.45, Color(0.92, 0.88, 0.82)))
	_sky()
	_ground(0, 0, 0, 0, 0)
	_water()
	_solids()
	_carpet()
	_forest()
	_details()
	_places()
	_arena()
	_flight()
	for m in GroveModels.mats():
		if not _mats.has(m):
			_mats.append(m)
	update(0.0, Vector3.ZERO, 8.0)

func _exit_tree() -> void:
	for m: ShaderMaterial in GroveModels.mats():
		m.set_shader_parameter("focus_depth", 0.0)

func _keep(m: ShaderMaterial) -> ShaderMaterial:
	_mats.append(m)
	return m

func _at(p: Vector2, lift := 0.0) -> Vector3:
	return GroveMap.ground(p, lift)

func _sky() -> void:
	var pan := PanoramaSkyMaterial.new()
	pan.panorama = load("res://games/cine/sky/bosque.hdr")
	pan.energy_multiplier = 0.8
	var sky := Sky.new()
	sky.sky_material = pan
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.sky_rotation.y = 2.2
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.35
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.18
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.52, 0.66, 0.42)
	env.fog_light_energy = 0.55
	env.fog_sun_scatter = 0.18
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.65
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0035
	env.volumetric_fog_albedo = Color(0.95, 0.95, 0.80)
	env.volumetric_fog_anisotropy = 0.62
	env.volumetric_fog_length = 90.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_ambient_inject = 0.25
	env.volumetric_fog_sky_affect = 0.5
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.16
	env.adjustment_contrast = 1.14
	var we := WorldEnvironment.new()
	we.environment = env
	we.camera_attributes = _eye
	add_child(we)
	sun.light_color = Color(1.0, 0.84, 0.58)
	sun.light_energy = 5.0
	sun.light_angular_distance = 0.8
	sun.shadow_enabled = true
	sun.shadow_blur = 1.4
	sun.shadow_bias = 0.05
	sun.shadow_normal_bias = 1.4
	sun.directional_shadow_max_distance = 82.0
	sun.directional_shadow_split_1 = 0.10
	sun.directional_shadow_split_2 = 0.25
	sun.directional_shadow_split_3 = 0.52
	sun.directional_shadow_blend_splits = true
	sun.light_volumetric_fog_energy = 1.6
	add_child(sun)
	sun.look_at_from_position(Vector3(0.52, 0.86, -0.60), Vector3.ZERO)  # de frente a la cámara: todo a trasluz
	_fill.light_color = Color(0.72, 0.84, 1.0)
	_fill.light_energy = 0.40
	_fill.light_volumetric_fog_energy = 0.0
	_fill.shadow_enabled = false
	_fill.light_specular = 0.2
	add_child(_fill)
	_fill.look_at_from_position(Vector3(-0.7, 0.6, 0.6), Vector3.ZERO)

# ---------------------------------------------------------------- suelo y agua

func _floor_mat() -> ShaderMaterial:
	return GroveModels.mat("grove_ground", {"b_c": CineKit.tex("mossy_c"), "b_n": CineKit.tex("mossy_n"), "p_c": CineKit.tex("path_c"), "p_n": CineKit.tex("path_n")})

func _tint(px: float, py: float, pz: float) -> Color:
	var p := Vector2(px, pz)
	var way := smoothstep(4.4, 1.6, absf(pz - GroveMap.path_z(px))) * 0.9
	way = maxf(way, smoothstep(12.0, 5.0, p.distance_to(GroveMap.ANTHILL)))
	way = maxf(way, 0.8 * smoothstep(9.0, 5.0, p.distance_to(GroveMap.LANDING)))
	var dry := 0.0
	if px > 180.0 and px < 270.0:
		for q in GroveMap.DRY:
			dry = maxf(dry, smoothstep(q[1] + 0.7, q[1] - 0.7, p.distance_to(q[0])))
	var wet := smoothstep(1.3, 0.2, py) * (1.0 if px > 340.0 and px < 445.0 else 0.0)
	return Color(maxf(way, wet * 0.8), wet, dry)

func _ground(_a: float, _b: float, _c: float, _d: float, _e: float) -> void:
	var mat := _floor_mat()
	var x := -70.0
	while x < 520.0:
		_grid(x, x + 40.0, -76.0, 48.0, 1.25, GroveMap.height, _tint, mat)
		x += 40.0
	for i in 16:  # claro de la reina
		_grid(1452.0 + 24.0 * (i % 4), 1476.0 + 24.0 * (i % 4), -50.0 + 24.0 * (i / 4), -26.0 + 24.0 * (i / 4), 1.2, GroveMap.height, func(px: float, _y: float, pz: float) -> Color: return Color(0.75 * smoothstep(17.0, 9.0, Vector2(px, pz).distance_to(GroveMap.ARENA)), 0, 0), mat)

func _water() -> void:
	_pond_mat = GroveModels.mat("grove_pond")
	_pond_mat.render_priority = -20  # antes que avisos y chispas: si no, el agua los tapa
	var p := PlaneMesh.new()
	p.size = Vector2(110, 90)
	_put(p, Transform3D(Basis(), Vector3(391, GroveMap.WATER, -14))).material_override = _pond_mat

## Onda en el charco.
func ripple(p: Vector2, power: float) -> void:
	_rings.push_front([p, 0.0, power])
	_rings.resize(mini(_rings.size(), 12))

# ---------------------------------------------------------------- piezas

func _solid_put(m: Mesh, mat: Material, t: Transform3D, far := 0.0) -> MeshInstance3D:
	var mi := _put(m, t, self, far)
	mi.material_override = mat
	return mi

func _solids() -> void:
	var i := 0
	for q in GroveMap.solids():
		match q[3]:
			"stem": _put(GroveModels.stem(i % 4), Transform3D(_turn(i * 1.9, 1.0), _at(q[0])), self, 210.0)
			"pebble":  # tapa pareja: se camina por arriba
				_solid_put(CineKit.mesh("rocks_b", [0, 1, 2, 4][i % 4]), _rock_b, Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3(q[1] * 1.42, (q[2] + 0.25) / 0.62, q[1] * 1.75)), _at(q[0], -0.22)), 170.0)
			"rock":
				_solid_put(CineKit.mesh("rocks_a", i % 6), _rock_a, Transform3D(Basis(Vector3.UP, i * 2.1).scaled(Vector3(q[1] * 0.98, q[2] * 0.95, q[1] * 0.78)), _at(q[0], -0.4)), 200.0)
		i += 1

## Siembra repetida por baldosas. tiles: [malla, material, sombra, alcance, crece con la calidad].
func _sow(m: Mesh, mat: Material, spots: Array, far: float, shade := false, thin := true, patch := PATCH) -> void:
	var tiles := {}
	for t: Transform3D in spots:
		var key := Vector2i(int(floor(t.origin.x / patch)), int(floor(t.origin.z / patch)))
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(t)
	for key in tiles:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m
		mm.instance_count = tiles[key].size()
		var c := Vector3((key.x + 0.5) * patch, 0, (key.y + 0.5) * patch)
		for i in tiles[key].size():
			var t: Transform3D = tiles[key][i]
			t.origin -= c
			mm.set_instance_transform(i, t)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = c
		mi.material_override = mat
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.visibility_range_end = far + patch
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shade else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if thin:
			_plants.append(mi)

static func moss_mat() -> ShaderMaterial:
	return _plant("moss", Color(2.3, 2.7, 1.05), 0.05, 1.3)

static func _plant(name_: String, tint: Color, sway: float, shine: float, range_ := 0.0) -> ShaderMaterial:
	return RaceLook._once("grove_plant_%s%.1f" % [name_, range_], func():
		var d := "res://games/aventura/grove_tex/" if name_ in ["moss", "dandelion"] else CineKit.TEX
		return CineKit._shader("plant", {"c_tex": load(d + name_ + "_c.webp"), "n_tex": load(d + name_ + "_n.webp"), "tint": Vector3(tint.r, tint.g, tint.b), "sway": sway, "shine": shine, "range_": range_}))

## Dónde puede crecer algo de `r` de ancho sin tapar el juego.
func _open(p: Vector2, r: float) -> bool:
	if GroveMap.pool(p.x, p.y) > 0.05:
		return false
	if absf(p.y - GroveMap.path_z(p.x)) < r + 2.2:
		return false
	if p.x > 183.0 and p.x < 266.0 and absf(p.y) < 20.0:
		return false  # por acá ruedan las gotas
	return absf(p.y) > GroveMap.HALF + 1.0 or GroveMap.clear_of(p, r)

## Alfombra de musgo escaneado: mechones de la altura de un personaje para abajo.
func _carpet() -> void:
	var mat := _keep(moss_mat())
	mat.set_shader_parameter("yields", 0.0)
	_lawns.append(mat)
	var kinds := []
	for i in 12:
		kinds.append([])
	for i in 17000:
		var p := Vector2(_rng.randf_range(-30, 474), _rng.randf_range(-40, 27))
		var thick := smoothstep(-0.25, 0.20, GroveMap.n(p.x * 4.0, p.y * 4.0))
		if _rng.randf() > 0.15 + 0.85 * thick:
			continue
		var off := absf(p.y - GroveMap.path_z(p.x))
		if off < 2.6 + _rng.randf() * 2.4 or GroveMap.pool(p.x, p.y) > 0.02 or not _low(p):
			continue
		var s := _rng.randf_range(0.55, 1.15) * lerpf(0.45, 1.0, smoothstep(3.0, 9.0, off))
		kinds[i % 12].append(Transform3D(_turn(_rng.randf() * TAU, s), _at(p, -0.10)))
	for a in 2600:  # borde del claro
		var r := _rng.randf_range(GroveMap.ARENA_R - 1.5, GroveMap.ARENA_R + 20.0)
		var p := GroveMap.ARENA + Vector2.from_angle(_rng.randf() * TAU) * r
		kinds[a % 12].append(Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.7, 1.5)), _at(p, -0.1)))
	for i in 12:
		_sow(clump(i), mat, kinds[i], 78.0)

## Almohadilla de musgo: muchos brotes escaneados que se abren desde el centro.
static func clump(v: int) -> Mesh:
	return RaceLook._once("grove_clump%d" % v, func():
		var st := SurfaceTool.new()
		var r := RandomNumberGenerator.new()
		r.seed = v
		for i in 15:
			var t := sqrt((i + 0.3) / 15.0)
			var a := i * 2.4 + r.randf()
			var out := Vector3(cos(a), 0, sin(a))
			var b := Basis(Vector3(out.z, 0, -out.x), 0.65 * t) * Basis(Vector3.UP, r.randf() * TAU)
			st.append_from(load("res://games/aventura/grove_mesh/moss_%d.res" % ((v + i * 5) % 12)), 0, Transform3D(b.scaled(Vector3.ONE * r.randf_range(0.6, 0.95)), out * t * 1.25 - Vector3(0, 0.12 + 0.25 * t, 0)))
		return st.commit())

## Lugares donde el musgo estorbaría la lectura del juego.
func _low(p: Vector2) -> bool:
	for q in GroveMap.MOTHS:
		if p.distance_to(q) < 11.5:
			return false
	if p.distance_to(GroveMap.ANTHILL) < 8.5 or p.distance_to(GroveMap.LANDING) < 7.0:
		return false
	if p.x > 183.0 and p.x < 267.0:
		for q in GroveMap.SPROUTS + GroveMap.DRY:
			if p.distance_to(q[0]) < 3.6:
				return false
		return p.y > 15.0 or p.y < -20.0 or GroveMap.n(p.x * 3.0, p.y * 3.0) > 0.22
	return true

func _forest() -> void:
	var tufts := [[], [], [], []]
	var clovers := [[], [], []]
	var spots := []
	for i in 2600:
		var p := Vector2(_rng.randf_range(-60, 505), _rng.randf_range(-60, 44))
		var inside := absf(p.y) < GroveMap.HALF + 2.0 and p.x < 470.0
		if p.y > 24.0 and p.y < 29.0:
			continue
		if not _open(p, 2.6 if inside else 1.0) or (inside and (i % 3 > 0 or (p.y > 9.0 and i % 2 == 0))):
			continue
		var gap := 4.6 if not inside else 7.0
		if spots.any(func(s): return absf(s.x - p.x) < gap and s.distance_to(p) < gap):
			continue
		spots.append(p)
		if i % 5 < 3 or inside and i % 2 == 0:
			tufts[i % 4].append(Transform3D(_turn(i, _rng.randf_range(0.55, 0.95) if inside else _rng.randf_range(0.8, 1.35)), _at(p)))
		else:
			clovers[i % 3].append(Transform3D(_turn(i, _rng.randf_range(0.75, 1.1) if inside else _rng.randf_range(1.0, 1.8)), _at(p)))
	for i in 170:  # alrededor del claro de la reina
		var a := _rng.randf() * TAU
		var r := GroveMap.ARENA_R + _rng.randf_range(6.0, 34.0)
		if sin(a) > 0.45 and r < 55.0:
			continue  # de ese lado mira la cámara
		var t := Transform3D(_turn(i, _rng.randf_range(0.9, 1.5)), _at(GroveMap.ARENA + Vector2.from_angle(a) * r))
		if i % 3 == 0:
			clovers[i % 3].append(t)
		else:
			tufts[i % 4].append(t)
	for i in 4:
		_sow(GroveModels.grass(i), null, tufts[i], 150.0, true, false, 40.0)
	for i in 3:
		_sow(GroveModels.clover(i), null, clovers[i], 130.0, true, false, 40.0)
	var back := []
	for i in 900:  # telón de pastos
		var p := Vector2(_rng.randf_range(-90, 540), _rng.randf_range(-76, -46) if i % 5 else _rng.randf_range(36, 60))
		back.append(Transform3D(_turn(i, _rng.randf_range(1.1, 1.9)), _at(p, -1.0)))
	for i in 160:  # el camino sigue entre los pastos: tapan el fin del mundo
		back.append(Transform3D(_turn(i, _rng.randf_range(1.0, 1.6)), Vector3(_rng.randf_range(484, 520), -3.0, _rng.randf_range(-44, 44))))
		back.append(Transform3D(_turn(i, _rng.randf_range(1.0, 1.6)), _at(Vector2(_rng.randf_range(-64, -26), _rng.randf_range(-44, 40)))))
		var a := _rng.randf() * TAU
		back.append(Transform3D(_turn(i, _rng.randf_range(1.2, 1.9)), Vector3(1500.0 + cos(a) * 62.0, 8.0, sin(a) * 62.0) + Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))))
	_sow(GroveModels.grass_far(), null, back, 240.0, false, false, 60.0)
	# helechos y dientes de león escaneados, enormes
	var fern := _keep(_plant("fern", Color(0.80, 0.95, 0.55), 0.035, 1.2))
	for i in 120:
		var p := Vector2(_rng.randf_range(-30, 490), _rng.randf_range(-52, -27) if i % 4 else _rng.randf_range(29, 40))
		_solid_put(CineKit.mesh("fern", i % 4), fern, Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(17, 27)), _at(p, -0.5)), 170.0).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var lion := _keep(_plant("dandelion", Color(0.62, 0.70, 0.50), 0.04, 0.8))
	for i in 170:
		var p := Vector2(_rng.randf_range(-20, 470), _rng.randf_range(-36, 26))
		if _open(p, 3.4):
			_solid_put(load("res://games/aventura/grove_mesh/dandelion_%d.res" % [1, 2, 3][i % 3]), lion, Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.7, 1.2)), _at(p, -0.15)), 120.0).gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func _details() -> void:
	var twig := _keep(CineKit.solid("twigs", 0.30))
	var log_ := _keep(CineKit.solid("log", 0.72, Color(0.92, 0.86, 0.80)))
	for i in 60:  # ramitas como troncos caídos y hojas secas como carpas
		var p := Vector2(_rng.randf_range(-20, 470), _rng.randf_range(-44, -20) if i % 3 else _rng.randf_range(16, 30))
		if not _open(p, 5.0):
			continue
		match i % 4:
			0, 1: _solid_put(CineKit.mesh("twigs", i % 3), twig, Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(15, 24)), _at(p, 0.6)), 150.0)
			2: _solid_put(CineKit.mesh("log", 0), log_, Transform3D(_turn(_rng.randf_range(-0.7, 0.7), _rng.randf_range(7, 11)), _at(p, -0.3)), 180.0)
			_: _put(GroveModels.fallen(i % 3), Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.7, 1.2)), _at(p, -0.1)), self, 140.0)
	for i in 90:
		var p := Vector2(_rng.randf_range(-20, 470), _rng.randf_range(-34, 26))
		if not _open(p, 2.4):
			continue
		var s := _rng.randf_range(0.7, 2.0)
		if i % 2 == 0:
			_put(GroveModels.fallen(i % 3), Transform3D(_turn(_rng.randf() * TAU, 0.42 * s), _at(p, -0.05)), self, 90.0)
		else:
			for q in 3:
				_put(GroveModels.shroom(1 + (i + q) % 3, 1.2, 2.4), Transform3D(_turn(i + q, s * [1.0, 0.65, 0.45][q]), _at(p + Vector2.from_angle(i + q * 2.2) * s * [0.0, 1.3, 1.5][q], -0.1)), self, 110.0)
	var beads := []  # rocío: gotas en el piso y sobre las piedras
	for i in 1500:
		var p := Vector2(_rng.randf_range(-20, 470), _rng.randf_range(-26, 22))
		if absf(p.y - GroveMap.path_z(p.x)) < 1.6 or GroveMap.pool(p.x, p.y) > 0.0 or not _low(p):
			continue
		var s := 0.08 + 0.42 * pow(_rng.randf(), 3.0)
		beads.append(Transform3D(_turn(i, s), Vector3(p.x, GroveMap.floor_at(p.x, p.y, 90.0) + s * 0.62, p.y)))
	for q in GroveMap.solids():
		if q[3] == "pebble":
			for j in 5:
				var p: Vector2 = q[0] + Vector2.from_angle(_rng.randf() * TAU) * q[1] * 0.8 * sqrt(_rng.randf())
				var s := _rng.randf_range(0.08, 0.26)
				beads.append(Transform3D(_turn(j, s), Vector3(p.x, GroveMap.top_of(q) + s * 0.4, p.y)))
	_sow(small_drop(), GroveModels.dew(), beads, 46.0)
	var small := []
	for i in 2600:
		var p := Vector2(_rng.randf_range(-20, 470), _rng.randf_range(-28, 24))
		if GroveMap.pool(p.x, p.y) < 0.6 and _low(p):
			small.append(Transform3D(Basis(Vector3(_rng.randfn(), 1.0, _rng.randfn()).normalized(), _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.12, 0.55)), _at(p, -0.05)))
	_sow(CineKit.mesh("rocks_b", 0), _rock_b, small.slice(0, small.size() / 2), 34.0)
	_sow(CineKit.mesh("rocks_b", 5), _rock_b, small.slice(small.size() / 2), 34.0)

static func small_drop() -> Mesh:
	return RaceLook._once("grove_small_drop", func():
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 1.7
		s.radial_segments = 14
		s.rings = 8
		return s)

func net(at: Vector3, basis_: Basis, parent: Node3D, spokes := 18.0, turns := 13.0, power := 1.0) -> MeshInstance3D:
	var n := _put(GroveModels.net_disc(), Transform3D(basis_, at), parent)
	n.material_override = GroveModels.web(spokes, turns, power)
	n.set_instance_shader_parameter("web", Vector4(0, 0.6, 1, _rng.randf() * 6.0))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return n

func _places() -> void:
	for g in GroveMap.GATES:  # telarañas de lado a lado, entre cañas
		var wall := Node3D.new()
		add_child(wall)
		_gates.append(wall)
		_gate_open.append(0.0)
		for i in 7:
			var z := -24.0 + 8.0 * i
			net(Vector3(g + 0.7 * sin(i * 2.0), GroveMap.height(g, z) + 6.4 + sin(i * 1.7), z), Basis(Vector3.UP, PI * 0.5 + 0.12 * sin(i * 3.0)).scaled(Vector3.ONE * (8.6 if i % 2 else 7.2)), wall, 16.0 + i % 3 * 3.0, 12.0, 1.3)
		for sg in [-1.0, 1.0]:
			_put(GroveModels.stem(1), Transform3D(_turn(g * sg, 1.25), _at(Vector2(g, sg * 8.6))), self, 210.0)
	# hormiguero
	var k := MeshKit.new()
	for i in 330:
		var a := i * 2.4
		var t := sqrt((i + 4.0) / 334.0)
		var r := 1.25 + 4.0 * t
		var y := 3.4 * pow(1.0 - t, 0.8) - 0.35 * smoothstep(0.35, 0.0, t)
		k.paint([Color("a87a50"), Color("8a5f3c"), Color("c49a68"), Color("75513a")][i % 4], 0.95).ball(Vector3(cos(a) * r, y - 0.35, sin(a) * r), Vector3(0.52, 0.42, 0.50) * _rng.randf_range(0.7, 1.35), 8, 5)
	k.paint(Color("6e4c34"), 0.95).lathe([Vector2(5.6, -1.2), Vector2(4.2, 0.6), Vector2(2.6, 2.0), Vector2(1.5, 2.9), Vector2(1.1, 2.7), Vector2(0.8, 0.5), Vector2(0, 0.0)], 26)
	k.paint(Color("ffb050"), 0.4, 0.0, 0.35).ball(Vector3(0, 0.6, 0), Vector3(0.9, 0.3, 0.9), 12, 6)
	_put(k.commit(GroveModels.thing()), Transform3D(Basis(), _at(GroveMap.ANTHILL, -2.7)))
	_glow(_at(GroveMap.ANTHILL, 1.6), Color("ffb050"), 3.0, 9.0)
	for i in GroveMap.PADS.size():
		var q: Array = GroveMap.PADS[i]
		if q[5] == "leaf":
			continue  # las hojas las mueve la vista
	for s in GroveMap.SPRINGS:  # hoja curvada por donde baja el rocío
		var from := _at(s + Vector2(-4.5, -6.0), 0.0)
		var l := MeshKit.new()
		l.paint(Color(0.40, 0.68, 0.24))
		GroveModels.strip(l, GroveModels.curve([from, from + Vector3(0.6, 7.0, 0.6), _at(s, 0) + Vector3(-1.2, 8.6, -2.4), _at(s, 0) + Vector3(0, 6.2, -0.2)]), GroveModels.oval(2.3, 0.9), 0.55, 0.0, 0.25, 22, 8)
		_put(l.commit(GroveModels.leaf_mat()), Transform3D())
	for q in GroveMap.REEDS:  # juncos en el charco
		for j in 3:
			var at: Vector2 = q[0] + Vector2.from_angle(j * 2.1) * q[1] * 0.35
			_put(GroveModels.stem(j), Transform3D(_turn(j * 2.0, 0.85), Vector3(at.x, -1.4, at.y)), self, 200.0)
	for i in 34:  # hojas flotando y piedras de la orilla
		var p := Vector2(_rng.randf_range(362, 422), _rng.randf_range(-26, -17) if i % 3 else _rng.randf_range(17, 20))
		if GroveMap.pool(p.x, p.y) > 0.9:
			_put(GroveModels.raft(), Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.35, 0.9)), Vector3(p.x, GroveMap.WATER - 0.05, p.y)), self, 140.0)
	for i in 5:
		_put(plank(), Transform3D(_turn(PI * 0.5 + 0.12 * sin(i * 4.0), 1.0), Vector3(350.6 + i * 0.95, GroveMap.WATER + 0.62, 0.15 * sin(i * 2.0))))

static func plank() -> Mesh:
	return RaceLook._once("grove_plank", func():
		var k := MeshKit.new()
		k.paint(Color("9a7a50"), 0.8, -0.1).tube([Vector3(-2.6, 0, 0), Vector3(-0.8, 0.08, 0), Vector3(1.0, 0.02, 0), Vector3(2.7, 0.1, 0)], [0.34, 0.42, 0.40, 0.30], 10)
		return k.commit(GroveModels.thing()))

func _arena() -> void:
	var c := Vector3(GroveMap.ARENA.x, 0, GroveMap.ARENA.y)
	net(c + Vector3(0, 17, -27), Basis(Vector3.RIGHT, 0.10).scaled(Vector3.ONE * 27.0), self, 30.0, 26.0, 1.0)  # su gran tela
	net(c + Vector3(-27, 13, -13), Basis(Vector3.UP, 0.95).scaled(Vector3.ONE * 16.0), self, 22.0, 18.0, 0.8)
	net(c + Vector3(27, 14, -13), Basis(Vector3.UP, -0.95).scaled(Vector3.ONE * 16.0), self, 22.0, 18.0, 0.8)
	for i in 9:
		var a := PI + PI * (i + 0.5) / 9.0
		var p := GroveMap.ARENA + Vector2(cos(a), sin(a)) * (GroveMap.ARENA_R + 4.5)
		if i % 2 == 0:
			_put(GroveModels.stem(i % 4), Transform3D(_turn(i, 1.6), _at(p)))
		else:
			_solid_put(CineKit.mesh("rocks_a", i % 6), _rock_a, Transform3D(_turn(i * 2.0, 3.4), _at(p, -1.2)))
	for i in 30:
		var a := TAU * i / 30.0 + _rng.randf() * 0.1
		var p := GroveMap.ARENA + Vector2(cos(a), sin(a)) * (GroveMap.ARENA_R + _rng.randf_range(0.3, 2.6))
		if sin(a) > 0.75:
			continue
		var s := _rng.randf_range(0.8, 1.9) * (0.5 if sin(a) > 0.2 else 1.0)
		_put(GroveModels.shroom(i % 3 + 1, 1.2, 2.4), Transform3D(_turn(i, s), _at(p, -0.1)))
		if i % 3 == 0:
			_glow(_at(p, 2.6), [Color("ffb0e0"), Color("a0d8ff"), Color("ffe0a0")][i % 3], 1.6, 7.0)
	var spot := _glow(c + Vector3(0, 15, 2), Color("ffe6d0"), 5.0, 26.0)  # la reina siempre se tiene que leer
	spot.distance_fade_enabled = false
	_prize(Color("8affa0"), c + Vector3(8.5, 1.4, -3))  # al lado: adelante le tapaba la cara a la reina

# ---------------------------------------------------------------- por donde se vuela

func _flight() -> void:
	var root := Node3D.new()
	add_child(root)
	_flown.append(root)
	var mat := _floor_mat()
	var tall := [[], [], [], [], []]
	var clovers := [[], [], []]
	var d := -140.0
	var i := 0
	while d < 6300.0:
		for sg in [-1.0, 1.0]:
			var near: float = sg * _rng.randf_range(23, 34)
			tall[i % 4].append(Transform3D(_turn(i * 1.7, _rng.randf_range(1.5, 2.1)), FLIGHT + Vector3(near, FLOOR_Y, -d)))
			tall[4].append(Transform3D(_turn(i, _rng.randf_range(1.7, 2.6)), FLIGHT + Vector3(sg * _rng.randf_range(40, 75), FLOOR_Y, -d - _rng.randf() * 8.0)))
			tall[4].append(Transform3D(_turn(i + 2, _rng.randf_range(2.0, 3.2)), FLIGHT + Vector3(sg * _rng.randf_range(80, 140), FLOOR_Y - 4.0, -d)))
			if i % 2 == 0:
				clovers[i % 3].append(Transform3D(_turn(i, _rng.randf_range(1.2, 1.9)), FLIGHT + Vector3(sg * _rng.randf_range(4, 26), FLOOR_Y - 3.0, -d - 5.0)))
		d += 11.0
		i += 1
	for q in 4:
		_sow(GroveModels.grass(q), null, tall[q], 330.0, false, false, 110.0)
	_sow(GroveModels.grass_far(), null, tall[4], 420.0, false, false, 110.0)
	for q in 3:
		_sow(GroveModels.clover(q), null, clovers[q], 230.0, false, false, 110.0)
	var z := 160.0
	while z > -6400.0:
		_put(bed(), Transform3D(Basis(), FLIGHT + Vector3(0, FLOOR_Y, z)), root, 800.0).material_override = mat
		z -= 420.0
	for q in 40:  # hojas anchas que cruzan por arriba y por los costados
		var sg := 1.0 if q % 2 else -1.0
		_put(GroveModels.stem(q % 4), Transform3D(_turn(q * 1.3, 2.0), FLIGHT + Vector3(sg * _rng.randf_range(38, 52), FLOOR_Y, -80.0 - q * 145.0)), root, 380.0)

## Tramo de suelo del vuelo: lomitas de musgo con un hilo de tierra mojada por el medio.
static func bed() -> Mesh:
	return RaceLook._once("grove_bed", func():
		var k := MeshKit.new()
		var h := func(x: float, z: float) -> float: return 3.0 * sin(x * 0.05) * cos(z * TAU / 210.0) + 1.6 * sin(x * 0.13 + 1.0) + 0.10 * absf(x)
		for iz in 43:
			for ix in 43:
				var x := (ix - 21) * 10.0
				var z := (iz - 21) * 10.0
				k.color = Color(smoothstep(16.0, 6.0, absf(x + 7.0 * sin(z * TAU / 420.0))) * 0.8, 0, 0)
				k.glow = 0.0
				k.vert(Vector3(x, h.call(x, z), z), Vector3(h.call(x - 1, z) - h.call(x + 1, z), 2.0, h.call(x, z - 1) - h.call(x, z + 1)))
		for iz in 42:
			for ix in 42:
				var i := ix + iz * 43
				k.idx.append_array([i, i + 1, i + 43, i + 1, i + 44, i + 43])
		return k.commit(null))

# ---------------------------------------------------------------- cada cuadro

func update(dt: float, _cam: Vector3, focus: float) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("bloom_x", bloom)
		m.set_shader_parameter("breeze", breeze)
		m.set_shader_parameter("gale", gale)
		m.set_shader_parameter("focus_depth", focus)
	for q in _rings:
		q[1] += dt
	var v := PackedVector4Array()
	for i in 12:
		v.append(Vector4(_rings[i][0].x, _rings[i][0].y, _rings[i][1], _rings[i][2]) if i < _rings.size() and _rings[i][1] < 5.0 else Vector4.ZERO)
	_pond_mat.set_shader_parameter("rings", v)
	for i in _gates.size():
		if _gate_open[i] > 0.0 and _gate_open[i] < 2.0:
			_gate_open[i] = minf(2.0, _gate_open[i] + dt * 0.7)
			for n: MeshInstance3D in _gates[i].get_children():
				n.set_instance_shader_parameter("web", Vector4(_gate_open[i] * 0.6, 0.6, 1.0, 0))
			_gates[i].visible = _gate_open[i] < 2.0

func open_gate(i: int, now := false) -> void:
	if i < _gates.size() and _gate_open[i] <= 0.0:
		_gate_open[i] = 2.0 if now else 0.01
		_gates[i].visible = not now

func mood(name_: String, k: float) -> void:
	_place = name_
	var want := {"energy": 5.0, "vol": 0.0034, "fog": 0.0034, "amb": 1.35, "gale": 1.0}
	match name_:
		"pond": want = {"energy": 5.4, "vol": 0.0030, "fog": 0.0030, "amb": 1.45, "gale": 0.8}
		"ride": want = {"energy": 3.3, "vol": 0.0014, "fog": 0.0032, "amb": 0.75, "gale": 1.4}
		"rain": want = {"energy": 2.0, "vol": 0.0028, "fog": 0.0045, "amb": 1.5, "gale": 2.2}
		"arena": want = {"energy": 3.4, "vol": 0.0045, "fog": 0.0034, "amb": 1.25, "gale": 0.6}
		"free": want = {"energy": 4.4, "vol": 0.0022, "fog": 0.0022, "amb": 1.2, "gale": 1.0}
	sun.light_energy = lerpf(sun.light_energy, want.energy, k)
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density, want.vol, k)
	env.fog_density = lerpf(env.fog_density, want.fog, k)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, want.amb, k)
	gale = lerpf(gale, want.gale, k)
	sun.light_color = sun.light_color.lerp(Color(0.78, 0.88, 1.0) if name_ == "rain" else (Color(1.0, 0.80, 0.70) if name_ == "arena" else Color(1.0, 0.84, 0.58)), k)
	env.fog_light_color = env.fog_light_color.lerp(Color(0.46, 0.56, 0.66) if name_ == "rain" else (Color(0.62, 0.52, 0.68) if name_ == "arena" else Color(0.52, 0.66, 0.42)), k)
	for n in _flown:
		n.visible = name_ in ["ride", "rain"]

func set_quality(level: int) -> void:
	_ultra = level >= 3
	_level = level
	env.sdfgi_enabled = _ultra
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.35
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.45
	env.sdfgi_energy = 1.1
	env.volumetric_fog_enabled = level >= 1
	env.ssao_enabled = level >= 1
	env.ssil_enabled = _ultra
	env.ssil_intensity = 0.8
	_eye.dof_blur_far_enabled = level >= 2
	_eye.dof_blur_near_enabled = level >= 2
	for p: MultiMeshInstance3D in _plants:
		p.multimesh.visible_instance_count = int(p.multimesh.instance_count * THICK[level])

## Poca profundidad de campo, como una foto macro: nítido sólo cerca del grupo.
func set_focus(distance: float) -> void:
	var far := distance > 100.0
	_eye.dof_blur_far_distance = distance + (0.0 if far else 6.0 + distance * 0.25)
	_eye.dof_blur_far_transition = 300.0 if far else 20.0 + distance * 0.6
	_eye.dof_blur_near_distance = maxf(0.3, distance * 0.42)
	_eye.dof_blur_near_transition = maxf(0.2, distance * 0.25)
	_eye.dof_blur_near_enabled = _level >= 2 and not far
	_eye.dof_blur_amount = 0.10
