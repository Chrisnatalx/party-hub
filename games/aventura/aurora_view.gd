## Dibuja el capítulo 4: cámara baja en diagonal, braseros, rastros, bloques, campanas, trineo,
## lobos y el coloso de escarcha.
class_name AuroraView
extends AdventureStage

const NEAR := 7.4
const DUSTS := 900
const WHITE := Color("dfeaff")
const WOLF := 2.2  # tamaño de los lobos de montar
const PIECES := [1, 2, 0]  # en qué orden pierde la armadura

var sim: AuroraSim
var _dir := Vector3(0.80, 0.0, -0.60)  # hacia dónde mira la cámara
var _tilt := 13.0
var _light := OmniLight3D.new()
var _bowls: Array = []  # [llama, brasas, luz]
var _dens: Array = []  # [nodo, tapón, tapón helado]
var _laid := -1  # etapa cuyos rastros ya están en la nieve
var _blocks: Array = []  # por sala: nodos
var _sockets: Array = []  # [apagado, prendido, sala, casilla]
var _bells: Array = []  # [nodo, badajo, [ángulo, velocidad]]
var _orbs: Array = []
var _sled := Node3D.new()
var _sled_fire: Array = []
var _drifts: Array = []
var _balls: Array = []
var _imps: Array = []
var _cub := {}
var _pack: Array = []  # lobos que llegan
var _frost := {}  # persona -> material de escarcha
var _ice := {}  # persona -> hielo que la encierra
var _boss := Node3D.new()
var _beast := MeshInstance3D.new()
var _head := Node3D.new()
var _armor: Array = []
var _core := MeshInstance3D.new()
var _rear := [0.0, 0.0]
var _nod := [Vector2.ZERO, Vector2.ZERO]
var _sag := 0.0
var _gape := 0.0
var _fan: Array = []  # [borde, relleno]
var _lean := 0.0
var _steps: Array = [[0.0, -1.0, 0.0], [0.0, -1.0, 0.0], [0.0, -1.0, 0.0], [0.0, -1.0, 0.0]]
var _dust: MultiMesh
var _dust_mat: ShaderMaterial
var _dust_i := 0
var _pelts: Array = []  # [malla, cadera, largo del pelo]
var _end := 0.0

func setup(p_sim: AuroraSim, p_world: AdventureWorld) -> void:
	sim = p_sim
	_sim = p_sim
	world = p_world
	focus = sim.center
	wave = AuroraMap.wave
	_fire = Color("9affd8")
	for h in sim.heroes:
		_add_body(h)
		var b: MeshInstance3D = _bodies[h].body
		var s := MeshInstance3D.new()
		s.mesh = DunesModels.scarf(h.color)
		b.add_child(s)
		_frost[h] = AuroraModels.shader("frost", {"limb": 1})
		b.material_overlay = _frost[h]
		_shade(b, StandardMaterial3D.new())
		var cold := _node(AuroraModels.block(false), Vector3.ZERO)
		cold.scale = Vector3(0.72, 0.98, 0.72)
		_ice[h] = cold
	_route()
	for i in AuroraMap.BOWLS.size():
		var at := AuroraMap.ground(AuroraMap.BOWLS[i])
		var pair: bool = sim.pairs.has(i)
		_node(AuroraModels.bowl(pair), at)
		_bowls.append(_w()._fire(at, 1.25 if pair else 1.0, 3.6, 13.0))
	for i in 5:
		_dens.append([_node(AuroraModels.den(), Vector3.ZERO), _node(AuroraModels.plug(false), Vector3.ZERO), _node(AuroraModels.plug(true), Vector3.ZERO)])
	for i in AuroraMap.ROOMS.size():
		var row := []
		for j in sim.blocks[i].size():
			var pair: bool = sim.heavy[i].has(j)
			var n := _node(AuroraModels.block(pair), Vector3.ZERO)
			var t := MeshInstance3D.new()
			t.mesh = AuroraModels.block_trim(pair)
			n.add_child(t)
			row.append(n)
		_blocks.append(row)
		for q in AuroraMap.cells(i, "o"):
			var c := AuroraMap.cell(i, q)
			var at := Vector3(c.x, AuroraMap.FLOOR, c.y)
			var warm := world._glow(at + Vector3(0, 0.9, 0), Color(1.0, 0.70, 0.30), 1.5, 4.5)
			_sockets.append([_node(AuroraModels.socket(false), at), _node(AuroraModels.socket(true), at), i, q, null, warm])
			warm.light_specular = 0.2
	for i in AuroraMap.BELLS:
		var p := AuroraMap.bell(i)
		var d := p - AuroraMap.LAKE
		var size := AuroraWorld.bell_size(i)
		var n := _node(AuroraModels.bell(), AuroraMap.ground(p + d.normalized() * 0.6, 3.25 * size))
		n.rotation.y = AuroraWorld.bell_turn(i)
		n.scale = Vector3.ONE * 1.18 * size
		var c := MeshInstance3D.new()
		c.mesh = AuroraModels.clapper()
		n.add_child(c)
		_bells.append([n, c, [0.0, 0.0], 0.0])
	for i in 4:
		var o := _node(_orb(), Vector3.ZERO)
		var l := OmniLight3D.new()
		l.omni_range = 7.0
		l.light_energy = 2.4
		l.light_specular = 0.15
		o.add_child(l)
		_orbs.append([o, l])
	var body := MeshInstance3D.new()
	body.mesh = AuroraModels.sled()
	var wood: ShaderMaterial = body.mesh.surface_get_material(0).duplicate()
	wood.set_shader_parameter("yields", 0.0)  # van arriba: no se vuelve trama
	wood.set_shader_parameter("whole", 1.0)
	body.material_override = wood
	_w()._mats.append(wood)
	_sled.add_child(body)
	add_child(_sled)
	_sled_fire = _w()._fire(Vector3.ZERO, 0.62, 3.0, 11.0, false)
	for q in _sled_fire:
		if q != null:
			q.reparent(_sled, false)
	_sled_fire[0].position = Vector3(2.35, 0.95, 0)
	_sled_fire[2].position = Vector3(2.35, 2.0, 0)
	for x in AuroraMap.DRIFTS:
		_drifts.append(_node(AuroraModels.drift(), AuroraMap.ground(Vector2(x, AuroraMap.path_z(x)))))
	_cub = _wolf(0, true)
	for i in 8:
		var w := _wolf(i % 4, false)
		w.root.scale = Vector3.ONE * WOLF
		_pack.append(w)
	_make_boss()
	_effects()
	_dust_mat = AdventureLook.shader("dust")
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	_dust = _multi(card, DUSTS, _dust_mat, true)
	for j in DUSTS:
		_dust.set_instance_custom_data(j, Color(-99, 0.01, 0, 0))
	_setup_camera()
	refresh()
	still(self)

func _w() -> AuroraWorld:
	return world as AuroraWorld

static func _orb() -> Mesh:
	return AuroraModels._once("orb", func():
		var k := MeshKit.new()
		k.paint(Color.WHITE, 0.3, 0.0, 1.0).ball(Vector3.ZERO, Vector3.ONE * 0.24, 14, 9)
		return k.commit(AuroraModels.prop(0.0)))

func _route() -> void:
	_setup_route(AuroraModels.hoop(), AuroraModels.ball(), func(i: int) -> Mesh: return CineKit.mesh("rocks_a", i % 6))
	var i := 0
	for n in get_children():
		if n is MeshInstance3D and n.visibility_range_end == 500.0:
			var q: Array = sim.pillars[i]
			n.material_override = AuroraModels.solid("rocks_a", 0.95, Color(1.25, 1.35, 1.55))
			n.scale = Vector3(q[2] * 1.05, 2.6, q[2] * 1.05)
			n.rotation.y = i * 1.9
			n.position = _sky(Vector2(q[1], -0.4), q[0])
			i += 1
	for q in sim.ramps:
		_node(AuroraModels.ramp(), _sky(Vector2(q[1], 0), q[0])).visibility_range_end = 420.0

## La sombra la hace una copia sin pelo: si no, cada capa se dibuja otra vez por cada sombra.
func _shade(n: MeshInstance3D, mat: Material) -> void:
	var c := MeshInstance3D.new()
	c.mesh = n.mesh
	c.material_override = mat
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	c.extra_cull_margin = n.extra_cull_margin
	n.add_child(c)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.set_meta("shade", c)

func _pose_beast(n: MeshInstance3D, key: String, v: Variant) -> void:
	n.set_instance_shader_parameter(key, v)
	n.get_meta("shade").set_instance_shader_parameter(key, v)
	if n.has_meta("more"):  # lo que va encima: la montura
		n.get_meta("more").set_instance_shader_parameter(key, v)

## Lobo listo para moverse: {root, body, phase, run, yaw}.
func _wolf(coat: int, pup: bool) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var n := MeshInstance3D.new()
	n.mesh = AuroraModels.wolf(coat, pup)
	n.extra_cull_margin = 1.0
	root.add_child(n)
	_pelts.append([n, 1.0, 0.10 if pup else 0.12])
	_shade(n, AuroraModels.shader("beast", {"hip": 1.0}))
	return {"root": root, "body": n, "phase": coat * 1.3, "run": 0.0, "yaw": 0.0, "at": Vector3.ZERO, "wings": []}

func _mount(c: Color) -> Dictionary:
	var w := _wolf(_bodies.size() % 4, false)
	var s := MeshInstance3D.new()
	s.mesh = AuroraModels.saddle(c)
	s.material_override = AuroraModels.shader("beast", {"hip": 1.0})
	s.layers = 3
	w.root.add_child(s)
	w.body.set_meta("more", s)
	return w

func _setup_camera() -> void:
	super._setup_camera()
	camera.fov = 52.0
	camera.near = 0.15
	camera.far = 1700.0
	_light.light_color = Color("ffe2c4")  # alumbra sólo a los personajes (capa 2): de noche se tienen que leer
	_light.light_energy = 1.5
	_light.omni_range = 46.0
	_light.omni_attenuation = 0.35
	_light.light_specular = 0.3
	_light.light_volumetric_fog_energy = 0.0
	_light.light_cull_mask = 2
	_light.position = Vector3(-2.5, 2.2, 0.5)
	camera.add_child(_light)

## Con mucha gente cada personaje se ve más chico: menos capas de pelo, que son lo que más pesa.
func set_quality(level: int) -> void:
	level = maxi(0, level - (2 if sim.heroes.size() > 5 else (1 if sim.heroes.size() > 3 else 0)))
	for b: MeshInstance3D in _plush:
		b.material_override = CineKit.fur(level)
		b.layers = 3
	for h in _bodies:
		for f: MeshInstance3D in _bodies[h].feet + [_bodies[h].arm]:
			f.material_override = CineKit.skin()
			f.layers = 3
	for q in _pelts:
		q[0].material_override = AuroraModels.pelt(level, q[1], q[2])
		q[0].layers = 3

func steer(stick: Vector2) -> Vector2:
	if sim.flying():
		return stick
	return Vector2(-_dir.z, _dir.x) * stick.x - Vector2(_dir.x, _dir.z) * stick.y

# ---------------------------------------------------------------- estado de la misión

func refresh() -> void:
	for i in AuroraMap.GATES.size():
		if sim.wall() > AuroraMap.GATES[i] + 1.0:
			world.open_gate(i, sim.step_time > 1.0 or sim.time < 0.1)

func bloom_goal() -> float:
	var from: float = [6.0, 92.0, 176.0, 266.0, 336.0, 470.0, 520.0, 1470.0, 1900.0][sim.step]
	var to: float = [88.0, 170.0, 260.0, 330.0, 456.0, 500.0, 520.0, 1530.0, 1900.0][sim.step]
	return lerpf(from, to, part())

## 0..1: cuánto falta de la misión.
func part() -> float:
	if sim.step == AuroraSim.Step.SLED:
		return clampf((sim.sled - AuroraMap.SLED_FROM) / (AuroraMap.SLED_END - AuroraMap.SLED_FROM), 0.0, 1.0)
	if sim.flying():
		return clampf(sim.dist / sim.fly_length, 0.0, 1.0)
	return clampf(float(sim.done_count()) / sim.goal(), 0.0, 1.0)

func place() -> String:
	if sim.flying():
		return "storm" if sim.dist > sim.fly_length * 0.62 else "ride"
	if sim.in_arena():
		return "arena"
	if tour >= 0.0:
		return "village"
	var x := sim.center.x
	return "village" if x < 91.0 else ("woods" if x < 173.0 else ("cave" if x < 262.0 else ("lake" if x < 332.0 else "ridge")))

# ---------------------------------------------------------------- cada cuadro

func draw(dt: float) -> void:
	now += dt
	for m: ShaderMaterial in [_spark_mat, _dust_mat, _mark_mat]:
		m.set_shader_parameter("now", now)
	for e in sim.events:
		_event(e)
	sim.events.clear()
	var ahead := _ahead()
	var want := bloom_goal()
	var first := now < 0.2
	if sim.won():
		_end += dt
		world.bloom = 1506.0 + pow(_end, 2.0) * 9.0
	else:
		if absf(world.bloom - want) > 500.0:
			world.bloom = want
		world.bloom = lerpf(world.bloom, want, 1.0 - exp(-0.9 * dt)) if not first else want
	var power := 1.45 if sim.won() else (0.55 if tour >= 0.0 else 0.14 + 0.86 * (sim.step + part()) / 8.0)
	_w().aurora = power if first else lerpf(_w().aurora, power, 1.0 - exp(-0.7 * dt))
	world.mood(place(), 1.0 if first else 1.0 - exp(-1.1 * dt))
	var folk := PackedVector4Array()
	for i in 8:
		var h: AdventureBase.Hero = sim.heroes[i] if i < sim.heroes.size() else null
		folk.append(Vector4(h.p.x, h.p.y + 1.1, h.p.z, 1.0) if h != null and not sim.flying() and tour < 0.0 and (sim.step != AuroraSim.Step.SLED or sim.sled_mode == "push") else Vector4.ZERO)
	_w().folk = folk
	_w().ahead_x = sim.center.x
	world.update(dt, camera.position, reach if not sim.flying() and not sim.in_arena() and tour < 0.0 else 0.0)
	world.trample(sim.heroes)
	world.show_crystal(_end)
	for h in sim.heroes:
		if sim.flying():
			_draw_rider(h, dt, ahead)
		else:
			_draw_hero(h, dt, ahead)
	_spin_stars()
	_draw_route(dt)
	_draw_shots()
	_draw_village(dt)
	_draw_tracks(dt)
	_draw_blocks(dt)
	_draw_bells(dt)
	_draw_sled(dt)
	_draw_imps(dt)
	_draw_cub(dt)
	_draw_pack(dt)
	_draw_boss(dt)
	_ambient(dt)
	_move_camera(dt)

func _draw_hero(h: AdventureBase.Hero, dt: float, ahead: float) -> void:
	super._draw_hero(h, dt, ahead)
	var b: Dictionary = _bodies[h]
	var f: OmniLight3D = b.flame
	f.light_energy *= 0.6
	f.position = Vector3(0.95, 1.5, 1.35)
	f.light_specular = 0.2
	if h.ground and h.bubble <= 0.0 and not AuroraMap.icy(h.p.x, h.p.z):
		b.root.position.y -= 0.09  # se hunde un poco
	var stuck: bool = sim.frozen.has(h)
	var cold := 1.0 if stuck else (clampf(1.0 - h.air / AdventureBase.AIR, 0.0, 1.0) * 0.9 if sim.chilly() else 0.0)
	_frost[h].set_shader_parameter("cold", lerpf(float(_frost[h].get_shader_parameter("cold") if _frost[h].get_shader_parameter("cold") != null else 0.0), cold, 1.0 - exp(-5.0 * dt)))
	if sim.chilly() and cold > 0.35 and not stuck:  # tirita
		b.body.position.x += sin(now * 47.0 + h.id) * 0.018 * cold
	_ice[h].visible = stuck
	if stuck:
		_ice[h].position = b.root.position - Vector3(0, 0.2, 0)
		_ice[h].rotation.y = b.yaw
	var fast := Vector2(h.v.x, h.v.z).length()
	if h.ground and fast > 4.0 and not AuroraMap.icy(h.p.x, h.p.z) and _rng.randf() < dt * 16.0:
		dust(h.p + Vector3(_rng.randf_range(-0.2, 0.2), 0.08, _rng.randf_range(-0.2, 0.2)), Vector3(-h.v.x * 0.15, _rng.randf_range(0.8, 1.8), -h.v.z * 0.15), 0.12, 0.6, Color(WHITE, 0.55), 4.0, 1.0, 1.6)
	if h.bubble <= 0.0 and fmod(now + h.id * 0.83, 2.7) < dt:  # aliento
		var face := Vector3(sin(b.yaw), 0, cos(b.yaw))
		for i in 3:
			dust(b.root.position + Vector3(0, 1.52, 0) + face * 0.62, face * _rng.randf_range(0.5, 0.9) + Vector3(0, 0.25, 0), 0.07, 1.1, Color(WHITE, 0.26), -0.2, 1.5, 3.0)

func _draw_rider(h: AdventureBase.Hero, dt: float, ahead: float) -> void:
	var b: Dictionary = _bodies[h]
	var w: Dictionary = b.dragon
	var d: Node3D = w.root
	_ice[h].visible = false
	d.visible = h.safe <= 0.0 or fmod(now * 12.0 + h.id * 0.37, 1.0) < 0.75
	var f := h.f + h.fv * ahead
	var at := sim.dist + AdventureBase.FLY_SPEED * ahead
	d.scale = Vector3.ONE
	d.position = _sky(Vector2(f.x, maxf(0.0, f.y) - 0.06), at)
	var air := clampf(h.f.y / 1.6, 0.0, 1.0)
	var hill := atan((AuroraMap.wave(at + 2.0) - AuroraMap.wave(at - 2.0)) / 4.0)
	b.lean = lerpf(b.lean, h.fv.x * 0.020, 1.0 - exp(-8.0 * dt))
	b.squash = lerpf(b.squash, 0.0, 1.0 - exp(-7.0 * dt))
	w.phase += dt * lerpf(13.5, 5.0, air)
	var beat := sin(w.phase)
	d.rotation = Vector3(-hill * (1.0 - air) - clampf(h.fv.y * 0.026, -0.45, 0.45) * air + 0.05 * beat * (1.0 - air), PI - h.fv.x * 0.022, b.lean)
	d.scale = Vector3.ONE * WOLF
	d.position.y += 0.16 * maxf(0.0, beat) * (1.0 - air) - b.squash * 0.5
	var hang: Vector3 = spring(b.hang, Vector3(h.fv.x * 0.012, clampf(-h.fv.y * 0.012, -0.15, 0.15), -0.10), 60.0, 7.0, dt)
	_pose_beast(w.body, "gait", Vector4(w.phase, lerpf(1.0, 0.75, air), clampf(-h.fv.x * 0.03, -0.4, 0.4), 0.05 - 0.2 * air))
	_pose_beast(w.body, "hang", hang)
	var root: Node3D = b.root
	root.visible = d.visible
	root.transform = Transform3D(d.basis.orthonormalized() * 1.25, d.position + d.basis * Vector3(0, 1.42 + 0.10 * sin(w.phase - 0.09) * lerpf(1.0, 0.75, air), -0.08))
	b.body.position = Vector3.ZERO
	b.body.rotation = Vector3(0.24 + 0.06 * beat - 0.12 * air, 0, 0)
	b.body.scale = Vector3.ONE
	_pose(b, h, clampf(-h.fv.x * 0.04, -0.4, 0.4), -0.1, 1.0, 0.0)
	for i in 2:
		b.feet[i].position = Vector3((i * 2 - 1) * 0.42, -0.12, 0.22)
	b.arm.rotation.x = 0.5 + 0.15 * beat
	for q in ["leaf", "fruit", "flame", "bubble"]:
		b[q].visible = false
	if h.f.y <= 0.02 and d.visible:
		for i in 2:
			if _rng.randf() < dt * 46.0 / (1.0 + sim.heroes.size() * 0.15):
				dust(d.position + Vector3(_rng.randf_range(-0.6, 0.6), 0.1, 1.2), Vector3(-h.fv.x * 0.4 + _rng.randf_range(-2, 2), _rng.randf_range(1.5, 4.5), 7.0), 0.34, 0.6, Color(WHITE, 0.6), 7.0, 0.8, 1.8)

func _draw_route(dt: float) -> void:
	super._draw_route(dt)
	for i in _storms.size():
		if _storms[i].visible:
			_storms[i].scale = Vector3.ONE * 1.5
			_storms[i].position.y = _sky(Vector2.ZERO, sim.foes[i][0]).y + 1.3
			_storms[i].rotation = Vector3(now * 4.0 + i, 0.3, -sin(sim.foes[i][3] * 1.2) * 2.6)

## Púas que brotan: asoman apenas se avisan y crecen cuando se acerca el grupo.
func _bolt(i: int, x: float, d: float, dt: float) -> void:
	while _bolts.size() <= i:
		_bolts.append(_node(AuroraModels.spikes_up(), Vector3.ZERO))
	var n: MeshInstance3D = _bolts[i]
	n.visible = true
	n.position = _sky(Vector2(x, -0.2), d)
	n.rotation.y = d
	var grow := smoothstep(62.0, 34.0, d - sim.dist)
	n.scale = Vector3(0.6 + 0.4 * grow, 0.08 + 0.95 * grow + 0.06 * sin(grow * 9.0), 0.6 + 0.4 * grow)
	if grow > 0.0 and grow < 1.0 and _rng.randf() < dt * 60.0:
		dust(n.position + _jit(1.0), Vector3(_rng.randf_range(-3, 3), _rng.randf_range(3, 7), 0), 0.4, 0.7, Color(WHITE, 0.7), 9.0, 0.8, 1.4)

# ---------------------------------------------------------------- aldea

func _draw_village(dt: float) -> void:
	var here := sim.center.x < 140.0 and not sim.flying() and not sim.in_arena()
	_w().light_fire(_w().hearth, 1.0, now)
	for i in _bowls.size():
		var v: float = sim.embers[i]
		_w().light_fire(_bowls[i], 0.0 if v <= 0.0 else (1.0 if v >= 1.0 else 0.16 + v * 0.45), now)
		if here and v > 0.0 and _rng.randf() < dt * (9.0 if v >= 1.0 else 4.0):
			spark(AuroraMap.ground(AuroraMap.BOWLS[i], 1.5) + _jit(0.3), Vector3(_rng.randf_range(-0.3, 0.6), 2.2, 0), 0.05, 1.5, Color("ffb050"), -0.6, 0.5)
	if here and _rng.randf() < dt * 14.0:
		spark(AuroraMap.ground(AuroraMap.FIRE, 1.4) + _jit(0.6), Vector3(_rng.randf_range(-0.4, 0.8), 2.8, 0), 0.06, 2.0, Color("ffb050"), -0.8, 0.4)
	if here:  # humo de las chimeneas
		for q in AuroraMap.HOUSES:
			if absf(q.x - sim.center.x) < 45.0 and _rng.randf() < dt * 1.6:
				dust(AuroraMap.ground(q, 6.2), Vector3(0.9, 1.3, 0.2), 0.5, 5.5, Color(0.42, 0.48, 0.62, 0.20), -0.05, 0.12, 3.4)

# ---------------------------------------------------------------- huellas

func _draw_tracks(dt: float) -> void:
	var on := sim.step == AuroraSim.Step.TRACKS
	if on and _laid != sim.stage and not sim.dens.is_empty():
		_laid = sim.stage
		for i in sim.dens.size():
			_lay(sim.from, sim.dens[i][0], sim.dens[i][1], i + sim.stage * 7)
	elif not on:
		_laid = -1
	for i in _dens.size():
		var show_: bool = on and i < sim.dens.size()
		for n in _dens[i]:
			n.visible = show_
		if not show_:
			continue
		var q: Array = sim.dens[i]
		var at := AuroraMap.ground(q[0], -0.1)
		for n in _dens[i]:
			n.position = at
		_dens[i][1].visible = q[2] > 0 and not sim.lid_on()
		_dens[i][2].visible = q[2] > 0 and sim.lid_on()
		_dens[i][1].scale = Vector3(1, 0.6 + 0.2 * q[2], 1)
		if q[2] > 0 and _rng.randf() < dt * 3.0:
			spark(at + Vector3(_rng.randf_range(-0.7, 0.7), 0.9, _rng.randf_range(-0.7, 0.7)), Vector3(0, 1.0, 0), 0.07, 1.2, Color("bfe0ff"), 0.0, 0.4)

func _lay(a: Vector2, b: Vector2, kind: int, seed_i: int) -> void:
	var path := AuroraMap.trail(a, b, seed_i)
	var gap: int = [2, 3, 2, 2, 2][kind]  # cada cuántos pasos de medio metro hay una marca
	var side := 1.0
	for i in range(3 + seed_i % 2, path.size() - 3, gap):
		_w().keep_print(path[i], (path[i + 1] - path[i - 1]).angle(), kind, side)
		side = -side

# ---------------------------------------------------------------- bloques

func _draw_blocks(dt: float) -> void:
	var show_ := sim.step >= AuroraSim.Step.TRACKS and sim.step <= AuroraSim.Step.BELLS
	var room := sim.room_now() if sim.step == AuroraSim.Step.BLOCKS else -1
	for i in _blocks.size():
		for j in _blocks[i].size():
			var n: MeshInstance3D = _blocks[i][j]
			var b: Dictionary = sim.blocks[i][j]
			n.visible = show_
			var at := Vector3(b.p.x, AuroraMap.FLOOR - (0.10 if b.set else 0.0), b.p.y)
			if n.position.distance_to(at) > 9.0 and now > 0.2:
				n.scale = Vector3.ONE * 0.02
			n.position = at
			var full := 1.0
			if room == i and sim.melt > 0.0 and not b.set:
				full = smoothstep(0.0, 2.2, sim.melt)
				if _rng.randf() < dt * 26.0:
					dust(at + _jit(1.0), Vector3(0, 1.4, 0), 0.4, 1.0, Color(WHITE, 0.35), -0.6, 0.6, 2.0)
			n.scale = n.scale.lerp(Vector3(1, maxf(0.02, full), 1), 1.0 - exp(-7.0 * dt))
			n.set_instance_shader_parameter("heat", 0.0)
			if b.at != b.to and _rng.randf() < dt * 80.0:  # astillas al resbalar
				var d := Vector2(b.to - b.at).normalized()
				dust(at + Vector3(-d.x * 1.3 + _rng.randf_range(-0.8, 0.8), 0.1, -d.y * 1.3 + _rng.randf_range(-0.8, 0.8)), Vector3(-d.x * 2.0, _rng.randf_range(0.6, 2.0), -d.y * 2.0), 0.16, 0.7, Color(WHITE, 0.6), 4.0, 1.0, 1.6)
	for q in _sockets:
		var lit: bool = show_ and sim.blocks[q[2]].any(func(b): return b.set and b.at == q[3])
		q[0].visible = show_ and not lit
		q[1].visible = lit
		q[5].visible = show_ and not lit
		q[5].light_energy = 1.5 + 0.7 * sin(now * 2.6)
		if lit and q[4] == null:
			q[4] = world._glow(q[0].position + Vector3(0, 2.2, 0), Color(0.35, 1.0, 0.75), 6.0, 13.0)
			q[4].light_volumetric_fog_energy = 3.0
		elif q[4] != null:
			q[4].visible = lit

# ---------------------------------------------------------------- campanas

func _draw_bells(dt: float) -> void:
	var near := absf(sim.center.x - AuroraMap.LAKE.x) < 70.0 and not sim.flying()
	for q in _bells:
		q[0].visible = near
		if near:
			q[0].rotation.x = spring(q[2], 0.02 * sin(now * 0.9 + q[0].position.x), 46.0, 1.5, dt)
			q[1].rotation.x = -q[0].rotation.x * 0.7
			q[3] = maxf(0.0, q[3] - dt * 0.9)
	var on := sim.step == AuroraSim.Step.BELLS and now > 0.05
	for i in _orbs.size():
		var o: Node3D = _orbs[i][0]
		o.visible = on and i < sim.lights.size() and not sim.lights[i][2]
		if not o.visible:
			continue
		var q: Array = sim.lights[i]
		var t := clampf(sim.beat_t / sim.beat_long, 0.0, 1.0)
		var a := AuroraMap.ground(AuroraMap.bell(q[0]), 2.6)
		var b := AuroraMap.ground(AuroraMap.bell(q[1]), 2.6)
		var mid := AuroraMap.ground(AuroraMap.LAKE, 5.4)
		var c := Color("c08cff") if sim.chord else Color("8affc8")
		o.position = a.lerp(mid, t).lerp(mid.lerp(b, t), t)
		o.scale = Vector3.ONE * (1.0 + 0.7 * smoothstep(0.75, 1.0, t))
		_orbs[i][1].light_color = c
		if _rng.randf() < dt * 60.0:
			spark(o.position + _jit(0.12), _jit(0.4), 0.17, 0.9, c, 0.0, 1.0)

# ---------------------------------------------------------------- trineo

func _draw_sled(dt: float) -> void:
	var s := sim.step == AuroraSim.Step.SLED
	var x := sim.sled if s else (AuroraMap.SLED_FROM if sim.step < AuroraSim.Step.SLED else AuroraMap.SLED_END + 4.0)
	_sled.visible = not sim.flying() and not sim.in_arena() and sim.center.x > 250.0
	var ahead := _ahead() * sim.sled_v if s else 0.0
	x += ahead
	var z := sim.sled_z if s else AuroraMap.path_z(x)
	var at := AuroraMap.ground(Vector2(x, z), 0.02)
	var front := AuroraMap.ground(Vector2(x + 1.6, AuroraMap.path_z(x + 1.6) + z - AuroraMap.path_z(x)), 0.02)
	var back := AuroraMap.ground(Vector2(x - 1.6, AuroraMap.path_z(x - 1.6) + z - AuroraMap.path_z(x)), 0.02)
	at.y = maxf(at.y, (front.y + back.y) * 0.5)
	var dir := (front - back).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	_sled.transform = Transform3D(Basis(dir, side.cross(dir), side), at)
	_w().light_fire(_sled_fire, 0.9 if _sled.visible else 0.0, now)
	if s and _sled.visible:
		for sg in [-1.0, 1.0]:
			_w().groove("patin%s" % sg, Vector2(x, z) + Vector2(dir.z, -dir.x) * 0.78 * sg - Vector2(dir.x, dir.z) * 1.6, 0.09)
		if sim.sled_v > 4.0:
			for i in 3:
				if _rng.randf() < dt * 60.0:
					dust(at + dir * 2.4 + side * _rng.randf_range(-1.0, 1.0), Vector3(_rng.randf_range(-2, 1), _rng.randf_range(1.5, 4.0), 0) + side * _rng.randf_range(-4, 4), 0.32, 0.8, Color(WHITE, 0.6), 7.0, 0.8, 1.8)
	for i in _drifts.size():
		var full := 1.0
		if s and i < sim.drifts.size():
			full = sim.drifts[i] / (3.0 + 1.6 * sim.heroes.size())
		elif sim.step > AuroraSim.Step.SLED:
			full = 0.0
		var n: Node3D = _drifts[i]
		n.visible = full > 0.0 and absf(n.position.x - sim.center.x) < 90.0
		n.scale = n.scale.lerp(Vector3(0.55 + 0.45 * full, 0.22 + 0.78 * full, 1.0), 1.0 - exp(-9.0 * dt))
	while _balls.size() < sim.balls.size():
		_balls.append(_node(AuroraModels.ball(), Vector3.ZERO))
	for i in _balls.size():
		_balls[i].visible = i < sim.balls.size()
		if not _balls[i].visible:
			continue
		var q: Array = sim.balls[i]
		_balls[i].position = AuroraMap.ground(q[0], q[2] * 0.86)
		_balls[i].rotation.x = q[0].y / q[2]
		_balls[i].scale = Vector3.ONE * q[2]
		_w().groove("bola%d" % i, q[0], q[2] * 0.5)
		if _rng.randf() < dt * 22.0:
			dust(_balls[i].position - Vector3(_rng.randf_range(-0.7, 0.7), q[2] * 0.6, 0.6), Vector3(0, 1.6, 1.2), 0.3, 0.8, Color(WHITE, 0.55), 4.0, 1.0, 1.8)

# ---------------------------------------------------------------- escarchitas, lobezno y manada

func _draw_imps(dt: float) -> void:
	while _imps.size() < sim.imps.size():
		var n := _node(AuroraModels.imp(), Vector3.ZERO)
		var f := MeshInstance3D.new()
		f.mesh = AuroraModels.imp_face()
		n.add_child(f)
		_imps.append(n)
	for i in _imps.size():
		var n: Node3D = _imps[i]
		n.visible = i < sim.imps.size() and sim.imps[i].away <= 1.2
		if not n.visible:
			continue
		var b: AuroraSim.Imp = sim.imps[i]
		n.scale = Vector3.ONE * (1.15 * smoothstep(1.2, 0.2, b.away) + 0.01)
		n.position = AuroraMap.ground(b.p, 0.10 * absf(sin(now * 9.0 + i)))
		if b.v.length() > 0.2:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(b.v.x, b.v.y), 1.0 - exp(-7.0 * dt))
		n.rotation.z = 0.14 * sin(now * 9.0 + i)

## Mueve un lobo hasta `at` con el paso que corresponde a lo que avanza.
func _trot(w: Dictionary, at: Vector3, look: Vector2, dt: float, nod := 0.0) -> void:
	var fresh: bool = w.at.distance_to(at) > 12.0
	var v: Variant = Vector3.ZERO if fresh or dt <= 0.0 else (at - w.at) / dt
	w.at = at
	var flat := Vector2(v.x, v.z)
	var speed: Variant = flat.length() / (w.root.scale.x)
	if speed > 0.4:
		look = flat
	w.yaw = lerp_angle(w.yaw, atan2(look.x, look.y), 1.0 if fresh else 1.0 - exp(-8.0 * dt))
	w.run = lerpf(w.run, clampf(speed / 6.0, 0.0, 1.0), 1.0 - exp(-7.0 * dt))
	w.phase += dt * (2.0 + 11.0 * w.run)
	w.root.position = at - Vector3(0, 0.05, 0)
	w.root.rotation = Vector3(0, w.yaw, 0)
	_pose_beast(w.body, "gait", Vector4(w.phase, w.run, 0.35 * sin(now * 0.7 + w.phase * 0.1) * (1.0 - w.run), nod))

func _draw_cub(dt: float) -> void:
	var n: Node3D = _cub.root
	n.visible = sim.cub != Vector2.INF and not sim.flying() and not sim.in_arena() and tour < 0.0
	if not n.visible:
		return
	n.scale = Vector3.ONE * 0.74
	var riding: bool = sim.step == AuroraSim.Step.SLED and sim.sled_mode == "ride"
	var at := AuroraMap.ground(sim.cub)
	if riding:
		at = _sled.transform * Vector3(-2.35, 0.62, 0)
	var howl := 0.75 if sim.step == AuroraSim.Step.PACK and sim.wait > 0.0 else 0.0
	_trot(_cub, at, Vector2(sin(_cub.yaw), cos(_cub.yaw)), dt, howl)
	if riding:
		_cub.root.rotation.y = PI * 0.5
	else:
		_w().step_on("lobezno", sim.cub, 0.3, 0.075)

func _draw_pack(dt: float) -> void:
	var on := sim.step == AuroraSim.Step.PACK and sim.pack_t >= 0.0
	for i in _pack.size():
		var w: Dictionary = _pack[i]
		w.root.visible = on and i < maxi(4, sim.heroes.size() + 1)
		if not w.root.visible:
			w.at = Vector3.INF
			continue
		var a := lerpf(-1.9, 1.9, i / 7.0) + 0.15 * sin(i * 5.0)
		var far := lerpf(34.0, 5.6 + 1.2 * (i % 2), 1.0 - pow(1.0 - clampf((sim.pack_t - 0.12 * i) / 3.3, 0.0, 1.0), 2.0))
		var p := AuroraMap.PACK + Vector2.from_angle(a) * far
		_trot(w, AuroraMap.ground(p), AuroraMap.PACK - p, dt, 0.7 * smoothstep(3.6, 4.2, sim.pack_t))
		_w().step_on("lobo%d" % i, p, 0.6, 0.13)
		if w.run > 0.4 and _rng.randf() < dt * 26.0:
			dust(w.root.position + _jit(0.4), Vector3(0, 2.0, 0), 0.3, 0.7, Color(WHITE, 0.6), 5.0, 1.0, 1.8)

# ---------------------------------------------------------------- el coloso

func _make_boss() -> void:
	add_child(_boss)
	_beast.mesh = AuroraModels.colossus()
	_beast.extra_cull_margin = 6.0
	_boss.add_child(_beast)
	_pelts.append([_beast, AuroraModels.HIP, 0.12])
	_shade(_beast, AuroraModels.shader("beast", {"hip": AuroraModels.HIP, "giant": 1.0}))
	for line in [true, false]:
		var fan := _node(AuroraModels.fan(AuroraSim.CONE, line), Vector3.ZERO)
		fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fan.visible = false
		_fan.append(fan)
	_head.position = AuroraModels.NECK * AuroraModels.HIP
	_boss.add_child(_head)
	for i in 3:
		var row := []
		var many := AuroraModels.plates(i)
		for j in many.size():
			var n := MeshInstance3D.new()
			n.mesh = AuroraModels.plate(i, j)
			n.layers = 3
			n.position = many[j][0] * AuroraModels.HIP - (_head.position if i == 0 else Vector3.ZERO)
			(_head if i == 0 else _boss).add_child(n)
			row.append({"node": n, "home": n.position, "on": 1.0, "fall": -1.0, "at": Transform3D.IDENTITY, "v": Vector3.ZERO, "spin": Vector3.UP})
		_armor.append(row)
	var l := OmniLight3D.new()  # sólo para él: que el pelo y el hielo se lean contra la montaña
	l.light_color = Color("ffd9b0")
	l.light_energy = 3.2
	l.omni_range = 32.0
	l.omni_attenuation = 0.6
	l.light_cull_mask = 2
	l.light_volumetric_fog_energy = 0.0
	l.position = Vector3(-9.0, 13.0, 14.0)
	_boss.add_child(l)
	_core.mesh = AuroraModels.core()
	add_child(_core)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ff70d0")
	glow.light_energy = 5.0
	glow.omni_range = 11.0
	_core.add_child(glow)

func _draw_boss(dt: float) -> void:
	var on := sim.in_arena()
	_boss.visible = on
	_core.visible = on and sim.boss_mode == "open" and not sim.won()
	for i in _w().bowls.size():
		_w().light_fire(_w().bowls[i], (1.0 if sim.out[i] <= 0.0 else 0.0) if on else 1.0, now)
	if not on:
		return
	var won := sim.won()
	var open := sim.boss_mode == "open"
	var rise := smoothstep(0.3, 3.6, sim.boss_t) if sim.boss_mode == "wake" else 1.0
	var c := AuroraMap.ground(sim.boss_at())
	if rise > 0.0 and rise < 1.0:
		for i in 5:
			if _rng.randf() < dt * 45.0:
				var a := _rng.randf() * TAU
				dust(c + Vector3(cos(a) * 5.0, 0.2, sin(a) * 6.0), Vector3(cos(a) * 3.0, _rng.randf_range(4, 9), sin(a) * 3.0), 0.8, 1.2, Color(WHITE, 0.7), 8.0, 0.6, 1.6)
	# antes de pisar se para en las patas de atrás
	var stomp: bool = sim.boss_mode == "hunt" and sim.breath.is_empty() and (sim._attacks + 1) % 3 == 1 and sim._next_attack < 1.1
	var roar: bool = sim.boss_mode == "wake" and sim.boss_t > 3.0
	var rear: float = spring(_rear, 1.0 if stomp else (0.25 if roar else 0.0), 22.0 if stomp else 150.0, 9.0 if stomp else 17.0, dt)
	_sag = lerpf(_sag, 1.0 if open or won else 0.0, 1.0 - exp(-(5.0 if open else 2.2) * dt))
	var look := Vector2(0.20 * sin(now * 0.6), 0.04 * sin(now * 0.9) - 0.06)
	var gape := 0.12 + 0.06 * sin(now * 1.7)
	if not sim.breath.is_empty():
		look = Vector2(clampf(atan2(cos(sim.breath.a), sin(sim.breath.a)), -1.0, 1.0), -0.22 if sim.blowing() else 0.34)
		gape = 1.0 if sim.blowing() else 0.75
	elif open:  # rendido: la cabeza echada atrás deja el pecho a la vista
		look = Vector2(0.16 * sin(now * 1.6), 0.42 + 0.05 * sin(now * 2.7))
		gape = 0.45
	elif roar or won:
		look = Vector2(0.0, 0.30 if roar else -0.12 + 0.06 * sin(now * 1.3))
		gape = 1.0 if roar else 0.0
	spring(_nod, look, 46.0, 9.0, dt)
	_gape = lerpf(_gape, gape, 1.0 - exp(-7.0 * dt))
	var hip := AuroraModels.HIP
	var legs := Vector3(0, 0, -0.80 * hip)
	var tilt := Basis(Vector3.RIGHT, -0.42 * rear) * Basis(Vector3.BACK, _lean)
	var low := -0.30 * hip * _sag - 3.1 * hip * (1.0 - rise) + 0.03 * sin(now * 1.5)
	_boss.transform = Transform3D(tilt, c + Vector3(0, low, 0) + legs - tilt * legs)
	_walk_boss(dt, c, rise >= 1.0 and rear < 0.2)
	_pose_beast(_beast, "gait", Vector4(now * 1.5, 0.0, _nod[0].x, _nod[0].y))
	_pose_beast(_beast, "hang", Vector3(clampf(rear, 0.0, 1.2), _sag, _gape))
	_head.rotation = Vector3(-_nod[0].y, _nod[0].x, 0)
	_draw_plates(dt, open, won)
	if _core.visible:
		var p: Vector3 = _boss.transform * (AuroraModels.CHEST * hip)
		_core.position = p
		_core.rotation = Vector3(0, 0, sin(now * 0.7) * 0.3)
		_core.scale = Vector3.ONE * (1.80 + 0.14 * pow(maxf(0.0, sin(now * 5.0)), 3.0)) * smoothstep(0.0, 0.5, sim.boss_t)
		CrystalKit.react(_core, 1.0, smoothstep(0.1, 1.0, sim.boss_t), exp(-5.0 * sim.boss_t))  # se prende de la raíz a la punta al quedar a la vista
		if _rng.randf() < dt * 26.0:
			spark(p + _jit(1.0) + Vector3(0, 0, 0.8), Vector3(0, 1.4, 0), 0.2, 0.8, Color("ff9ae0"))
	var mouth: Vector3 = _boss.transform * (_head.position + _head.basis * (Vector3(0, -0.24, 0.98) * hip))
	if sim.breath.is_empty() and rise >= 1.0 and fmod(now, 4.19) < 1.1 and _rng.randf() < dt * 26.0:  # aliento
		var d := (_boss.transform.basis * _head.basis * Vector3(0, -0.25, 1.0)).normalized()
		dust(mouth + _jit(0.3), d * _rng.randf_range(2.5, 4.5), 0.45, 1.9, Color(WHITE, 0.30), -0.25, 1.1, 3.2)
	var warns: bool = not sim.breath.is_empty() and not sim.blowing()
	for i in 2:  # el borde aparece entero y el relleno avanza: cuando llega, sopla
		var full := clampf(sim.breath.t / AuroraSim.INHALE, 0.05, 1.0) if warns and i == 1 else 1.0
		_fan[i].visible = warns
		if warns:
			_fan[i].transform = Transform3D(Basis(Vector3.UP, -float(sim.breath.a)).scaled_local(Vector3.ONE * 27.0 * full), AuroraMap.ground(sim.boss_at(), 0.14))
	if not sim.breath.is_empty():
		var a: float = sim.breath.a
		if not sim.blowing():  # junta aire: la nieve va hacia la boca y se marca el abanico
			for i in 3:
				if _rng.randf() < dt * 50.0:
					var q := sim.boss_at() + Vector2.from_angle(a + _rng.randf_range(-0.3, 0.3)) * _rng.randf_range(9.0, 24.0)
					var s := AuroraMap.ground(q, _rng.randf_range(0.2, 1.6))
					dust(s, (mouth - s) * 1.3, 0.22, 0.7, Color(0.62, 0.86, 1.0, 0.6), 0.0, 0.1, 0.3, 1.5)
			if _rng.randf() < dt * 40.0:
				for sg in [-1.0, 1.0]:
					spark(AuroraMap.ground(sim.boss_at() + Vector2.from_angle(a + sg * AuroraSim.CONE) * _rng.randf_range(7.0, 28.0), 0.2), Vector3(0, 0.6, 0), 0.22, 0.5, Color("7ad0ff"))
		else:
			for i in 9:
				if _rng.randf() < dt * 60.0:
					var d := Vector2.from_angle(a + _rng.randf_range(-0.9, 0.9) * AuroraSim.CONE)
					dust(mouth + _jit(0.5), Vector3(d.x * 24.0, -9.0 + _rng.randf_range(-3.0, 3.0), d.y * 24.0), 0.8, 0.80, Color(0.80, 0.93, 1.0, 0.55), 0.0, 0.35, 2.6, 0.8)
					if i < 5:  # y al ras del piso, que es donde congela
						dust(AuroraMap.ground(sim.boss_at() + d * _rng.randf_range(7.0, 24.0), 0.5), Vector3(d.x * 14.0, 0.4, d.y * 14.0), 0.7, 0.5, Color(0.88, 0.96, 1.0, 0.60), 0.0, 0.2, 1.8, 0.8)
			_shake = maxf(_shake, 0.25)
	for q in sim.waves:  # la nieve se levanta en un aro
		for i in 5:
			if _rng.randf() < dt * 60.0:
				var a := _rng.randf_range(-0.2, PI + 0.2)
				var p: Vector2 = q[0] + Vector2.from_angle(a) * q[1]
				if p.distance_to(AuroraMap.ARENA) < AuroraMap.ARENA_R + 1.0:
					dust(AuroraMap.ground(p, 0.15), Vector3(cos(a) * 3.0, _rng.randf_range(2.2, 3.6), sin(a) * 3.0), 0.45, 0.55, Color(WHITE, 0.75), 9.0, 0.8, 1.2)
	if won and _rng.randf() < dt * 2.0:
		dust(mouth, Vector3(0, 0.6, 2.0), 0.5, 2.0, Color(WHITE, 0.3), -0.1, 0.8, 2.4)

## Cada pata queda clavada en la nieve hasta que el cuerpo se aleja; entonces da un paso y pisa.
func _walk_boss(dt: float, c: Vector3, steps: bool) -> void:
	var feet := Vector4.ZERO
	var lift := Vector4.ZERO
	var busy := _steps.any(func(q): return q[1] >= 0.0)
	for i in 4:
		var q: Array = _steps[i]  # [dónde apoya, avance del paso, de dónde salió]
		if absf(q[0] - sim.boss_x) > 4.0 or not steps:
			q[0] = sim.boss_x
			q[1] = -1.0
		var off: float = sim.boss_x - q[0]
		if q[1] < 0.0 and not busy and absf(off) > 0.55:
			busy = true
			q[1] = 0.0
			q[2] = q[0]
		if q[1] >= 0.0:
			q[1] += dt / 0.55
			var t := minf(1.0, q[1])
			q[0] = lerpf(q[2], sim.boss_x + signf(off) * 0.45, smoothstep(0.1, 0.9, t)) if t < 1.0 else q[0]
			lift[i] = 0.85 * sin(PI * t)
			if q[1] >= 1.0:
				q[1] = -1.0
				var at := c + Vector3(q[0] - sim.boss_x + (1.08 if i % 2 == 0 else -1.08) * AuroraModels.HIP * (1.0 if i < 2 else 0.55), 0.2, (0.8 if i < 2 else -0.75) * AuroraModels.HIP)
				puff(at, 9, 3.4, 0.5, 0.8, Color(WHITE, 0.6))
				shake(0.05)
		feet[i] = q[0] - sim.boss_x
	var hold := absf(lift.x) - absf(lift.y)
	_lean = lerpf(_lean, clampf(hold * -0.05, -0.05, 0.05), 1.0 - exp(-4.0 * dt))
	_pose_beast(_beast, "feet", feet)
	_pose_beast(_beast, "lift", lift)

## El hielo se va por placas: la que se derrite se suelta, cae, rebota y se hunde.
func _draw_plates(dt: float, open: bool, won: bool) -> void:
	var melted := clampf(1.0 - sim.ice / sim.ice_max, 0.0, 1.0)
	for i in 3:
		var row: Array = _armor[PIECES[i]]
		for j in row.size():
			var q: Dictionary = row[j]
			var n: MeshInstance3D = q.node
			var part := (j + 1.0) / (row.size() + 1.0)
			var there := i > sim.boss_phase
			var heat := 0.0
			if i == sim.boss_phase and not open:
				there = melted < part
				heat = clampf((melted - part + 0.45) / 0.45, 0.0, 1.0) if there else 0.0
			if won:
				there = false
			if not there and q.on > 0.5 and q.fall < 0.0:  # se suelta
				q.fall = 0.0
				q.at = n.global_transform
				var away: Vector3 = (q.at.origin - _boss.transform * Vector3(0, 1.4 * AuroraModels.HIP, 0)).normalized()
				q.v = Vector3(away.x * 3.5, 2.0 + _rng.randf() * 2.0, 2.5 + maxf(0.0, away.z) * 3.0)
				q.spin = Vector3(_rng.randf_range(0.6, 2.2), _rng.randf_range(-1, 1), _rng.randf_range(-1.6, 1.6))
				n.top_level = true
				burst(q.at.origin, 22, 7.0, 0.22, 0.8, Color("a8e0ff"), 9.0)
				puff(q.at.origin, 6, 3.0, 0.6, 0.9, Color(WHITE, 0.5), 2.0)
			if q.fall >= 0.0:
				q.fall += dt
				var t: Transform3D = q.at
				q.v.y -= 16.0 * dt
				t.origin += q.v * dt
				if q.spin.length() > 0.05:
					t.basis = t.basis.rotated(q.spin.normalized(), q.spin.length() * dt)
				var floor_ := AuroraMap.height(t.origin.x, t.origin.z) + 0.35
				if t.origin.y < floor_ and q.v.y < 0.0:
					if q.v.y < -4.0:
						puff(Vector3(t.origin.x, floor_, t.origin.z), 12, 5.0, 0.5, 0.8, Color(WHITE, 0.7))
						shake(0.10)
					t.origin.y = floor_
					q.v = Vector3(q.v.x * 0.45, -q.v.y * 0.22, q.v.z * 0.45)
					q.spin *= 0.4
				q.at = t
				var gone := smoothstep(1.6, 3.0, q.fall)
				t.origin.y -= gone * 1.6
				n.global_transform = t.scaled_local(Vector3.ONE * (1.0 - 0.6 * gone))
				heat = maxf(0.0, 0.6 - q.fall * 1.5)  # al caer se enfría
				q.on = 0.0
				if q.fall > 3.0:
					q.fall = -1.0
					n.top_level = false
					n.visible = false
			elif there:
				q.on = minf(1.0, q.on + dt * 1.6)  # si se vuelve a helar, crece
				n.visible = true
				n.transform = Transform3D(Basis().scaled(Vector3.ONE * lerpf(0.05, 1.0, smoothstep(0.0, 1.0, q.on)) * (1.0 - 0.14 * heat)), q.home)
				if heat > 0.1 and _rng.randf() < dt * 7.0 * heat:  # chorrea
					spark(n.global_position + _jit(0.8), Vector3(0, -1, 0), 0.10, 0.9, Color("a8e0ff"), 9.0, 0.2)
			else:
				q.on = 0.0
				n.visible = false
			n.set_instance_shader_parameter("heat", heat)

func _ambient(dt: float) -> void:
	if tour >= 0.0:
		return
	if sim.flying():
		if place() == "storm":  # aludes que acompañan a los costados
			for sg in [-1.0, 1.0]:
				for i in 3:
					if _rng.randf() < dt * 34.0:
						var x: float = sg * _rng.randf_range(20.0, 34.0)
						var d := sim.dist + _rng.randf_range(4.0, 75.0)
						dust(FLIGHTV + Vector3(x, AuroraWorld.slope(x, d) + 0.6, -d), Vector3(-sg * _rng.randf_range(3.0, 8.0), _rng.randf_range(1.0, 5.0), -20.0), 1.7, 1.7, Color(WHITE, 0.5), 2.0, 0.4, 2.2)
		return
	var c := sim.center
	if place() == "ridge" or place() == "arena":  # ventisca a ras del piso
		for i in 2:
			if _rng.randf() < dt * 16.0:
				var p := Vector2(c.x + _rng.randf_range(-24, 14), c.z + _rng.randf_range(-16, 10))
				dust(AuroraMap.ground(p, 0.3), Vector3(9.0, 0.3, 2.6), 0.7, 1.5, Color(WHITE, 0.12), 0.0, 0.1, 1.6, 3.0)
	if _rng.randf() < dt * 9.0:
		var p := Vector2(c.x + _rng.randf_range(-14, 20), c.z + _rng.randf_range(-16, 9))
		if p.x < world.bloom:
			spark(AuroraMap.ground(p, _rng.randf_range(0.3, 3.5)), Vector3(0.4, 0.25, 0.1), 0.055, 3.4, Color("a8ffe0"), 0.0, 0.2)

const FLIGHTV := AdventureWorld.FLIGHT

# ---------------------------------------------------------------- polvo de nieve

func dust(p: Vector3, v: Vector3, size: float, life: float, c: Color, gravity := 0.0, drag := 1.0, grow := 1.0, long := 0.0) -> void:
	var lit := Vector3(0.74, 0.90, 0.98) if sim.flying() else Vector3(0.50, 0.62, 0.80)  # no recibe luz: a tono con la nieve
	var i := _dust_i
	_dust_i = (_dust_i + 1) % DUSTS
	_dust.set_instance_transform(i, Transform3D(v, Vector3(size, gravity, drag), Vector3.BACK, p))
	_dust.set_instance_color(i, Color(c.r * lit.x, c.g * lit.y, c.b * lit.z, c.a))
	_dust.set_instance_custom_data(i, Color(now, life, grow, long))

func puff(p: Vector3, count: int, speed: float, size: float, life: float, c := Color(WHITE, 0.7), gravity := 6.0) -> void:
	for i in count:
		var d := Vector3(_rng.randfn(), absf(_rng.randfn()) * 0.9, _rng.randfn()).normalized()
		dust(p, d * speed * _rng.randf_range(0.4, 1.0), size * _rng.randf_range(0.8, 1.6), life * _rng.randf_range(0.7, 1.3), c, gravity * 0.6, 2.5, 1.6)

## De cerca, las chispas que se suman quedaban en un manchón: más chicas y más suaves.
func spark(p: Vector3, v: Vector3, size: float, life: float, c: Color, gravity := 0.0, drag := 2.0, grow := 0.0, shape := 0.0) -> void:
	var fire := shape > 0.5 and c.a > 0.9
	var k := 0.20 if fire else 0.45
	super.spark(p, v * (1.25 if fire else 1.0), size * (0.62 if fire else 0.7), life, Color(c.r * k, c.g * k * (0.62 if fire else 1.0), c.b * k * (0.35 if fire else 1.0), c.a), gravity, drag, grow, shape)

func mark(p: Vector3, r: float, life: float, kind: float, c: Color) -> void:
	if kind > 0.0:
		super.mark(p, r, life, kind, c)
		return
	for i in 22:
		var a := TAU * i / 22.0
		var d := Vector3(cos(a), 0, sin(a))
		spark(p + d * 0.4 + Vector3(0, 0.25, 0), d * r * 1.1 + Vector3(0, 0.8, 0), 0.13, 0.9, c, 1.5, 2.0)

# ---------------------------------------------------------------- cámara

func _move_camera(dt: float) -> void:
	var j := _jolt(dt)
	var slow := _ease(dt)
	if tour >= 0.0:  # baja del cielo a la aldea
		var t := smoothstep(0.0, 1.0, tour)
		camera.position = Vector3(lerpf(-46.0, -9.0, t), lerpf(38.0, 5.6, t), lerpf(34.0, 9.5, t))
		camera.look_at(Vector3(lerpf(40.0, 22.0, t), lerpf(44.0, 3.0, pow(t, 0.8)), lerpf(-60.0, -3.0, t)))
		world.set_focus(200.0)
		focus = sim.center
		return
	if sim.flying():
		_follow_ride(j, slow)
		return
	var box := _crowd()
	var c: Vector3 = box[0]
	var half: Vector3 = box[1]
	var spread := maxf(0.0, Vector2(half.x, half.z).length() - 0.8)
	var least := NEAR
	var pitch := 13.0
	var dir := Vector3(0.80, 0, -0.60)
	match sim.step:
		AuroraSim.Step.EMBERS:
			least = 8.2
			pitch = 10.0
		AuroraSim.Step.TRACKS:  # hay que leer las huellas
			least = 10.5
			pitch = 33.0
		AuroraSim.Step.BLOCKS:
			dir = Vector3(1, 0, -0.10).normalized()
			var i := sim.room_now()
			if i >= 0:
				var rows: Array = AuroraMap.ROOMS[i].rows
				var mid := (AuroraMap.cell(i, Vector2i.ZERO) + AuroraMap.cell(i, Vector2i(rows[0].length() - 1, rows.size() - 1))) * 0.5
				var k := smoothstep(22.0, 11.0, absf(c.x - mid.x))
				c = c.lerp(Vector3(mid.x - 0.6, AuroraMap.FLOOR, mid.y), 0.75 * k)
				least = lerpf(11.0, 14.5 + 0.9 * rows.size(), k)
				pitch = lerpf(18.0, 35.0, k)
		AuroraSim.Step.BELLS:
			var k := smoothstep(26.0, 14.0, absf(c.x - AuroraMap.LAKE.x))
			c = c.lerp(AuroraMap.ground(AuroraMap.LAKE), 0.72 * k)
			least = lerpf(9.0, 23.5, k)
			pitch = lerpf(16.0, 27.0, k)
		AuroraSim.Step.SLED:
			c = c.lerp(AuroraMap.ground(Vector2(sim.sled + 1.0, sim.sled_z), 0.4), 0.5)
			least = 11.0 if sim.sled_mode == "push" else 9.5
			pitch = 17.0
			dir = Vector3(0.88, 0, -0.47)
		AuroraSim.Step.PACK: least = 11.0
	if sim.in_arena():
		dir = Vector3(0, 0, -1)
		c = Vector3(lerpf(AuroraMap.ARENA.x, c.x, 0.3), 2.2, AuroraMap.ARENA.y - 1.0)
		least = 25.0
		pitch = 15.0
		spread = 0.0
		if sim.won():
			least = lerpf(25.0, 23.0, smoothstep(0.0, 5.0, _end))
			pitch = lerpf(15.0, 5.0, smoothstep(0.0, 6.0, _end))
	var want := clampf(maxf(least, NEAR + spread * 1.75), NEAR, 34.0)
	if focus.distance_to(c) > 120.0 or now < 0.2:
		focus = c
		reach = want
		_dir = dir
		_tilt = pitch
	reach = lerpf(reach, want, 1.0 - exp(-(3.2 if want > reach else 0.9) * dt))
	_dir = _dir.lerp(dir, 1.0 - exp(-1.6 * dt)).normalized()
	focus = focus.lerp(c, slow)
	var wide := smoothstep(NEAR, 19.0, reach)
	_tilt = lerpf(_tilt, maxf(pitch, lerpf(13.0, 33.0, smoothstep(NEAR, 19.0, NEAR + spread * 1.75))), 1.0 - exp(-1.8 * dt))
	var r := deg_to_rad(_tilt)
	var at := focus + Vector3(0, 1.35, 0) - _dir * cos(r) * reach + Vector3(0, sin(r) * reach, 0)
	at.y = maxf(at.y, AuroraMap.height(at.x, at.z) + 0.8)
	at += Vector3(sin(now * 0.43) * 0.05, sin(now * 0.61) * 0.04, 0)
	camera.position = at + j
	camera.look_at(focus + Vector3(0, lerpf(1.45, 0.9, wide) + (2.2 if sim.in_arena() else 0.0) + 4.2 * smoothstep(1.5, 7.0, _end), 0) + _dir * lerpf(2.2, 0.6, wide) + j)
	world.set_focus(reach + (24.0 if sim.in_arena() else 0.0))

func _follow_ride(j: Vector3, slow: float) -> void:
	var mid := 0.0
	var at := sim.dist + AdventureBase.FLY_SPEED * _ahead()
	var high := 0.0
	var wide := 0.0
	for h in sim.heroes:
		mid += h.f.x / sim.heroes.size()
		high = maxf(high, h.f.y)
	for h in sim.heroes:
		wide = maxf(wide, absf(h.f.x - mid))
	reach = lerpf(reach, 13.0 + maxf(0.0, wide - 3.5) * 1.0, slow)
	_glide.x = lerpf(_glide.x, mid, slow) if now > 0.2 else mid
	focus.y = lerpf(focus.y, high * 0.45, slow)
	var x := _glide.x
	camera.position = _sky(Vector2(x * 0.85, 5.0 + focus.y), at - reach) + j
	camera.position.y = maxf(camera.position.y, AdventureWorld.FLIGHT.y + AuroraWorld.slope(x * 0.85, at - reach) + 1.6)
	camera.look_at(_sky(Vector2(x * 0.88, 2.3 + focus.y * 0.7), at + 20.0) + j)
	camera.rotate_object_local(Vector3.BACK, clampf((mid - x) * -0.02, -0.06, 0.06))
	world.set_focus(300.0)

# ---------------------------------------------------------------- avisos

func _event(e: Array) -> void:
	super._event(e)
	match e[0]:
		"step": refresh()
		"land": puff(e[1], 8, 2.6, 0.16, 0.5)
		"got":
			var c: Color = {"ember": Color("ffb060"), "den": Color("bfe0ff"), "room": Color("8affd0"), "bells": Color("9affc8"), "sled": Color("ffe08a"), "heart": Color("ff8ad8")}[e[2]]
			burst(e[1], 46, 9.0, 0.28, 1.2, c, 1.0)
			mark(e[1] - Vector3(0, 0.8, 0), 5.0, 0.8, 0.0, c)
			if e[2] == "heart":
				burst(e[1], 120, 16.0, 0.45, 1.5, c, 4.0)
				shake(0.9)
		"puff":
			var to := AuroraMap.ground(e[2], 1.1)
			var from: Vector3 = e[1] + Vector3(0, 1.4, 0)
			for i in 6:
				dust(from + (to - from).normalized() * 0.7, (to - from).normalized() * _rng.randf_range(3, 6) + _jit(0.5), 0.08, 0.5, Color(WHITE, 0.4), 0.0, 1.5, 3.0)
			burst(to, 9, 2.6, 0.10, 0.9, Color("ffa040"), -1.5)
		"ember", "take": burst(e[1] + Vector3(0, 0.4, 0), 14, 3.0, 0.13, 0.8, Color("ffa040"), -1.5)
		"fade": puff(e[1], 10, 1.2, 0.3, 1.4, Color(0.5, 0.55, 0.65, 0.4), -1.0)
		"chill": burst(e[1] + Vector3(0, 1, 0), 20, 4.0, 0.16, 0.8, Color("9fdcff"), 3.0)
		"shatter", "freeze", "free":
			burst(e[1] + Vector3(0, 0.6, 0), 34, 7.0, 0.2, 0.8, Color("a8e0ff"), 9.0)
			puff(e[1] + Vector3(0, 0.4, 0), 10, 3.0, 0.3, 0.7)
		"dig": puff(e[1] + Vector3(0, 0.8, 0), 18, 5.0, 0.26, 0.7, Color(WHITE, 0.8), 11.0)
		"cub": burst(e[1] + Vector3(0, 1.0, 0), 50, 7.0, 0.24, 1.3, Color("ffe08a"), 2.0)
		"wrong_den": puff(e[1] + Vector3(0, 0.8, 0), 26, 6.0, 0.4, 0.9, Color(WHITE, 0.8), 9.0)
		"push":
			mark(e[1] + Vector3(0, 0.15, 0), 2.6, AdventureBase.PAIR_TIME, 1.0, Color("b878ff"))
			burst(e[1] + Vector3(0, 0.9, 0), 12, 3.0, 0.16, 0.5, Color("c890ff"), 0.0)
		"shove": puff(Vector3(e[1].x, AuroraMap.FLOOR + 0.2, e[1].y), 12, 4.0, 0.24, 0.6)
		"bump_ice":
			puff(e[1], 14, 4.0, 0.24, 0.6)
			shake(0.10)
		"lock":
			burst(e[1], 50, 8.0, 0.24, 1.1, Color("8affd0"), 1.0)
			shake(0.14)
		"stuck": burst(Vector3(e[1].x, AuroraMap.FLOOR + 1.3, e[1].y), 6, 2.0, 0.12, 0.3, Color("9fdcff"), 3.0)
		"beat":
			for q in sim.lights:
				mark(AuroraMap.ground(AuroraMap.bell(q[1]), 0.05), 2.7, sim.beat_long, 1.0, Color("c08cff") if sim.chord else Color("8affc8"))
		"ring_ok":
			var q: Array = _bells[e[1]]
			q[2][1] += 4.6
			q[3] = 1.0
			var c := Color("c08cff") if sim.chord else Color("8affc8")
			burst(q[0].position - Vector3(0, 1.0, 0), 40, 8.0, 0.22, 1.2, c, 0.0)
			mark(q[0].position - Vector3(0, 3.0, 0), 4.5, 0.7, 0.0, c)
		"ring_low": _bells[e[1]][2][1] += 1.2
		"thaw":
			puff(e[1], 14 if not e[2] else 50, 5.0 if not e[2] else 9.0, 0.4, 0.8, Color(WHITE, 0.75), 7.0)
		"snowburst":
			puff(e[1], 34, 8.0, 0.55, 0.9, Color(WHITE, 0.8), 8.0)
			shake(0.15)
		"howl": burst(e[1] + Vector3(0, 1.9, 0), 16, 4.0, 0.15, 1.2, Color("a8ffe0"), -1.0)
		"pack": shake(0.2)
		"thud":
			puff(_sky(e[1], sim.dist), 24, 8.0, 0.5, 0.7, Color(WHITE, 0.75), 9.0)
			for h in sim.heroes:
				if h.f.distance_to(e[1]) < 1.0:
					_bodies[h].squash = 0.5
		"ramp": burst(_sky(e[1], sim.dist), 26, 9.0, 0.3, 0.8, Color("8affd0"), 2.0)
		"poof": puff(_sky(e[1], e[2]), 34, 9.0, 0.7, 0.9)
		"stomp":
			shake(0.6)
			puff(e[1], 34, 9.0, 0.6, 0.9, Color(WHITE, 0.8), 8.0)
		"exhale": shake(0.4)
		"snuff": puff(AuroraMap.ground(sim.fire_at(e[1]), 1.4), 16, 2.0, 0.4, 1.4, Color(0.6, 0.7, 0.85, 0.5), -1.0)
		"relight": burst(AuroraMap.ground(sim.fire_at(e[1]), 1.5), 26, 4.0, 0.2, 0.9, Color("ffa040"), -1.0)
		"melt":
			burst(e[1], 34, 8.0, 0.24, 0.9, Color("ffa040"), 5.0)
			puff(e[1], 8, 3.0, 0.5, 1.2, Color(WHITE, 0.4), -1.5)
			shake(0.12)
		"armor":
			burst(sim.heart(), 90, 15.0, 0.34, 1.2, Color("a8e0ff"), 11.0)
			puff(sim.heart(), 40, 10.0, 0.9, 1.2, Color(WHITE, 0.7), 5.0)
			shake(0.6)
		"boss":
			if e[1] == "wake":
				shake(1.0)
		"crack":
			burst(e[1], 12, 7.0, 0.24, 0.4, Color("ff9ae0"))
			shake(0.05)
		"warn_slam": mark(Vector3(e[1].x, 0.05, e[1].y), 2.5, e[2], 1.0, Color("6fc8ff"))
		"slam":
			puff(Vector3(e[1].x, 0.3, e[1].y), 18, 8.0, 0.4, 0.7)
			burst(Vector3(e[1].x, 0.6, e[1].y), 30, 9.0, 0.24, 0.6, Color("a8e0ff"), 11.0)
			shake(0.2)
