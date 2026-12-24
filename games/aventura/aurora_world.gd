## El paisaje del capítulo 4: aldea nevada de noche, bosque de abetos, cueva azul, lago helado,
## la cima, la gran bajada y el circo del coloso. La aurora del cielo se enciende con cada logro.
class_name AuroraWorld
extends AdventureWorld

const MOON := Vector3(0.50, 0.44, -0.74)  # delante de la cámara: la nieve brilla a contraluz
const SPAN := 51.2  # metros que cubre el mapa de pisadas
const DOTS := 1024
const CELLS := 16  # el mapa se recicla de a cuadros
const NEAR_FIR := 46.0
const FAR_FIR := 330.0
const FIR_TILE := 28.0
const FLAKES := [700, 1400, 2400, 3600]
const FAR := 130.0
const CURTAINS := [202.0, 226.2, 253.2]  # entre sala y sala

var aurora := 0.12
var fires: Array = []  # [llama, brasas, luz] por brasero de la aldea
var hearth: Array = []
var bowls: Array = []  # lo mismo, los del circo
var windows: Array = []  # luces de las casas
var _snow: ShaderMaterial
var _flakes := MeshInstance3D.new()
var _flake_mat: ShaderMaterial
var _fill := DirectionalLight3D.new()
var _hill := Node3D.new()  # lo que tapa la cueva por fuera
var _dots := PackedByteArray()
var _map_img: Image
var _map: ImageTexture
var _owner := {}  # cuadro del mapa -> cuadro del mundo que tiene ahora
var _prints := {}  # cuadro del mundo -> pisadas que no se borran
var _fresh := true
var _last := {}  # quién -> dónde pisó por última vez, y con qué pie
var ahead_x := 0.0  # hasta dónde llegó el grupo
var folk := PackedVector4Array()  # para que nada los tape
var _curtains: Array = []
var _calm := 0.0
var _parts := [[], [], []]  # lo que se ve caminando, en el circo y en la bajada: nunca a la vez
var _blown := 0.0

func build() -> void:
	breeze = Vector2(1.0, 0.30)
	_rng.seed = 44
	_snow = AuroraModels.snow()
	_lake = _snow
	_mats = AuroraModels.waking()
	_night()
	_land()
	_forest()
	_stones()
	_village()
	_cavern()
	_frozen_lake()
	_walls()
	_summit()
	_part(0)
	_circus()
	_part(1)
	_slope()
	_part(2)
	_snowfall()
	_dots.resize(DOTS * DOTS)
	_map_img = Image.create_from_data(DOTS, DOTS, false, Image.FORMAT_R8, _dots)
	_map = ImageTexture.create_from_image(_map_img)
	_snow.set_shader_parameter("trail", _map)
	_snow.set_shader_parameter("trail_span", SPAN)
	update(0.0, Vector3.ZERO, 8.0)

## Anota en la parte `i` lo que se armó desde la última vez.
func _part(i: int) -> void:
	for n in get_children():
		if n is GeometryInstance3D and n.visible and not n.has_meta("part") and not n.has_meta("fire"):
			n.set_meta("part", i)
			_parts[i].append(n)

func _show_part(which: int) -> void:
	for i in 3:
		for n: GeometryInstance3D in _parts[i]:
			n.visible = i == which

func _at(p: Vector2, lift := 0.0) -> Vector3:
	return AuroraMap.ground(p, lift)

func _dress(m: Mesh, mat: Material, t: Transform3D, far := 0.0, parent: Node3D = self) -> MeshInstance3D:
	var mi := _put(m, t, parent, far)
	mi.material_override = mat
	return mi

func _night() -> void:
	_sky_mat = AuroraModels.shader("sky", {"moon_dir": MOON.normalized(), "power": aurora})
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.55, 0.80)
	env.ambient_light_energy = 0.42
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.15, 0.27)
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.04
	env.fog_density = 0.0036
	env.fog_sky_affect = 0.0
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.006
	env.volumetric_fog_albedo = Color(0.72, 0.84, 1.0)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 72.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_ambient_inject = 0.12
	env.volumetric_fog_sky_affect = 0.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.18
	env.adjustment_contrast = 1.14
	var we := WorldEnvironment.new()
	we.environment = env
	we.camera_attributes = _eye
	add_child(we)
	sun.light_color = Color(0.66, 0.79, 1.0)
	sun.light_energy = 2.0
	sun.light_angular_distance = 0.7
	sun.light_specular = 0.03  # sobre el hielo, el reflejo de la luna quemaba una mancha blanca
	sun.shadow_enabled = true
	sun.shadow_blur = 1.3
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	sun.directional_shadow_max_distance = 90.0
	sun.directional_shadow_split_1 = 0.10
	sun.directional_shadow_split_2 = 0.25
	sun.directional_shadow_split_3 = 0.52
	sun.directional_shadow_blend_splits = true
	sun.light_volumetric_fog_energy = 0.9
	add_child(sun)
	sun.look_at_from_position(MOON, Vector3.ZERO)
	_fill.light_color = Color(0.46, 0.72, 1.0)  # lo que cae de la aurora, desde atrás de la cámara
	_fill.light_energy = 0.0
	_fill.light_specular = 0.0
	_fill.light_volumetric_fog_energy = 0.0
	_fill.shadow_enabled = false
	add_child(_fill)
	_fill.look_at_from_position(Vector3(-0.5, 0.9, 0.45), Vector3.ZERO)

# ---------------------------------------------------------------- terreno

## Cordillera: crestas filosas, más altas cuanto más lejos.
static func ridge(x: float, z: float) -> float:
	var a := 1.0 - _soft(AuroraMap.n(x * 0.11 + 300.0, z * 0.11)) * 2.4
	var b := 1.0 - _soft(AuroraMap.n(x * 0.31, z * 0.31 + 200.0)) * 2.2
	var c := absf(AuroraMap.n(x * 1.1, z * 1.1))
	return maxf(0.0, a) * 0.64 + maxf(0.0, b) * 0.30 * maxf(0.2, a) + c * 0.10

static func _soft(v: float) -> float:
	return sqrt(v * v + 0.004)

func _land() -> void:
	var tint := func(px: float, _y: float, pz: float) -> Color:
		var cave := smoothstep(172.0, 176.0, px) * smoothstep(262.0, 258.0, px) * smoothstep(26.0, 23.0, absf(pz))
		var way := smoothstep(2.6, 0.9, absf(pz - AuroraMap.path_z(px))) * (1.0 - cave) * (0.35 if px > 92.0 and px < 170.0 else 1.0)
		way = maxf(way, smoothstep(9.0, 5.0, Vector2(px, pz).distance_to(AuroraMap.FIRE)))
		for q in AuroraMap.HOUSES:
			way = maxf(way, 0.6 * smoothstep(5.0, 3.6, Vector2(px, pz).distance_to(q)))
		var lake := smoothstep(AuroraMap.LAKE_R + 0.6, AuroraMap.LAKE_R - 4.0, Vector2(px, pz).distance_to(AuroraMap.LAKE) + 1.6 * AuroraMap.n(px * 5.0, pz * 5.0))
		return Color(way * (1.0 - lake), maxf(lake, cave * smoothstep(19.5, 11.0, absf(pz) + 5.0 * AuroraMap.n(px * 4.0, pz * 4.0)) * smoothstep(173.0, 179.0, px) * smoothstep(261.0, 255.0, px)), cave)
	var x := -72.0
	while x < 580.0:
		_grid(x, x + 36.0, -50.0, 46.0, 1.0, AuroraMap.height, tint, _snow)
		x += 36.0
	var none := func(_a: float, _b: float, _c: float) -> Color: return Color.BLACK
	var hill := func(px: float, pz: float) -> float:
		var edge := maxf(smoothstep(-48.0, -58.0, pz), maxf(smoothstep(44.0, 54.0, pz), maxf(smoothstep(-70.0, -80.0, px), smoothstep(570.0, 582.0, px))))
		return AuroraMap.height(minf(px, 690.0), pz) - 1.4 * (1.0 - edge) + maxf(smoothstep(-130.0, -430.0, pz), 0.8 * smoothstep(860.0, 1350.0, px)) * 190.0 * ridge(px, pz)
	x = -340.0
	while x < 860.0:  # laderas de atrás; adelante baja al valle
		_grid(x, x + 200.0, -210.0, -46.0, 4.0, hill, none, _snow)
		_grid(x, x + 200.0, 42.0, 142.0, 5.0, hill, none, _snow)
		x += 200.0
	_grid(-900.0, 1700.0, -1010.0, -200.0, 10.0, hill, none, _snow)
	_grid(-340.0, -68.0, -50.0, 46.0, 8.0, hill, none, _snow)
	_grid(576.0, 1692.0, -50.0, 46.0, 12.0, hill, none, _snow)
	_grid(852.0, 1692.0, -214.0, -46.0, 12.0, hill, none, _snow)
	_grid(852.0, 1692.0, 40.0, 460.0, 14.0, hill, none, _snow)

func _busy(p: Vector2, r: float) -> bool:
	for q in AuroraMap.near(p.x):
		if p.distance_to(q[0]) < r + q[1]:
			return true
	for q in AuroraMap.BOWLS + [AuroraMap.FIRE, AuroraMap.START]:
		if p.distance_to(q) < r + 1.6:
			return true
	for row in AuroraMap.DENS:
		for q in row:
			if p.distance_to(q) < r + 2.0:
				return true
	return absf(p.y - AuroraMap.path_z(p.x)) < r + 1.8 or (p.x > 170.0 and p.x < 264.0 and absf(p.y) < 27.0) or p.distance_to(AuroraMap.LAKE) < AuroraMap.LAKE_R + 1.0

## Siembra abetos por baldosas, con versión liviana de lejos.
func _plant(list: Array, near: float, far: float) -> void:
	var tiles := {}
	for q in list:
		var key := Vector2i(int(floor(q.origin.x / FIR_TILE)), int(floor(q.origin.z / FIR_TILE)))
		if not tiles.has(key):
			tiles[key] = []
		tiles[key].append(q)
	var bark := AuroraModels.solid("bark", 0.55, Color(0.62, 0.60, 0.62), 1.0)
	for key in tiles:
		var c := Vector3((key.x + 0.5) * FIR_TILE, tiles[key][0].origin.y, (key.y + 0.5) * FIR_TILE)
		for light in [false, true]:
			var parts := AuroraModels.fir(posmod(key.x * 2 + key.y, 3), light)
			for j in 2:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = parts[j]
				mm.instance_count = tiles[key].size()
				for i in tiles[key].size():
					mm.set_instance_transform(i, tiles[key][i].translated(-c))
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				mi.position = c
				mi.material_override = bark if j == 0 else AuroraModels.needles()
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				mi.extra_cull_margin = 2.0
				if light:
					mi.visibility_range_begin = near
					mi.visibility_range_end = far if j == 1 else minf(far, 130.0)
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if near > 40.0 and c.x > 2000.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				else:
					mi.visibility_range_end = near
				add_child(mi)

func _forest() -> void:
	var list := []
	var i := 0
	for q in AuroraMap.solids():
		if q[3] == "fir":
			list.append(Transform3D(_turn(i * 1.7, _rng.randf_range(0.82, 1.12)), _at(q[0], -0.1)))
		i += 1
	for j in 5200:  # la ladera de atrás, tupida; adelante, sólo abajo donde no tapa
		var p := Vector2(_rng.randf_range(-70, 575), _rng.randf_range(-150, 84))
		var inside := p.y > -27.0 and p.y < 27.0 and p.x > -16.0
		if inside or (p.y > 0.0 and p.y < 36.0) or _busy(p, 1.2):
			continue
		if p.y < -27.0 and AuroraMap.n(p.x * 1.4, p.y * 1.4) < -0.02 + 0.25 * smoothstep(-70.0, -150.0, p.y):  # claros
			continue
		if p.distance_to(AuroraMap.LAKE) < 32.0 or (p.x > 340.0 and p.y > 0.0):
			continue
		list.append(Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(0.6, 1.25)), _at(p, -0.2)))
	_plant(list, NEAR_FIR, FAR_FIR)

func _stones() -> void:
	var a := AuroraModels.solid("rocks_a", 0.95, Color(1.25, 1.35, 1.55))
	var b := AuroraModels.solid("rocks_b", 0.85, Color(1.1, 1.2, 1.35))
	b.set_shader_parameter("yields", 0.0)
	for m in [AuroraModels.ice(0.05, 2.4, false), AuroraModels.ice(0.0, 2.4, false, Color(0.42, 0.16, 0.80)), AuroraModels.ice(0.0, 3.4)]:
		m.set_shader_parameter("yields", 0.0)  # un bloque nunca se vuelve trama; las agujas de la cueva tampoco
	var i := 0
	for q in AuroraMap.solids():
		if q[3] == "rock":
			_dress(CineKit.mesh("rocks_a", 4), a, Transform3D(_turn(i * 2.1).scaled(Vector3(q[1] * 1.12, q[2] / 1.12, q[1] * 1.12)), _at(q[0], -0.12)), FAR)
			for k in 3:
				var s: Vector2 = q[0] + Vector2.from_angle(i + k * 2.2) * (q[1] + _rng.randf_range(0.1, 0.7))
				_dress(CineKit.mesh("rocks_b", (i + k) % 7), b, Transform3D(_turn(k * 2.0 + i, _rng.randf_range(0.3, 0.6)), _at(s, -0.14)), 60.0)
		i += 1
	for j in 150:
		var p := Vector2(_rng.randf_range(-40, 480), _rng.randf_range(-46, 25))
		if _busy(p, 1.4):
			continue
		var big := p.y < -28.0
		_dress(CineKit.mesh("rocks_a" if big else "rocks_b", j % 6), a if big else b, Transform3D(_turn(j * 1.3, _rng.randf_range(1.4, 3.4) if big else _rng.randf_range(0.2, 0.7)), _at(p, -0.4 if big else -0.1)), 150.0 if big else 55.0)
	var log_ := AuroraModels.solid("log", 0.6, Color(0.72, 0.68, 0.66))
	log_.set_shader_parameter("yields", 0.0)
	for j in 46:
		var p := Vector2(_rng.randf_range(92, 170), _rng.randf_range(-24, 24))
		if not _busy(p, 1.6):
			_dress(CineKit.mesh("log", 0), log_, Transform3D(_turn(_rng.randf() * TAU, _rng.randf_range(1.0, 1.7)), _at(p, 0.05)), 70.0)

# ---------------------------------------------------------------- lugares

## Fuego completo: [llama, brasas, luz]. `lit` lo prende o apaga.
func _fire(at: Vector3, size: float, energy: float, reach_: float, coals := true) -> Array:
	var f := _put(AuroraModels.fire_card(), Transform3D(Basis().scaled(Vector3.ONE * size), at + Vector3(0, 1.05 * (1.0 if coals else 0.15), 0)))
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var c: MeshInstance3D = null
	if coals:
		c = _put(AuroraModels.coals(), Transform3D(Basis().scaled(Vector3(size, 1, size)), at))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := _glow(at + Vector3(0, 2.0, 0), Color(1.0, 0.52, 0.20), energy, reach_)
	l.light_volumetric_fog_energy = 1.4
	l.set_meta("full", energy)
	for n in [f, c]:
		if n != null:
			n.set_meta("fire", true)  # los prende y apaga la vista
	return [f, c, l]

func light_fire(q: Array, amount: float, now: float) -> void:
	q[0].visible = amount > 0.02
	q[0].set_instance_shader_parameter("strong", amount)
	if q[1] != null:
		q[1].visible = amount > 0.0
	q[2].visible = amount > 0.0
	q[2].light_energy = q[2].get_meta("full") * amount * (0.90 + 0.10 * sin(now * 13.0 + q[2].position.x) + 0.06 * sin(now * 23.0))

func _village() -> void:
	for i in AuroraMap.HOUSES.size():
		var q: Vector2 = AuroraMap.HOUSES[i]
		var to := Vector2(AuroraMap.FIRE.x if absf(q.x - 26.0) < 14.0 else q.x + 3.0, 0) - q
		var yaw := atan2(to.x, to.y)
		if q.y > 0.0:
			yaw = PI + 0.5 * sin(i * 2.0)
		_put(AuroraModels.house(i % 6), Transform3D(_turn(yaw), _at(q, -0.12)))
		var front := Vector2(sin(yaw), cos(yaw))
		var l := _glow(_at(q + front * 3.6, 1.6), Color(1.0, 0.60, 0.26), 2.6, 9.0)
		windows.append(l)
	for i in 5:  # las casas de más arriba, en la ladera
		var p := Vector2(8 + i * 17, -36 - 7 * (i % 2))
		_put(AuroraModels.house(i % 6), Transform3D(_turn(0.3 * sin(i * 3.0)), _at(p, -0.6)))
		windows.append(_glow(_at(p + Vector2(0, 3.6), 1.6), Color(1.0, 0.60, 0.26), 2.2, 9.0))
	for q in [Vector2(6, -5), Vector2(17, 8), Vector2(33, -7), Vector2(50, 9), Vector2(57, -5), Vector2(72, 4), Vector2(86, 5)]:
		if _busy(q, 0.2):
			continue
		_put(AuroraModels.lamp_post(), Transform3D(_turn(q.x), _at(q)))
		_glow(_at(q, 2.6), Color(1.0, 0.62, 0.28), 1.5, 6.5)
	for i in 26:
		var p := Vector2(-8 + i * 3.7 + 0.5 * sin(i * 2.0), -15.5 + 1.2 * sin(i * 0.9) if i % 3 else 22.5)
		if not _busy(p, 1.0):
			_put(AuroraModels.fence(), Transform3D(_turn(0.15 * sin(i * 1.7)), _at(p)), self, 90.0)
	hearth = _fire(_at(AuroraMap.FIRE), 2.0, 5.0, 17.0, false)
	hearth[2].shadow_enabled = true
	var rock := AuroraModels.solid("rocks_b", 0.85, Color(1.1, 1.2, 1.35))
	for i in 12:
		var a := TAU * i / 12.0
		_dress(CineKit.mesh("rocks_b", i % 7), rock, Transform3D(_turn(a * 3.0, 0.36), _at(AuroraMap.FIRE + Vector2.from_angle(a) * 1.45, -0.05)))
	var wood := AuroraModels.solid("log", 0.0, Color(0.42, 0.34, 0.30))
	for i in 7:
		var a := TAU * i / 7.0 + 0.3
		_dress(CineKit.mesh("log", 0), wood, Transform3D((Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.72)).scaled(Vector3.ONE * 0.52), _at(AuroraMap.FIRE + Vector2.from_angle(a) * 0.45, 0.45)))
	for i in 5:  # troncos para sentarse
		var a := TAU * i / 5.0 + 0.6
		_dress(CineKit.mesh("log", 0), AuroraModels.solid("log", 0.6, Color(0.72, 0.68, 0.66)), Transform3D(_turn(-a + PI * 0.5, 1.0), _at(AuroraMap.FIRE + Vector2.from_angle(a) * 4.6, 0.12)))

func _cavern() -> void:
	var shell := _put(AuroraModels.cave(), Transform3D.IDENTITY)
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var i := 0
	for q in AuroraMap.solids():
		if q[3] == "pillar":
			_put(AuroraModels.stalagmite(i % 4), Transform3D(_turn(i * 1.9), _at(q[0])))
			_put(AuroraModels.ceiling_spikes(i % 6), Transform3D(_turn(i, 1.3), Vector3(q[0].x, 12.2, q[0].y))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			i += 1
	for x in CURTAINS:
		var c := _put(AuroraModels.curtain(_curtains.size()), Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_curtains.append(c)
		for sg in [-1.0, 1.0]:  # luz de atrás: la cortina se ve encendida
			var l := _glow(Vector3(x + 3.0, 5.5, sg * 8.0), Color(0.25, 0.72, 1.0) if sg < 0.0 else Color(0.45, 0.45, 1.0), 4.0, 13.0)
			l.light_volumetric_fog_energy = 2.5
			l.light_specular = 0.0
	for j in 44:  # los costados: bosque de agujas que sube hacia la pared
		var x := 178.0 + 78.0 * (j / 2) / 22.0 + _rng.randf_range(-1.2, 1.2)
		var z := (1.0 if j % 2 == 0 else -1.0) * _rng.randf_range(13.5, 20.0)
		if CURTAINS.any(func(q): return absf(q - x) < 1.6):
			continue
		var big := lerpf(0.55, 1.5, (absf(z) - 13.5) / 6.5)
		_put(AuroraModels.stalagmite(j % 4) if j % 3 > 0 else AuroraModels.shards(j % 5), Transform3D(_turn(j * 1.7, big * (1.0 if j % 3 > 0 else 1.5)), Vector3(x, AuroraMap.FLOOR - 0.1, z)))
	for j in 12:
		_put(AuroraModels.ceiling_spikes(j % 6), Transform3D(_turn(j, 1.4), Vector3(180.0 + j * 6.4, 12.4, _rng.randf_range(-13, 13)))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for q in [Vector3(186, 6, -15), Vector3(206, 7, -17), Vector3(224, 6, -15), Vector3(243, 7, -17)]:
		var l := _glow(q, Color(0.20, 0.66, 1.0), 5.0, 18.0)
		l.light_specular = 0.0
		l.light_volumetric_fog_energy = 2.0
	for x in [191.0, 213.0, 240.0]:  # la luna entra por una grieta del techo
		var s := SpotLight3D.new()
		s.light_color = Color(0.72, 0.88, 1.0)
		s.light_energy = 14.0
		s.light_specular = 0.0  # reflejado en el piso de hielo era un punto blanco quemado
		s.spot_range = 22.0
		s.spot_angle = 24.0
		s.spot_attenuation = 0.6
		s.light_volumetric_fog_energy = 5.0
		s.shadow_enabled = true
		s.distance_fade_enabled = true
		s.distance_fade_begin = 50.0
		add_child(s)
		s.look_at_from_position(Vector3(x + 5.0, 14.5, -9.0), Vector3(x, 0, -1.0), Vector3.RIGHT)
	add_child(_hill)
	var a := AuroraModels.solid("rocks_a", 0.95, Color(1.25, 1.35, 1.55))
	for x in [AuroraMap.CAVE.x - 1.5, AuroraMap.CAVE.y + 1.5]:  # boca de roca y hielo
		for k in 11:
			var t := PI * k / 10.0
			var z := -cos(t) * 14.5
			_dress(CineKit.mesh("rocks_a", k % 6), a, Transform3D(Basis(Vector3(1, 0, 0), t).rotated(Vector3.UP, k).scaled(Vector3.ONE * _rng.randf_range(2.6, 3.6)), Vector3(x, 0.4 + sin(t) * 8.4, z)))
			if k > 1 and k < 9:
				_put(AuroraModels.ceiling_spikes(k % 6), Transform3D(_turn(k, 0.55), Vector3(x, 0.2 + sin(t) * 7.4, z * 0.93)))
	var m := MeshKit.new()  # el cerro que la cubre, visto desde afuera
	var rs := []
	for j in 27:
		var t := j / 26.0
		var ring := PackedVector3Array()
		for k in 25:
			var b := PI * k / 24.0
			var fat := 1.0 + 0.18 * AuroraMap.n(t * 160.0, k * 9.0)
			ring.append(Vector3(lerpf(AuroraMap.CAVE.x - 1.0, AuroraMap.CAVE.y + 1.0, t), -1.0 + sin(b) * (10.5 + 9.0 * sin(PI * t)) * fat, -cos(b) * (19.0 + 15.0 * sin(PI * t)) * fat))
		rs.append(ring)
	m.color = Color.BLACK
	m.rings(rs, false)
	_put(m.commit(_snow), Transform3D.IDENTITY, _hill)

## Las campanas miran a la cámara (con un poco de abanico) y las de adelante son más grandes.
static func bell_turn(i: int) -> float:
	var d := AuroraMap.bell(i) - AuroraMap.LAKE
	return atan2(-0.80, 0.60) + 0.22 * (d.x * 0.60 + d.y * 0.80) / AuroraMap.BELL_R

static func bell_size(i: int) -> float:
	var d := (AuroraMap.bell(i) - AuroraMap.LAKE) / AuroraMap.BELL_R
	return 1.28 + 0.17 * (d.y * 0.60 - d.x * 0.80)

func _frozen_lake() -> void:
	for i in 26:
		var a := TAU * i / 26.0 + 0.1
		var p := AuroraMap.LAKE + Vector2.from_angle(a) * (AuroraMap.LAKE_R + _rng.randf_range(0.6, 2.6))
		if absf(p.y) < 4.5:
			continue
		if i % 3 == 0:
			_put(AuroraModels.shards(i % 5), Transform3D(_turn(i, _rng.randf_range(0.6, 1.1)), _at(p)))
		else:
			_dress(CineKit.mesh("rocks_b", i % 7), AuroraModels.solid("rocks_b", 0.85, Color(1.1, 1.2, 1.35)), Transform3D(_turn(i, _rng.randf_range(0.5, 1.1)), _at(p, -0.1)))
	for i in AuroraMap.BELLS:
		var p := AuroraMap.bell(i)
		var d := p - AuroraMap.LAKE
		_put(AuroraModels.bell_frame(), Transform3D(_turn(bell_turn(i), bell_size(i)), _at(p + d.normalized() * 0.6)))
	for i in 5:
		_glow(_at(AuroraMap.LAKE + Vector2.from_angle(TAU * i / 5.0) * 15.0, 2.5), Color(0.30, 0.80, 1.0), 1.6, 11.0).light_specular = 0.0

func _walls() -> void:
	for g in AuroraMap.GATES:
		var wall := Node3D.new()
		add_child(wall)
		_gates.append(wall)
		_gate_open.append(0.0)
		var z := -AuroraMap.HALF - 3.0
		if g > 250.0 and g < 270.0:
			z = -12.0
		while z < (12.5 if g > 250.0 and g < 270.0 else AuroraMap.HALF + 4.0):
			_put(AuroraModels.wall(int(absf(z)) % 3), Transform3D(_turn(0.0 if int(z) % 2 == 0 else PI, 0.85), Vector3(g + sin(z) * 0.5, AuroraMap.height(g, z) - 0.2, z)), wall)
			z += 4.0
		var l := _glow(_at(Vector2(g, 0), 2.5), Color(0.25, 0.70, 1.0), 2.4, 10.0)
		l.reparent(wall)

func _summit() -> void:
	for i in 9:  # piedras paradas alrededor del mirador
		var a := lerpf(PI * 0.92, PI * 2.08, i / 8.0)
		var p := AuroraMap.PACK + Vector2.from_angle(a) * 11.0
		_dress(CineKit.mesh("rocks_a", i % 6), AuroraModels.solid("rocks_a", 0.95, Color(1.25, 1.35, 1.55)), Transform3D(_turn(i).scaled(Vector3(0.9, 2.3 + 0.7 * sin(i * 2.0), 0.9)), _at(p, -0.5)))
	for q in AuroraMap.DRIFTS:
		for sg in [-1.0, 1.0]:
			_dress(CineKit.mesh("rocks_a", int(q) % 6), AuroraModels.solid("rocks_a", 0.95, Color(1.25, 1.35, 1.55)), Transform3D(_turn(q * sg, 2.2), _at(Vector2(q, AuroraMap.path_z(q) + sg * 8.6), -0.5)))
	var x := 346.0
	while x < 446.0:
		_put(AuroraModels.lamp_post(), Transform3D(_turn(1.2), _at(Vector2(x, AuroraMap.path_z(x) - 5.2))))
		_glow(_at(Vector2(x + 0.3, AuroraMap.path_z(x) - 5.0), 2.6), Color(1.0, 0.62, 0.28), 1.8, 8.0)
		x += 13.0

func _circus() -> void:
	var c := _at(AuroraMap.ARENA)
	_grid(c.x - 84.0, c.x + 84.0, c.z - 104.0, c.z + 48.0, 1.5, AuroraMap.height, func(x: float, _y: float, z: float) -> Color:
		var d := Vector2(x, z).distance_to(AuroraMap.ARENA)
		return Color(0.5 * smoothstep(20.0, 16.0, d), 0.55 * smoothstep(14.0, 9.0, d + 6.0 * AuroraMap.n(x * 4.0, z * 4.0)), 0), _snow)
	var peaks := func(px: float, pz: float) -> float:
		var d := Vector2(px, pz).distance_to(AuroraMap.ARENA)
		return AuroraMap.height(px, pz) - 2.0 * smoothstep(96.0, 80.0, d) + smoothstep(90.0, 330.0, d) * (190.0 if pz < 40.0 else 10.0) * ridge(px + 500.0, pz)
	_grid(c.x - 700.0, c.x + 700.0, c.z - 800.0, c.z + 200.0, 12.0, peaks, func(_a: float, _b: float, _d: float) -> Color: return Color.BLACK, _snow)
	for i in AuroraMap.FIRES.size():
		var at := _at(AuroraMap.ARENA + AuroraMap.FIRES[i])
		_put(AuroraModels.bowl(true), Transform3D(_turn(i), at))
		bowls.append(_fire(at, 1.35, 4.2, 14.0))
	for i in 15:  # agujas de hielo y roca alrededor, abierto adelante
		var a := lerpf(PI * 0.94, PI * 2.06, i / 14.0)
		var p := AuroraMap.ARENA + Vector2.from_angle(a) * _rng.randf_range(23.0, 26.0)
		if i % 2 == 0:
			_put(AuroraModels.shards(i % 5), Transform3D(_turn(i, _rng.randf_range(2.0, 3.4)), _at(p, -0.6)))
			_glow(_at(p, 3.0), Color(0.24, 0.66, 1.0), 2.4, 12.0)
		else:
			_dress(CineKit.mesh("rocks_a", i % 6), AuroraModels.solid("rocks_a", 0.95, Color(1.25, 1.35, 1.55)), Transform3D(_turn(i).scaled(Vector3(2.4, 4.6, 2.4)), _at(p, -1.0)))
	var list := []
	for i in 420:
		var a := _rng.randf() * TAU
		var p := AuroraMap.ARENA + Vector2.from_angle(a) * _rng.randf_range(31.0, 82.0)
		if sin(a) < 0.25 and AuroraMap.n(p.x * 1.4, p.y * 1.4) > -0.06:
			list.append(Transform3D(_turn(i, _rng.randf_range(0.7, 1.3)), _at(p, -0.3)))
	_plant(list, NEAR_FIR, FAR_FIR)
	_prize(Color("b99cff"), c + Vector3(0, 1.6, 2.0))

# ---------------------------------------------------------------- la gran bajada

static func slope(x: float, d: float) -> float:
	var out := absf(x)
	return AuroraMap.wave(d) + 0.3 * smoothstep(8.0, 15.0, out) + 0.25 * AuroraMap.n(x * 2.0, d * 2.0) * smoothstep(3.0, 14.0, out) + smoothstep(16.0, 64.0, out) * (13.0 + 14.0 * AuroraMap.n(x * 1.2 + 40.0, d * 0.9)) + smoothstep(60.0, 210.0, out) * (18.0 + 105.0 * ridge(x * 1.6, d * 1.2))

## Columnas de la malla: juntas en el medio, separadas a los costados.
static func _lane(i: int) -> float:
	var u := (i - 22) / 22.0
	return u * 34.0 + signf(u) * pow(absf(u), 3.2) * 260.0

func _slope() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 12
	var total := AdventureBase.FLY_LENGTH
	var d := -120.0
	var nx := 44
	var nz := 30
	while d < total + 700.0:
		var k := MeshKit.new()
		var hs := []
		for iz in nz + 3:
			var row := PackedFloat32Array()
			for ix in nx + 3:
				row.append(slope(_lane(ix - 1), d + (iz - 1) * 4.0))
			hs.append(row)
		k.color = Color.BLACK
		for iz in nz + 1:
			for ix in nx + 1:
				var wide := _lane(ix + 1) - _lane(ix - 1)
				k.vert(Vector3(_lane(ix), hs[iz + 1][ix + 1], -iz * 4.0), Vector3((hs[iz + 1][ix] - hs[iz + 1][ix + 2]) / wide, 1.0, (hs[iz + 2][ix + 1] - hs[iz][ix + 1]) / 8.0))
		for iz in nz:
			for ix in nx:
				var i := ix + iz * (nx + 1)
				k.tri(i, i + 1, i + nx + 1)
				k.tri(i + 1, i + nx + 2, i + nx + 1)
		_put(k.commit(_snow), Transform3D(Basis(), FLIGHT + Vector3(0, 0, -d)), self, 1100.0)
		d += 120.0
	var list := []
	d = -60.0
	while d < total + 420.0:
		for q in 5:
			var x := (1.0 if q % 2 == 0 else -1.0) * (19.5 + 46.0 * pow(r.randf(), 1.5))
			var at := d + r.randf_range(-6, 6)
			if AuroraMap.n(x * 1.5, at * 0.8) > -0.12:
				list.append(Transform3D(_turn(r.randf() * TAU, r.randf_range(0.75, 1.35)), FLIGHT + Vector3(x, slope(x, at) - 0.3, -at)))
		d += 7.0
	_plant(list, 60.0, 300.0)
	d = 60.0
	var i := 0
	var a := AuroraModels.solid("rocks_a", 0.95, Color(1.25, 1.35, 1.55))
	while d < total + 300.0:
		var t := d / total
		for sg in [-1.0, 1.0]:
			var x: float = sg * r.randf_range(19.0, 30.0)
			var at := FLIGHT + Vector3(x, slope(x, d) - 0.6, -d)
			if t > 0.42 and (i + int(sg)) % 2 == 0:
				_put(AuroraModels.shards(i % 5), Transform3D(_turn(i, r.randf_range(1.6, 3.6)), at), self, 260.0)
			else:
				_dress(CineKit.mesh("rocks_a", i % 6), a, Transform3D(_turn(i, r.randf_range(1.6, 4.2)), at), 260.0)
		d += 26.0
		i += 1
	for q in 7:  # arcos de hielo para pasar por abajo
		var at := 420.0 + q * 740.0
		var m := MeshKit.new()
		m.paint(Color("a8dcff"))
		for k in 30:
			var b := PI * k / 29.0
			var dir := Vector3(cos(b), sin(b), 0)
			AuroraModels.shard(m, Vector3(cos(b) * 19.0, sin(b) * 15.0 - 1.0, 0), dir + Vector3(0, 0, 0.3 * sin(k * 2.0)), 1.9, 3.2 + 1.6 * sin(k * 1.7), 6, k)
			AuroraModels.shard(m, Vector3(cos(b) * 19.0, sin(b) * 15.0 - 1.0, 0), Vector3(-sin(b), cos(b), 0), 1.6, 3.4, 6, k)
		_put(m.commit(AuroraModels.ice(0.1, 2.3)), Transform3D(Basis(), FLIGHT + Vector3(0, AuroraMap.wave(at), -at)), self, 420.0)

# ---------------------------------------------------------------- nieve que cae

func _snowfall() -> void:
	_flake_mat = AuroraModels.shader("flakes")
	var k := MeshKit.new()
	for i in FLAKES[3]:
		k.color = Color(_rng.randf(), _rng.randf(), _rng.randf())
		k.rough = _rng.randf()
		k.metal = _rng.randf()
		var o := k.vert(Vector3(-1, -1, 0), Vector3.BACK, Vector2(0, 0))
		k.vert(Vector3(1, -1, 0), Vector3.BACK, Vector2(1, 0))
		k.vert(Vector3(1, 1, 0), Vector3.BACK, Vector2(1, 1))
		k.vert(Vector3(-1, 1, 0), Vector3.BACK, Vector2(0, 1))
		k.idx.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
	_flakes.mesh = k.commit(_flake_mat)
	_flakes.custom_aabb = AABB(Vector3(-9000, -900, -9000), Vector3(18000, 1800, 18000))
	_flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flakes.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_flakes)

# ---------------------------------------------------------------- pisadas

## Pisada que no se borra (los rastros de la misión 2). `kind`: el tipo de bicho.
func keep_print(p: Vector2, a: float, kind: int, side: float) -> void:
	var key := Vector2i((p / (SPAN / CELLS)).floor())
	if not _prints.has(key):
		_prints[key] = []
	_prints[key].append([p, a, kind, side])
	var slot := Vector2i(posmod(key.x, CELLS), posmod(key.y, CELLS))
	if _owner.get(slot) == key:
		_paw(p, a, kind, side)

func forget_prints() -> void:
	_prints.clear()
	_owner.clear()

## Hunde la nieve en un óvalo. `along` = largo, `wide` = ancho, en metros.
func press(p: Vector2, a: float, along: float, wide: float, deep := 1.0) -> void:
	var s := DOTS / SPAN
	var r := maxf(along, wide) + 0.09
	var dir := Vector2.from_angle(a)
	for y in range(int(floor((p.y - r) * s)), int(ceil((p.y + r) * s)) + 1):
		for x in range(int(floor((p.x - r) * s)), int(ceil((p.x + r) * s)) + 1):
			var d := Vector2((x + 0.5) / s, (y + 0.5) / s) - p
			var q := Vector2(d.dot(dir) / along, d.cross(dir) / wide).length()
			var v := int(255.0 * deep * smoothstep(1.35, 0.75, q))
			if v > 0:
				var i := posmod(x, DOTS) + posmod(y, DOTS) * DOTS
				if _dots[i] < v:
					_dots[i] = v
	_fresh = true

func _paw(p: Vector2, a: float, kind: int, side: float) -> void:
	var f := Vector2.from_angle(a)
	var s := f.orthogonal() * side
	match kind:
		0:  # lobezno que renguea: tres pisadas y una pata que se arrastra
			for q in [Vector2(0.34, 0.17), Vector2(0.0, -0.17), Vector2(-0.34, 0.17)]:
				var c: Variant = p + f * q.x + s * q.y
				press(c, a, 0.10, 0.085)
				for t in [-0.7, 0.0, 0.7]:
					press(c + f.rotated(t) * 0.145, a, 0.04, 0.035)
			press(p - s * 0.24 - f * 0.05, a, 0.42, 0.035, 0.8)
		1:  # liebre: dos largas adelante, dos chiquitas atrás
			for q in [-1.0, 1.0]:
				press(p + f * 0.22 + s * 0.11 * q, a, 0.17, 0.055)
				press(p - f * (0.16 + 0.10 * q) + s * 0.03 * q, a, 0.06, 0.05)
		2:  # ciervo: pezuñas partidas
			for q in [-1.0, 1.0]:
				press(p + s * 0.13 + f.orthogonal() * 0.052 * q, a + 0.10 * q, 0.15, 0.036)
		3:  # pájaro: tres dedos y uno atrás
			for t in [-0.6, 0.0, 0.6]:
				press(p + s * 0.11 + f.rotated(t) * 0.12, a + t, 0.12, 0.026)
			press(p + s * 0.11 - f * 0.10, a, 0.08, 0.024)
		4:  # oso: ancha y con garras
			press(p + s * 0.22, a, 0.24, 0.18)
			for t in 5:
				press(p + s * 0.22 + f.rotated((t - 2) * 0.32) * 0.36, a, 0.05, 0.036)

func _recenter(c: Vector2) -> void:
	var size := SPAN / CELLS
	var mid := Vector2i((c / size).round())
	var px := DOTS / CELLS
	for y in range(mid.y - CELLS / 2, mid.y + CELLS / 2):
		for x in range(mid.x - CELLS / 2, mid.x + CELLS / 2):
			var key := Vector2i(x, y)
			var slot := Vector2i(posmod(x, CELLS), posmod(y, CELLS))
			if _owner.get(slot) == key:
				continue
			_owner[slot] = key
			for q in px:
				var from := slot.x * px + (slot.y * px + q) * DOTS
				for w in px:
					_dots[from + w] = 0
			_fresh = true
			for q in _prints.get(key, []):
				_paw(q[0], q[1], q[2], q[3])
	_snow.set_shader_parameter("trail_at", Vector2(mid) * size)

## Huellas de quien pasa. `wide`: tamaño del pie.
func step_on(who: Variant, p: Vector2, gap := 0.52, wide := 0.15) -> void:
	var last: Array = _last.get(who, [p, 1.0])
	var d: Vector2 = p - last[0]
	if d.length() > 4.0:
		_last[who] = [p, 1.0]
	elif d.length() > gap:
		press(p + d.normalized().orthogonal() * last[1] * wide * 1.35, d.angle(), wide * 1.35, wide)
		_last[who] = [p, -last[1]]

## Surco continuo (patines del trineo, bolas que ruedan).
func groove(who: Variant, p: Vector2, wide: float) -> void:
	var last: Vector2 = _last.get(who, p)
	var d := p - last
	if d.length() > 6.0:
		_last[who] = p
	elif d.length() > 0.22:
		press((p + last) * 0.5, d.angle(), d.length() * 0.5 + 0.10, wide, 0.9)
		_last[who] = p

func trample(heroes: Array) -> void:
	var c := Vector2.ZERO
	var many := 0
	for h in heroes:
		if h.bubble <= 0.0 and h.p.x < 2500.0:
			c += Vector2(h.p.x, h.p.z)
			many += 1
			if h.ground:
				step_on(h, Vector2(h.p.x, h.p.z))
	if many > 0:
		_recenter(c / many)
	if _fresh:
		_fresh = false
		_map_img.set_data(DOTS, DOTS, false, Image.FORMAT_R8, _dots)
		_map.update(_map_img)

# ---------------------------------------------------------------- cada cuadro

func update(dt: float, cam: Vector3, focus: float) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("bloom_x", bloom)
		m.set_shader_parameter("breeze", breeze)
		m.set_shader_parameter("gale", gale)
		m.set_shader_parameter("focus_depth", focus)
		m.set_shader_parameter("aurora", aurora)
		m.set_shader_parameter("heroes_at", folk)
		m.set_shader_parameter("eye_at", cam)
		m.set_shader_parameter("moon", MOON.normalized())
	CrystalKit.tune(self)
	_sky_mat.set_shader_parameter("power", aurora)
	_sky_mat.set_shader_parameter("haze", _blown * 0.85)
	_snow.set_shader_parameter("drift", clampf(0.35 + _blown, 0.0, 1.0) * (1.0 - _calm))
	_fill.light_energy = 0.28 * aurora * (1.0 - 0.7 * _calm)
	for c: MeshInstance3D in _curtains:  # la que quedó entre la cámara y el grupo se abre
		var open := smoothstep(-7.0, -2.0, ahead_x - c.position.x)
		c.visible = open < 0.99 and _calm > 0.3
		c.set_instance_shader_parameter("gone", open)
	_hill.visible = cam.x < AuroraMap.CAVE.x - 13.0 or cam.x > AuroraMap.CAVE.y + 6.0
	_flakes.visible = _calm < 0.6
	for i in _gates.size():
		var g: Node3D = _gates[i]
		if _gate_open[i] > 0.0 and g.visible:  # la pared se hunde en la nieve
			_gate_open[i] += dt * 0.45
			g.position.y = -7.5 * smoothstep(1.0, 2.0, _gate_open[i])
			g.visible = _gate_open[i] < 2.0

## "village", "woods", "cave", "lake", "ridge", "ride", "storm" (final de la bajada) o "arena".
func mood(name: String, k: float) -> void:
	# color de niebla, densidad, volumen, luna, ambiente, exposición, viento, encierro
	var m: Array = {
		"village": [Color(0.060, 0.090, 0.170), 0.0034, 0.0045, 1.35, 0.27, 1.2, 0.15, 0.0],
		"woods": [Color(0.060, 0.100, 0.170), 0.0050, 0.0090, 1.6, 0.25, 1.2, 0.10, 0.0],
		"cave": [Color(0.045, 0.165, 0.290), 0.0085, 0.0080, 0.22, 0.46, 1.25, 0.0, 1.0],
		"lake": [Color(0.060, 0.100, 0.175), 0.0030, 0.0055, 1.35, 0.27, 1.2, 0.05, 0.0],
		"ridge": [Color(0.075, 0.110, 0.195), 0.0055, 0.0055, 1.35, 0.29, 1.2, 0.55, 0.0],
		"ride": [Color(0.070, 0.105, 0.190), 0.0022, 0.0, 1.15, 0.25, 1.2, 0.35, 0.0],
		"storm": [Color(0.105, 0.135, 0.225), 0.0055, 0.0, 1.0, 0.32, 1.2, 0.9, 0.0],
		"arena": [Color(0.060, 0.090, 0.180), 0.0032, 0.0045, 1.4, 0.28, 1.2, 0.25, 0.0],
	}[name]
	env.fog_light_color = env.fog_light_color.lerp(m[0], k)
	env.fog_density = lerpf(env.fog_density, m[1], k)
	env.volumetric_fog_density = lerpf(env.volumetric_fog_density, m[2], k)
	sun.light_energy = lerpf(sun.light_energy, m[3], k)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, m[4], k)
	env.tonemap_exposure = lerpf(env.tonemap_exposure, m[5], k)
	_blown = lerpf(_blown, m[6], k)
	_calm = lerpf(_calm, m[7], k)
	gale = 0.7 + 1.1 * _blown
	if name != _place:
		_place = name
		_show_part(1 if name == "arena" else (2 if name in ["ride", "storm"] else 0))
		var fast: bool = name in ["ride", "storm"]
		env.sdfgi_enabled = _ultra and not fast
		env.ssr_enabled = _level >= 2 and name in ["cave", "lake"]  # el hielo refleja lo que tiene arriba
		env.ssr_max_steps = 40
		env.ssr_fade_in = 0.2
		env.ssr_fade_out = 2.5
		# al cambiar el viento de golpe los copos saltan de lugar: se cambia sólo entre lugares
		_flake_mat.set_shader_parameter("blow", Vector2(1.2 + 5.0 * m[6], 0.3 + 0.8 * m[6]) if not fast else Vector2(0.8, 3.0))
		_flake_mat.set_shader_parameter("box", Vector3(26, 14, 26) if not fast else Vector3(46, 22, 60))
		_flake_mat.set_shader_parameter("size", 0.017 if not fast else 0.035)

func set_quality(level: int) -> void:
	_ultra = level >= 3
	_level = level
	CrystalKit.set_quality(level)
	_place = ""
	env.sdfgi_enabled = false
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.4
	env.sdfgi_energy = 1.0
	env.volumetric_fog_enabled = level >= 1
	env.ssao_enabled = level >= 1
	env.ssil_enabled = _ultra
	env.ssil_intensity = 0.8
	_eye.dof_blur_far_enabled = level >= 2
	sun.shadow_enabled = level >= 1
	hearth[2].shadow_enabled = level >= 2
	_flake_mat.set_shader_parameter("many", FLAKES[level] / float(FLAKES[3]))

func set_focus(distance: float) -> void:
	_eye.dof_blur_far_distance = distance + 14.0
	_eye.dof_blur_far_transition = 50.0
	_eye.dof_blur_amount = 0.05
