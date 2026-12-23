## Dibuja el capítulo 6: banderas, puentes de luz, astros, recuerdos, la tinta que borra el
## camino, los dragones que vuelven y el Olvido. Cámara de cine, baja y en diagonal.
class_name CloudView
extends AdventureStage

const AHEAD := Vector3(0.80, 0.0, -0.60)
const NEAR := 8.0
const FAR := 34.0
const INKS := 900
const VIOLET := Color("b878ff")
const WARM := Color("ffd98a")

var sim: CloudSim
var _banners: Array = []  # [tela, desplegada]
var _spans: Array = []
var _built := PackedFloat32Array([0, 0, 0])
var _plates: Array = []  # [precipicio, lado, cuál, base, dibujo, violeta]
var _rings: Array = []  # [nodo, ángulo, astro]
var _meridian: MeshInstance3D
var _wheels: Array = []  # [nodo, giro]
var _pins: Array = []  # gemas de cada palanca: qué anillos mueve
var _keeps: Array = []  # [nodo, halo]
var _ghosts: Array = []  # sombra del recuerdo que falta en cada altar
var _flames: Array = []
var _blobs := {}  # borrón -> nodo
var _boss := Node3D.new()
var _mask: MeshInstance3D
var _mask_s: Array = [Vector2.ZERO, Vector2.ZERO]
var _eyes: Array = []
var _arms: Array = []
var _motes: Array = []
var _gifts: Array = []
var _posts: Array = []
var _heal := 0.0
var _erase := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _guests: Array = []  # dragones que vienen a buscarlos
var _end := 0.0
var _smoke: MultiMesh
var _smoke_mat: ShaderMaterial
var _smoke_i := 0
var _key := OmniLight3D.new()
var _done := {}

static func to_world(stick: Vector2) -> Vector2:
	return Vector2(-AHEAD.z, AHEAD.x) * stick.x - Vector2(AHEAD.x, AHEAD.z) * stick.y

func steer(stick: Vector2) -> Vector2:
	return stick if sim.flying() or sim.in_arena() else to_world(stick)

static func distance_for(half: Vector3) -> float:
	return clampf(NEAR + maxf(0.0, Vector2(half.x, half.z).length() - 1.0) * 1.7 + half.y * 1.2, NEAR, FAR)

func setup(p_sim: CloudSim, p_world: AdventureWorld) -> void:
	sim = p_sim
	_sim = p_sim
	world = p_world
	focus = sim.center
	_fire = Color("fff0b0")
	for h in sim.heroes:
		_add_body(h)
		var cape := MeshInstance3D.new()
		cape.mesh = CloudModels.drape(0.5, 1.15, h.color.darkened(0.1), 0.35, 1.25)
		cape.position = Vector3(0, 1.32, -0.42)
		cape.rotation.x = 0.25
		cape.set_instance_shader_parameter("cloth", Vector4(1.0, 0.0, h.id * 2.0, 0.0))
		_bodies[h].body.add_child(cape)
	_setup_route(CloudModels.hoop(), CloudModels.wraith(), func(i: int) -> Mesh: return CloudModels.giant(i % 3))
	for i in CloudMap.BANNERS.size():
		var at := CloudMap.ground(CloudMap.BANNERS[i])
		var yaw := 0.64 + 0.3 * sin(i * 2.0)
		_node(CloudModels.mast(), at).rotation.y = yaw
		var c := _node(CloudModels.drape(1.7, 4.6, CloudModels.CLOTHS[i % 6], 1.0, 0.75), at + Vector3(0, 5.95, 0))
		c.rotation.y = yaw
		c.extra_cull_margin = 4.0
		_banners.append([c, 0.0])
	for i in CloudMap.CHASMS.size():
		var q: Array = CloudMap.CHASMS[i]
		var n := _node(CloudModels.span(q), Vector3(q[0], q[1] + 0.02, q[4]))
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spans.append(n)
		for side in 2:
			for k in 3:
				var at := CloudMap.ground(CloudMap.plates(i, side)[k])
				var base := _node(CloudModels.plate(), at)
				var g := _node(CloudModels.glyph(), at)
				_plates.append([i, side, k, base, g])
	for i in 3:
		var n := _node(CloudModels.ring(i), CloudMap.ground(CloudMap.DIAL, 3.0 + 0.42 * i))
		var orb := MeshInstance3D.new()
		orb.mesh = CloudModels.orb(i)
		orb.position = Vector3(CloudModels.RING_R[i], 0.25, 0)
		n.add_child(orb)
		_rings.append([n, [0.0, 0.0], orb])
	_meridian = _node(CloudModels.meridian(), CloudMap.ground(CloudMap.DIAL, 3.65))
	for i in CloudMap.LEVERS.size():
		_wheels.append([_node(CloudModels.wheel(), CloudMap.ground(CloudMap.LEVERS[i], 1.34)), [0.0, 0.0], 0.0])
		var row := []
		for j in 3:
			row.append(_node(CloudModels.gem(CloudModels.ORBS[j]), CloudMap.ground(CloudMap.LEVERS[i], 2.3)))
		_pins.append(row)
	for i in 5:
		var n := _node(CloudModels.keepsake(i), Vector3.ZERO)
		_keeps.append([n, _halo(n, CloudModels.HUES[i], 1.5)])
		var g := _node(CloudModels.gem(CloudModels.HUES[i], 0.12), Vector3.ZERO)
		_ghosts.append(g)
	for q in CloudMap.LAMPS:
		var l := OmniLight3D.new()
		l.light_color = Color("ffbf6a")
		l.omni_range = 16.0
		l.light_energy = 0.0
		l.position = CloudMap.ground(q, 4.6)
		l.light_volumetric_fog_energy = 2.0
		add_child(l)
		_flames.append(l)
	_make_boss()
	for i in 8:
		var n := _node(CloudModels.keepsake(i % 5), Vector3.ZERO)
		_motes.append([n, _halo(n, CloudModels.HUES[i % 5], 1.9)])
		var g := _node(CloudModels.keepsake(i % 5), Vector3.ZERO)
		_gifts.append([g, _halo(g, CloudModels.HUES[i % 5], 2.4)])
	for i in 4:
		_posts.append([_node(CloudModels.plate(), Vector3.ZERO), _node(CloudModels.glyph(), Vector3.ZERO)])
	for i in maxi(3, sim.heroes.size()):  # los que vienen a buscarlos
		var d := _mount(sim.heroes[i].color if i < sim.heroes.size() else [Color("ff8f6a"), Color("6ad0c0"), Color("d0a0ff")][i % 3])
		d.root.scale = Vector3.ONE * DRAGON_SCALE
		d["phase"] = i * 1.7
		_guests.append(d)
	_effects()
	_smoke_mat = AdventureLook.shader("dust")
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	_smoke = _multi(card, INKS, _smoke_mat, true)
	for j in INKS:
		_smoke.set_instance_custom_data(j, Color(-99, 0.01, 0, 0))
	_setup_camera()
	camera.fov = 52.0
	camera.near = 0.15
	camera.far = 6000.0  # el mar de nubes llega al horizonte
	_key.light_color = Color("ffe6c8")
	_key.light_energy = 1.7
	_key.omni_range = 46.0
	_key.omni_attenuation = 0.35
	_key.light_specular = 0.3
	_key.light_volumetric_fog_energy = 0.0
	_key.light_cull_mask = 2  # sólo los personajes: a contraluz se tienen que seguir leyendo
	_key.position = Vector3(-2.5, 2.2, 0.5)
	camera.add_child(_key)
	refresh()
	still(self)

func _halo(parent: Node3D, c: Color, s: float) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = CloudModels.halo()
	n.material_override = CloudModels.halo_mat(c)
	n.scale = Vector3.ONE * s
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	return n

## Los dragones del valle, ahora con arnés de oro y cintas.
func _mount(c: Color) -> Dictionary:
	var d := _dragon(c)
	var h := MeshInstance3D.new()
	h.mesh = CloudModels.harness()
	d.root.add_child(h)
	for sg in [-1.0, 1.0]:
		var r := MeshInstance3D.new()
		r.mesh = CloudModels.drape(0.34, 3.2, c.lerp(Color.WHITE, 0.25), 0.25, 0.5)
		r.position = Vector3(sg * 0.95, 0.2, -0.9)
		r.rotation = Vector3(1.35, 0, sg * 0.25)
		r.set_instance_shader_parameter("cloth", Vector4(1.0, 0.0, sg * 2.0, 0.0))
		d.root.add_child(r)
	return d

func _make_boss() -> void:
	add_child(_boss)
	var m := MeshInstance3D.new()
	m.mesh = CloudModels.mantle()
	m.extra_cull_margin = 4.0
	_boss.add_child(m)
	for i in 7:  # brazos de tinta alrededor
		var a := lerpf(-1.9, 1.9, i / 6.0)
		var n := MeshInstance3D.new()
		n.mesh = CloudModels.tendril(i)
		n.position = Vector3(sin(a) * 2.2, 5.6 - 0.9 * absf(a), cos(a) * 1.6)
		n.rotation.y = a
		n.extra_cull_margin = 4.0
		_boss.add_child(n)
		_arms.append([n, a, [Vector2.ZERO, Vector2.ZERO]])
	_mask = MeshInstance3D.new()
	_mask.mesh = CloudModels.mask()
	_boss.add_child(_mask)
	for sg in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		e.mesh = CloudModels.eye()
		e.position = Vector3(sg * 0.48, 0.22, 0.62)
		_mask.add_child(e)
		_eyes.append(e)

func set_quality(level: int) -> void:
	for b: MeshInstance3D in _plush:
		b.material_override = CineKit.fur(level)
		b.layers = 3
	for h in _bodies:
		for f: MeshInstance3D in _bodies[h].feet + [_bodies[h].arm]:
			f.material_override = CineKit.skin()
			f.layers = 3

# ---------------------------------------------------------------- estado de la misión

func refresh() -> void:
	for i in 5:
		if sim.wall() > CloudMap.GATES[i] + 1.0 or sim.in_arena():
			world.open_gate(i, sim.step_time > 1.0 or sim.time < 0.1)

func bloom_goal() -> float:
	var s := sim.step
	var from: float = [10.0, 98.0, 262.0, 304.0, 366.0, 480.0, 510.0, 1496.0, 1700.0][s]
	var to: float = [98.0, 262.0, 304.0, 366.0, 480.0, 510.0, 510.0, 1520.0, 1700.0][s]
	var t := float(sim.done_count()) / sim.goal()
	if s == CloudSim.Step.ERASED:
		t = clampf((sim.center.x - 372.0) / 104.0, 0.0, 1.0)
	return lerpf(from, to, clampf(t, 0.0, 1.0))

func place() -> String:
	if sim.won():
		return "day"
	if sim.flying():
		return "ink" if sim.dist > sim.fly_length * 0.64 and sim.dist < sim.fly_length * 0.92 else "sky"
	if sim.in_arena():
		return "oblivion"
	return "ink" if sim.step == CloudSim.Step.ERASED and tour < 0.0 else "dawn"

func draw(dt: float) -> void:
	now += dt
	for m in [_spark_mat, _smoke_mat, _mark_mat]:
		m.set_shader_parameter("now", now)
	for e in sim.events:
		_event(e)
	sim.events.clear()
	var ahead := _ahead()
	var want := bloom_goal()
	if sim.won():
		_end += dt
		world.bloom = 1500.0 + pow(maxf(0.0, _end - 1.0), 2.0) * 7.0
	else:
		if absf(world.bloom - want) > 500.0:
			world.bloom = want
		world.bloom = lerpf(world.bloom, want, 1.0 - exp(-0.9 * dt)) if now > 0.2 else want
	_draw_ink(dt)
	world.mood(place(), 1.0 if now < 0.2 else 1.0 - exp(-1.1 * dt))
	world.update(dt, camera.position, reach if not sim.flying() and tour < 0.0 else 0.0)
	world.trample(sim.heroes)
	world.show_crystal(_end)
	for h in sim.heroes:
		if sim.flying():
			_draw_rider(h, dt, ahead)
		else:
			_draw_hero(h, dt, ahead)
			var b: Dictionary = _bodies[h]
			b.fruit.visible = false
			if h.glide and _rng.randf() < dt * 16.0:
				spark(h.p + Vector3(0, 2.0, 0) + _jit(0.6), Vector3(0, -0.6, 0), 0.08, 0.7, WARM)
	_spin_stars()
	_draw_route(dt)
	_draw_shots()
	_draw_banners(dt)
	_draw_spans(dt)
	_draw_dial(dt)
	_draw_keepsakes(dt)
	_draw_blots(dt)
	_draw_guests(dt)
	_draw_boss(dt)
	_ambient(dt)
	_move_camera(dt)

# ---------------------------------------------------------------- misiones

func _draw_banners(dt: float) -> void:
	for i in _banners.size():
		var q: Array = _banners[i]
		var on := sim.step > CloudSim.Step.BANNERS or sim.got.has(i)
		q[1] = move_toward(q[1], 1.0 if on else 0.0, dt * 0.8) if now > 0.2 else (1.0 if on else 0.0)
		var t: float = q[1]
		q[0].set_instance_shader_parameter("cloth", Vector4(smoothstep(0.0, 0.7, t) + 0.12 * sin(t * PI) * sin(t * 14.0), 1.0, i * 1.3, 0.0))
		if not on and _rng.randf() < dt * 5.0:
			spark(q[0].position + _jit(0.9) - Vector3(0, 0.4, 0), Vector3(0, -0.7, 0), 0.12, 1.3, WARM)

func _draw_spans(dt: float) -> void:
	for i in 3:
		var q: Array = CloudMap.CHASMS[i]
		var long := Vector2(q[2] - q[0], q[3] - q[1]).length()
		var on := sim.beam_on(i)
		_built[i] = move_toward(_built[i], long + 6.0 if on else 0.0, dt * (46.0 if on else 60.0))
		if now < 0.2 and on:
			_built[i] = long + 6.0
		_spans[i].visible = _built[i] > 0.3
		var hurry := 1.0 if on and not sim.fixed[i] and sim.timed() and sim.span_t[i] < 2.6 else 0.0
		_spans[i].set_instance_shader_parameter("span", Vector4(_built[i], long, hurry, q[5]))
		if on and _rng.randf() < dt * 26.0:
			var t := _rng.randf()
			if t * long < _built[i]:
				spark(Vector3(lerpf(q[0], q[2], t), lerpf(q[1], q[3], t), q[5] * (1.0 if _rng.randf() < 0.5 else -1.0)), Vector3(0, _rng.randf_range(0.4, 1.6), 0), 0.09, 1.3, WARM)
	var c := mini(sim.got.size(), 2)
	for q in _plates:
		var used: bool = sim.step == CloudSim.Step.BRIDGES and q[0] == c and q[2] < (sim.plates_needed(c))
		q[3].visible = q[2] < sim.plates_needed(q[0])
		var down := used and sim.plate_down(q[0], q[1], q[2])
		q[3].position.y = lerpf(q[3].position.y, CloudMap.ground(CloudMap.plates(q[0], q[1])[q[2]]).y - (0.08 if down else 0.0), 1.0 - exp(-12.0 * dt))
		q[4].visible = used and (down or fmod(now, 1.4) < 1.0)
		q[4].position.y = q[3].position.y + 0.02
		q[4].rotation.y = now * (2.0 if down else 0.3)
		if used and _rng.randf() < dt * (30.0 if down else 5.0):
			var a := _rng.randf() * TAU
			spark(q[3].position + Vector3(cos(a) * 1.4, 0.2, sin(a) * 1.4), Vector3(0, 2.6 if down else 0.8, 0), 0.10, 0.8, WARM)

func _draw_dial(dt: float) -> void:
	var on := sim.step == CloudSim.Step.STARS and sim.round_ < 3
	for i in 3:
		var q: Array = _rings[i]
		var to: float = -TAU * sim.rings3[i] / CloudSim.TEETH if on else (0.0 if sim.step > CloudSim.Step.STARS else -TAU * (i + 1) / 6.0)
		if not on and sim.step > CloudSim.Step.STARS:
			to = q[1][0] - 0.3 / (i + 1.0)  # resuelto: el cielo vuelve a girar solo
		var near_: float = q[1][0] + angle_difference(q[1][0], to)
		spring(q[1], near_, 46.0, 9.0, dt)
		q[0].rotation = Vector3(0.05 * sin(now * 0.7 + i), q[1][0], 0.05 * cos(now * 0.6 + i))
		q[2].rotation.y = now * (0.8 - 0.2 * i)
		var home: bool = on and sim.rings3[i] == 0
		q[2].scale = Vector3.ONE * (1.0 + (0.16 + 0.05 * sin(now * 6.0) if home else 0.0))
		if on and home and _rng.randf() < dt * 14.0:
			spark(q[2].global_position + _jit(0.6), Vector3(0, 0.9, 0), 0.14, 0.8, CloudModels.ORBS[i])
	_meridian.visible = sim.step <= CloudSim.Step.STARS
	_meridian.scale = Vector3.ONE * (1.0 + 0.012 * sin(now * 3.0))
	if on and _rng.randf() < dt * 12.0:
		spark(CloudMap.ground(CloudMap.DIAL, 3.7) + Vector3(_rng.randf_range(2.5, 6.8), _rng.randf_range(-1.0, 1.0), 0), Vector3(0, 0.5, 0), 0.10, 1.0, WARM)
	for i in _wheels.size():
		var q: Array = _wheels[i]
		spring(q[1], q[2], 60.0, 8.0, dt)
		q[0].rotation.y = q[1][0]
		var gears: Array = CloudSim.GEARS[sim.round_][i] if on else [0, 0, 0]
		var count := gears.filter(func(g): return g != 0).size()
		var k := 0
		for j in 3:
			var n: Node3D = _pins[i][j]
			n.visible = gears[j] != 0
			if n.visible:
				n.position = CloudMap.ground(CloudMap.LEVERS[i], 2.55 + 0.08 * sin(now * 2.0 + j)) + Vector3(cos(now * 0.0 + 0.64), 0, sin(0.64)) * (k - (count - 1) * 0.5) * 0.75
				n.rotation.y = now * 2.2 * gears[j]
				k += 1
		if on and sim.heavy[sim.round_].has(i) and _rng.randf() < dt * 14.0:
			var a := _rng.randf() * TAU
			spark(CloudMap.ground(CloudMap.LEVERS[i], 0.3) + Vector3(cos(a), 0, sin(a)) * 1.5, Vector3(0, 1.6, 0), 0.13, 0.9, VIOLET)

func _draw_keepsakes(dt: float) -> void:
	var on := sim.step == CloudSim.Step.MEMORIES
	var kept := sim.step > CloudSim.Step.MEMORIES and not sim.in_arena() and not sim.flying()
	var asked := sim.asking() if on else []
	for i in 5:
		var n: Node3D = _keeps[i][0]
		n.visible = on or kept
		_ghosts[i].visible = on
		if not n.visible:
			continue
		var at: Vector3
		if on:
			at = sim.memories[i][0]
		else:
			at = CloudMap.ground(CloudMap.altar(i), 1.6)
		at.y += 0.35 + 0.12 * sin(now * 1.8 + i)
		n.position = at if n.position.distance_to(at) > 12.0 else n.position.lerp(at, 1.0 - exp(-9.0 * dt))
		n.rotation = Vector3(0.12 * sin(now * 1.3 + i), now * 0.8 + i, 0.12 * cos(now * 1.1 + i))
		n.scale = Vector3.ONE * 1.35
		var heavy: bool = on and sim.weighty.has(i) and not sim.memories[i][2]
		_keeps[i][1].material_override = CloudModels.halo_mat(VIOLET if heavy else CloudModels.HUES[i])
		if _rng.randf() < dt * 9.0:
			spark(n.position + _jit(0.7), Vector3(0, 0.7, 0), 0.10, 1.1, VIOLET if heavy else CloudModels.HUES[i])
		if on:  # sobre cada altar: apagado, o llamando
			var a := sim.asks.find(i)
			var g: Node3D = _ghosts[i]
			var calling := asked.has(i)
			g.visible = calling
			g.position = CloudMap.ground(CloudMap.altar(a), 2.5 + 0.15 * sin(now * 3.0))
			g.rotation.y = now * 2.0
			g.scale = Vector3.ONE * 2.4
			if calling and _rng.randf() < dt * 40.0:
				var b := _rng.randf() * TAU
				spark(CloudMap.ground(CloudMap.altar(a), 1.2) + Vector3(cos(b), 0, sin(b)) * 0.8, Vector3(0, 3.0, 0), 0.12, 1.1, WARM)
	for i in _flames.size():
		var lit: float = sim.lamps[i] if sim.step == CloudSim.Step.ERASED else (1.0 if sim.step > CloudSim.Step.ERASED else 0.0)
		_flames[i].light_energy = lerpf(_flames[i].light_energy, lit * (5.0 + sin(now * 13.0 + i) * 0.7), 1.0 - exp(-5.0 * dt))
		_flames[i].visible = lit > 0.0 and not sim.flying()
		if lit > 0.0 and not sim.flying():
			for j in 2:
				if _rng.randf() < dt * 50.0:
					spark(_flames[i].position + Vector3(0, -1.0, 0) + _jit(0.35), Vector3(0, 2.6, 0), 0.34, 0.7, Color("ff9a3a").lerp(WARM, _rng.randf()), -1.5, 1.0, 0.1, 1.0)
		elif sim.step == CloudSim.Step.ERASED and _rng.randf() < dt * 8.0:
			spark(_flames[i].position + Vector3(0, -1.0, 0) + _jit(0.4), Vector3(0, 0.9, 0), 0.13, 1.0, WARM)

# ---------------------------------------------------------------- tinta

## Humo de tinta: tapa en vez de sumar luz.
func smoke(p: Vector3, v: Vector3, size: float, life: float, c: Color, gravity := 0.0, drag := 1.0, grow := 1.2, long := 0.0) -> void:
	var i := _smoke_i
	_smoke_i = (_smoke_i + 1) % INKS
	_smoke.set_instance_transform(i, Transform3D(v, Vector3(size, gravity, drag), Vector3.BACK, p))
	_smoke.set_instance_color(i, c)
	_smoke.set_instance_custom_data(i, Color(now, life, grow, long))

const INK := Color(0.12, 0.09, 0.19, 0.75)

func _draw_ink(dt: float) -> void:
	var w := world as CloudWorld
	w.ink_x = sim.ink if sim.step == CloudSim.Step.ERASED else -999.0
	for i in 6:
		var f := sim.fade[i] if sim.in_arena() else 0.0
		var to := 0.0
		if f > 0.0:
			to = 0.5 * (1.0 - f / CloudSim.FADE_WARN)
		elif f < 0.0:
			to = 1.0 if f < -0.7 else 0.5
		_erase[i] = move_toward(_erase[i], to, dt * 2.6)
	w.fade = _erase
	if sim.step != CloudSim.Step.ERASED:
		return
	for i in 4:
		if _rng.randf() < dt * 60.0:
			var p := Vector3(sim.ink + _rng.randf_range(-1, 2), _rng.randf_range(4, 26), _rng.randf_range(-22, 22))
			smoke(p, Vector3(_rng.randf_range(1.5, 5.0), _rng.randf_range(-1, 2), 0), _rng.randf_range(1.0, 2.6), 1.6, INK, -0.6)
	if sim.stall > 0.0 and _rng.randf() < dt * 60.0:
		spark(Vector3(sim.ink + 2.5, sim.center.y + _rng.randf_range(0, 6), _rng.randf_range(-9, 9)), Vector3(2.0, 1.0, 0), 0.2, 0.7, WARM)

func _draw_blots(dt: float) -> void:
	for b in sim.blots:
		if not _blobs.has(b):
			var n := _node(CloudModels.blot(), Vector3(b.p.x, b.y, b.p.y))
			n.set_instance_shader_parameter("body", Vector4(_rng.randf() * 9.0, 0, 0, 0))
			_blobs[b] = [n, 0.0, [0.0, 0.0], 0.0]
	for b in _blobs.keys():
		var q: Array = _blobs[b]
		var n: Node3D = q[0]
		var here := sim.blots.has(b)
		q[1] = move_toward(q[1], 1.0 if here and b.away <= 0.0 else 0.0, dt * 2.5)
		if q[1] <= 0.0 and not here:
			n.queue_free()
			_blobs.erase(b)
			continue
		n.visible = q[1] > 0.02
		var hop: float = absf(sin(b.t * 5.0))
		n.position = Vector3(b.p.x, b.y + 0.22 * hop * minf(1.0, b.v.length()), b.p.y)
		if b.v.length() > 0.3:
			q[3] = lerp_angle(q[3], atan2(b.v.x, b.v.y), 1.0 - exp(-7.0 * dt))
		n.rotation.y = q[3]
		var tall := 0.90 + 0.20 * hop
		n.scale = Vector3(q[1] / sqrt(tall), q[1] * tall, q[1] / sqrt(tall))
		var lag: Vector2 = b.v.rotated(q[3]) * -0.09
		n.set_instance_shader_parameter("body", Vector4(b.home.x, lag.x, lag.y, 0))
		if n.visible and _rng.randf() < dt * 9.0:
			smoke(n.position + Vector3(0, 0.3, 0) + _jit(0.4), Vector3(0, 0.5, 0), 0.35, 1.0, INK, 0.0, 1.0, 0.8)

# ---------------------------------------------------------------- dragones que vuelven

func _draw_guests(dt: float) -> void:
	var waiting := sim.step == CloudSim.Step.WAIT
	var party := sim.won() and _end > 2.0
	for i in _guests.size():
		var d: Dictionary = _guests[i]
		d.root.visible = waiting or party
		if not d.root.visible:
			continue
		d.phase += dt
		var to: Vector3
		var fly := 1.0
		var c := CloudMap.ground(CloudMap.NEST) if waiting else Vector3(CloudMap.ARENA.x, 7.0, CloudMap.ARENA.y)
		var a := TAU * i / _guests.size() + (sim.step_time if waiting else _end) * 0.55
		if waiting:  # llegan en espiral desde el sol y se posan alrededor
			var t := clampf((sim.step_time - 0.4 - i * 0.35) / 5.0, 0.0, 1.0)
			var land := smoothstep(0.55, 1.0, t)
			var rest := TAU * (i + 0.5) / _guests.size() + 0.6
			var ring := lerpf(60.0, 9.6, smoothstep(0.0, 0.9, t))
			var b := lerpf(a + 2.0, rest, smoothstep(0.35, 0.95, t))
			to = c + Vector3(cos(b) * ring, lerpf(26.0, 0.95, smoothstep(0.0, 1.0, t)), sin(b) * ring)
			fly = 1.0 - land * 0.88
		else:
			to = c + Vector3(cos(a) * (17.0 + 3.0 * sin(i * 2.0)), 2.5 * sin(a * 2.0 + i) + 3.0 * (i % 2), sin(a) * 14.0 - 3.0)
		var was: Vector3 = d.get("at", to)
		var v := (to - was) / maxf(dt, 0.004)
		d["at"] = to
		d.root.position = to + Vector3(0, 0.10 * sin(d.phase * 4.6) * fly, 0)
		var face := atan2(v.x, v.z) if fly > 0.3 and Vector2(v.x, v.z).length() > 1.0 else atan2(c.x - to.x, c.z - to.z)
		d["yaw"] = lerp_angle(d.get("yaw", face), face, 1.0 - exp(-4.0 * dt))
		var turn := clampf(angle_difference(d.yaw, face) * 1.4, -0.6, 0.6)
		d.root.rotation = Vector3(clampf(-v.y * 0.03, -0.4, 0.4) * fly, d.yaw, -turn * fly)
		var beat: float = d.phase * lerpf(1.2, 5.0, fly)
		d.body.set_instance_shader_parameter("beat", Vector3(beat, 0, 0))
		d.body.set_instance_shader_parameter("hang", Vector3(turn * 0.3, 0.0, -0.1))
		for w in d.wings:
			w.rotation.z = lerpf(0.95, 0.14, fly)  # posados, las pliegan
			w.set_instance_shader_parameter("beat", Vector3(beat, 0, 0))
			w.set_instance_shader_parameter("pose", Vector4(lerpf(0.06, 0.62, fly), 0, 0, 0))
		if waiting and fly < 0.6 and fly > 0.15 and _rng.randf() < dt * 30.0:
			smoke(to + Vector3(_rng.randf_range(-3, 3), -0.6, _rng.randf_range(-3, 3)), _jit(3.0), 0.5, 0.9, Color(0.95, 0.88, 0.82, 0.35))

func _draw_route(dt: float) -> void:
	super._draw_route(dt)
	for i in _storms.size():
		if _storms[i].visible:
			_storms[i].rotation = Vector3(0, 0.3 * sin(now * 1.3 + i), 0.12 * sin(now * 2.0 + i))
			_storms[i].set_instance_shader_parameter("body", Vector4(i * 1.7, 0.4 * sin(now * 3.0 + i), 0.0, 0.0))
			if _rng.randf() < dt * 16.0:
				smoke(_storms[i].position + _jit(1.0), Vector3(0, 0.6, -5.0), 1.0, 1.0, INK)
	for i in _hoops.size():
		_hoops[i].rotation.z = now * 0.35

## Acá no caen rayos: son chorros de tinta que suben y bajan.
func _bolt(i: int, x: float, d: float, dt: float) -> void:
	while _bolts.size() <= i:
		var n := _node(CloudModels.veil(), Vector3.ZERO)
		n.scale = Vector3(4.6, 44.0, 1.0)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_bolts.append(n)
	var n: MeshInstance3D = _bolts[i]
	n.visible = true
	n.position = _sky(Vector2(x, 2.0), d)
	n.set_instance_shader_parameter("veil", Vector4(1.25, i * 0.3 + x, 0, 0))
	if _rng.randf() < dt * 40.0:
		smoke(_sky(Vector2(x + _rng.randf_range(-1, 1), _rng.randf_range(-12, 12)), d), Vector3(0, 9, 0), 0.8, 0.7, INK)

# ---------------------------------------------------------------- el Olvido

func _draw_boss(dt: float) -> void:
	var on := sim.in_arena()
	_boss.visible = on
	for i in _motes.size():
		var here := on and i < sim.motes.size()
		_motes[i][0].visible = here
		if here:
			_show_keepsake(_motes[i], sim.motes[i][2], sim.motes[i][0] + Vector3(0, 0.25 + 0.15 * sin(now * 2.4 + i), 0), dt)
		here = on and i < sim.gifts.size()
		_gifts[i][0].visible = here
		if here:
			var g: Array = sim.gifts[i]
			var t := smoothstep(0.0, 0.9, g[2])
			var end := _mask.global_position + Vector3(0, 0, 0.8)
			_show_keepsake(_gifts[i], g[1], g[0].lerp(end, t) + Vector3(0, 4.0 * sin(t * PI), 0), dt)
			spark(_gifts[i][0].position + _jit(0.3), Vector3.ZERO, 0.28, 0.7, CloudModels.HUES[g[1]])
	var open := on and sim.boss_mode == "open"
	for i in _posts.size():
		var here: bool = open and i < sim.posts().size()
		_posts[i][0].visible = here
		_posts[i][1].visible = here
		if here:
			var p := CloudMap.ground(sim.posts()[i])
			var down := sim.post_down(i)
			_posts[i][0].position = p - Vector3(0, 0.06, 0)
			_posts[i][1].position = p
			_posts[i][1].rotation.y = now * (3.0 if down else 0.6)
			for j in 2:
				if _rng.randf() < dt * (50.0 if down else 14.0):
					var a := _rng.randf() * TAU
					spark(p + Vector3(cos(a), 0.1, sin(a)) * 1.3, Vector3(0, 5.0 if down else 1.8, 0), 0.16, 0.9, WARM)
			if down and _rng.randf() < dt * 40.0:  # la luz va de la gente al Olvido
				var from := p + Vector3(0, 1.4, 0)
				spark(from, (_mask.global_position - from) * 1.6, 0.26, 0.6, sim.heroes[i % sim.heroes.size()].color.lightened(0.4), 0.0, 0.0)
	if not on:
		return
	var won := sim.won()
	var c := sim.boss_at()
	var rise := smoothstep(0.3, 4.2, sim.boss_t) if sim.boss_mode == "wake" else 1.0
	var past := (sim.boss_phase + (sim.link if open else 0.0)) / 3.0
	_heal = lerpf(_heal, 1.0 if won else past * 0.42, 1.0 - exp(-(0.9 if won else 1.5) * dt))
	CloudModels.ink().set_shader_parameter("heal", _heal)
	var calm := smoothstep(0.0, 4.0, _end)
	_boss.position = Vector3(c.x, -12.0 * (1.0 - rise) - 1.2 - (0.8 if open else 0.0) + 0.25 * sin(now * 0.9) + calm * 2.0, c.y - calm * 6.0)
	_boss.rotation = Vector3(0.10 if open else 0.0, 0.10 * sin(now * 0.5), 0.03 * sin(now * 0.7))
	_boss.scale = Vector3.ONE * 1.12 * (1.0 + 0.012 * sin(now * 1.7))
	# la máscara busca a la gente; abierta, se inclina a escuchar
	var g: Vector3 = _crowd()[0]
	var look: Vector2 = spring(_mask_s, Vector2(clampf((g.x - c.x) * 0.045, -0.55, 0.55), 0.18 if not open else 0.42), 14.0, 5.0, dt)
	_mask.position = Vector3(look.x * 1.2, 9.6 - (0.7 if open else 0.0) + 0.12 * sin(now * 1.3), 1.75)
	_mask.rotation = Vector3(look.y, look.x, 0.08 * sin(now * 0.8) + (0.16 if open else 0.0))
	_mask.scale = Vector3.ONE * 1.25
	var shut := 1.0 - smoothstep(0.02, 0.10, absf(fmod(now, 4.3) - 0.1))
	for e in _eyes:
		e.scale = Vector3(1.0, maxf(0.06, (0.45 if open else 1.0) * (1.0 - shut) * (1.0 - 0.75 * calm)), 1.0)
	for i in _arms.size():
		var q: Array = _arms[i]
		var a: float = q[1]
		var s: Vector2 = spring(q[2], Vector2(0.22 * sin(now * 0.8 + i * 1.9), (0.5 if open or won else -0.12) + 0.18 * sin(now * 1.1 + i * 2.3)), 10.0, 4.0, dt)
		q[0].rotation = Vector3(s.y, a + s.x, 0)
		q[0].set_instance_shader_parameter("body", Vector4(i * 1.3, 0.5 * sin(now * 1.7 + i), 0.4 * cos(now * 1.4 + i), 0))
		q[0].scale = Vector3.ONE * lerpf(1.0, 0.62, calm)
	for i in 3:
		if _rng.randf() < dt * 30.0 * (1.0 - _heal):
			var a := _rng.randf() * TAU
			smoke(_boss.position + Vector3(cos(a) * 5.5, _rng.randf_range(0.5, 4.0), sin(a) * 4.0), Vector3(cos(a) * 1.5, _rng.randf_range(0.4, 2.2), sin(a)), _rng.randf_range(1.0, 2.2), 2.2, INK, -0.3)
	if _heal > 0.25 and _rng.randf() < dt * 30.0 * _heal:
		spark(_boss.position + Vector3(_rng.randf_range(-4, 4), _rng.randf_range(1, 11), 2.0), Vector3(0, 1.0, 0.6), 0.18, 1.6, CloudModels.HUES[_rng.randi() % 5])
	# onda de olvido que corre por el piso
	if sim.wave_r >= 0.0:
		for i in 26:
			var a := lerpf(-0.1, PI + 0.1, _rng.randf())
			var p := c + Vector2.from_angle(a) * sim.wave_r
			if p.distance_to(CloudMap.ARENA) < CloudMap.ARENA_R:
				smoke(Vector3(p.x, 0.35, p.y), Vector3(cos(a) * 5.0, 1.4, sin(a) * 5.0), 0.55, 0.35, Color(0.20, 0.10, 0.36, 0.9), 3.0, 1.0, 0.6)
				if i % 5 == 0:
					spark(Vector3(p.x, 0.6, p.y), Vector3(cos(a) * 6.0, 1.0, sin(a) * 6.0), 0.24, 0.35, VIOLET)
	for q in sim.drops:  # lo que está por caer
		if _rng.randf() < dt * 40.0:
			var t := clampf(q[1] / 1.6, 0.0, 1.0)
			smoke(Vector3(q[0].x, 0.8 + 13.0 * t, q[0].y) + _jit(0.3), Vector3(0, -5, 0), 0.6, 0.4, Color(INK, 0.95), 4.0, 1.0, 0.4, 1.0)

func _show_keepsake(q: Array, kind: int, at: Vector3, dt: float) -> void:
	var n: MeshInstance3D = q[0]
	n.mesh = CloudModels.keepsake(kind)
	q[1].material_override = CloudModels.halo_mat(CloudModels.HUES[kind])
	n.position = at if n.position.distance_to(at) > 8.0 else n.position.lerp(at, 1.0 - exp(-14.0 * dt))
	n.rotation = Vector3(0.15 * sin(now * 1.6), now * 1.4, 0)
	n.scale = Vector3.ONE * 1.6
	if _rng.randf() < dt * 14.0:
		spark(at + _jit(0.8), Vector3(0, 0.9, 0), 0.12, 1.0, CloudModels.HUES[kind])

func _exit_tree() -> void:
	super._exit_tree()
	CloudModels.ink().set_shader_parameter("heal", 0.0)

# ---------------------------------------------------------------- aire

func _ambient(dt: float) -> void:
	if tour >= 0.0:
		return
	if sim.flying():
		for i in 2:  # jirones de nube que pasan
			if _rng.randf() < dt * 14.0:
				smoke(_sky(Vector2(_rng.randf_range(-26, 26), _rng.randf_range(-14, 10)), sim.dist + _rng.randf_range(50, 100)), Vector3(0, 0, 8), _rng.randf_range(1.4, 3.6), 2.6, Color(0.98, 0.88, 0.84, 0.16), 0.0, 0.2, 0.6)
		return
	var c := sim.center
	for i in 2:  # pétalos y polvo de luz
		if _rng.randf() < dt * 16.0:
			var p := Vector3(c.x + _rng.randf_range(-16, 18), c.y + _rng.randf_range(-1.0, 7.0), c.z + _rng.randf_range(-16, 12))
			var alive := p.x < world.bloom
			spark(p, Vector3(2.2, _rng.randf_range(-0.5, 0.3), 0.6), 0.055, 3.4, WARM if alive else Color(0.5, 0.5, 0.7, 0.5), 0.0, 0.1)
	if _rng.randf() < dt * 3.0:  # niebla que se arrastra entre las islas
		smoke(Vector3(c.x + _rng.randf_range(-20, 40), c.y + _rng.randf_range(-7, -2.5), c.z + _rng.randf_range(-34, 6)), Vector3(1.4, 0.1, 0.4), _rng.randf_range(2.5, 5.0), 6.0, Color(0.98, 0.86, 0.80, 0.14), 0.0, 0.1, 0.5)

# ---------------------------------------------------------------- cámara

func _move_camera(dt: float) -> void:
	var j := _jolt(dt)
	var slow := _ease(dt)
	if tour >= 0.0:  # del palacio que asoma sobre las nubes a la primera isla
		var t := smoothstep(0.0, 1.0, tour)
		camera.position = Vector3(lerpf(92.0, -9.0, t), lerpf(26.0, 6.0, t) + 7.0 * sin(t * PI), lerpf(-34.0, 10.5, t))
		camera.look_at(Vector3(lerpf(120.0, 14.0, t), lerpf(19.0, 1.5, t), lerpf(-128.0, -8.0, t)))
		focus = sim.center
		reach = NEAR
		world.set_focus(60.0)
		return
	if sim.flying():
		_follow_route(j, slow)
		return
	if sim.won():
		_final_camera(slow)
		return
	var box := _crowd()
	var c: Vector3 = box[0]
	if sim.in_arena():
		c = Vector3(lerpf(CloudMap.ARENA.x, c.x, 0.22), 3.0, CloudMap.ARENA.y + 0.5 + maxf(0.0, c.z - 8.0) * 0.4)
		if focus.distance_to(c) > 200.0:
			focus = c
			reach = 27.0
		var wide: float = maxf(27.0, 22.0 + (box[1] as Vector3).x * 0.9)
		reach = lerpf(reach, wide, slow)
		focus = focus.lerp(c, slow)
		camera.position = focus + Vector3(0.6 * sin(now * 0.21), sin(0.40) * reach, cos(0.40) * reach) + j
		camera.look_at(focus + Vector3(0, 0.6, -2.0) + j)
		world.set_focus(reach)
		return
	var want := distance_for(box[1])
	var low := 15.0
	match sim.step:
		CloudSim.Step.BANNERS, CloudSim.Step.ERASED: want = maxf(want, 11.0)  # hay que ver dónde se salta
		CloudSim.Step.BRIDGES: want = maxf(want, 10.0)
		CloudSim.Step.WAIT: want = maxf(want, 17.0)
		CloudSim.Step.STARS:
			if c.x > 265.0:  # que se lea la máquina entera
				want = maxf(want, 21.0)
				low = 34.0
				c = c.lerp(CloudMap.ground(CloudMap.DIAL, 1.4), 0.65)
		CloudSim.Step.MEMORIES: want = maxf(want, 13.0)
	if now < 0.2 or focus.distance_to(c) > 200.0:
		reach = want
		focus = c
	reach = lerpf(reach, want, 1.0 - exp(-(3.2 if want > reach else 0.9) * dt))
	focus = focus.lerp(c, slow)
	var wide := smoothstep(NEAR, 24.0, reach)
	var pitch := deg_to_rad(lerpf(low, maxf(low, 31.0), wide))
	var at := focus + Vector3(0, 1.35, 0) - AHEAD * cos(pitch) * reach + Vector3(0, sin(pitch) * reach, 0)
	at.y = maxf(at.y, CloudMap.floor_at(at.x, at.z, at.y + 3.0) + 0.8)
	at += Vector3(sin(now * 0.43) * 0.05, sin(now * 0.61) * 0.04, 0)
	camera.position = at + j
	camera.look_at(focus + Vector3(0, lerpf(1.6, 0.8, wide), 0) + AHEAD * lerpf(2.2, 0.4, wide) + j)
	world.set_focus(reach)

## Se aleja mientras los seis cristales suben y el mundo entero recupera el color.
func _final_camera(slow: float) -> void:
	var t := smoothstep(0.0, 14.0, _end)
	var a := 0.5 * PI - 0.55 * t
	var r := lerpf(22.0, 34.0, t)
	focus = focus.lerp(Vector3(CloudMap.ARENA.x, lerpf(3.0, 5.0, t), CloudMap.ARENA.y - 2.0), slow)
	camera.position = camera.position.lerp(focus + Vector3(cos(a) * r, lerpf(8.0, 6.5, t), sin(a) * r), slow)
	camera.look_at(focus + Vector3(0, 1.0, 0))
	world.set_focus(60.0)

# ---------------------------------------------------------------- avisos

## Las chispas se suman a la imagen: de cerca, muchas juntas eran un manchón blanco.
func spark(p: Vector3, v: Vector3, size: float, life: float, c: Color, gravity := 0.0, drag := 2.0, grow := 0.0, shape := 0.0) -> void:
	var fire := shape > 0.5 and c.a > 0.9
	var k := 0.24 if fire else (0.8 if sim.flying() else 0.5)
	super.spark(p, v, size * 0.75, life, Color(c.r * k, c.g * k * (0.7 if fire else 1.0), c.b * k * (0.45 if fire else 1.0), c.a), gravity, drag, grow, shape)

func mark(p: Vector3, r: float, life: float, kind: float, c: Color) -> void:
	if kind > 0.0:
		super.mark(p, r, life, kind, c)
		return
	for i in 18:
		var a := TAU * i / 18.0
		var d := Vector3(cos(a), 0, sin(a))
		spark(p + d * 0.4 + Vector3(0, 0.2, 0), d * r * 1.1 + Vector3(0, 0.7, 0), 0.12, 0.8, c, 1.5, 2.0)

func _event(e: Array) -> void:
	super._event(e)
	match e[0]:
		"step": refresh()
		"got":
			var c: Color = {"banner": WARM, "bridge": Color("ffe8b0"), "sky": Color("a0d8ff"), "memory": Color("ffe0ff"), "lamp": Color("ffb060"), "path": Color("9affc0"), "heart": Color("fff0c0")}[e[2]]
			burst(e[1], 46, 9.0, 0.28, 1.3, c, 1.0)
			if e[2] == "sky":
				for i in 3:
					burst(_rings[i][2].global_position, 34, 8.0, 0.3, 1.2, CloudModels.ORBS[i], 0.0)
				shake(0.3)
			elif e[2] == "heart":
				for i in 5:
					burst(e[1], 40, 15.0, 0.4, 1.8, CloudModels.HUES[i], 2.0)
				shake(0.8)
			elif e[2] == "lamp":
				shake(0.25)
		"span": burst(Vector3(CloudMap.CHASMS[e[1]][0], CloudMap.CHASMS[e[1]][1] + 0.6, 0), 30, 7.0, 0.22, 0.8, WARM, 0.0)
		"unspan":
			var q: Array = CloudMap.CHASMS[e[1]]
			for i in 40:
				var t := _rng.randf()
				spark(Vector3(lerpf(q[0], q[2], t), lerpf(q[1], q[3], t), _rng.randf_range(-1.8, 1.8)), Vector3(0, -1.0, 0), 0.16, 1.0, WARM, 4.0)
		"turn":
			_wheels[e[1]][2] += TAU / 3.0
			burst(_wheels[e[1]][0].position, 14, 4.0, 0.16, 0.5, WARM, 0.0)
			shake(0.08)
		"push":
			var p := CloudMap.ground(CloudMap.LEVERS[e[1]], 0.1)
			super.mark(p, 2.6, CloudSim.PAIR_TIME, 1.0, VIOLET)
			burst(p + Vector3(0, 1.2, 0), 10, 3.0, 0.18, 0.5, VIOLET, 0.0)
		"pick": burst(e[1], 14, 3.0, 0.16, 0.6, WARM, -1.0)
		"nope": burst(e[1] + Vector3(0, 2.2, 0), 24, 5.0, 0.26, 0.7, Color("9a7ad0"), 2.0)
		"far": burst(e[1] + Vector3(0, 2.2, 0), 8, 2.0, 0.2, 0.5, Color("9a9ad0"), 2.0)
		"splash":
			for i in 14:
				smoke(e[1], Vector3(_rng.randfn(), absf(_rng.randfn()) + 0.4, _rng.randfn()) * 3.6, 0.45, 0.8, Color(INK, 0.95), 7.0, 1.2, 0.5)
			burst(e[1], 14, 6.0, 0.2, 0.6, VIOLET, 4.0)
		"fell", "inked":
			for i in 8:
				smoke(e[1] + _jit(0.6), Vector3(0, 2.0, 0), 0.8, 1.0, Color(0.96, 0.86, 0.82, 0.4) if e[0] == "fell" else INK)
		"warn_drop": super.mark(Vector3(e[1].x, 0.05, e[1].y), 2.5, e[2], 1.0, Color("c060ff"))
		"ink_drop":
			for i in 18:
				var a := TAU * i / 18.0
				smoke(Vector3(e[1].x, 0.3, e[1].y), Vector3(cos(a) * 5.0, 3.0, sin(a) * 5.0), 0.6, 0.7, Color(INK, 0.95), 9.0, 1.0, 0.8)
			shake(0.16)
		"warn_erase", "erase":
			var mid: Variant = (TAU / 6.0) * (e[1] + 0.5)
			for i in 26 if e[0] == "erase" else 12:
				var a: Variant = mid + _rng.randf_range(-0.5, 0.5)
				var r := _rng.randf_range(6.5, 18.0)
				smoke(CloudMap.ground(CloudMap.ARENA + Vector2.from_angle(a) * r, 0.2), Vector3(0, -2.0 if e[0] == "erase" else 1.2, 0), 1.1, 1.3, INK)
			if e[0] == "erase":
				shake(0.3)
		"redraw":
			var mid: Variant = (TAU / 6.0) * (e[1] + 0.5)
			for i in 40:
				var a: Variant = mid + _rng.randf_range(-0.5, 0.5)
				spark(CloudMap.ground(CloudMap.ARENA + Vector2.from_angle(a) * _rng.randf_range(6.0, 19.0), 0.2), Vector3(0, 2.2, 0), 0.18, 1.0, CloudModels.HUES[i % 5])
		"mote": burst(e[1], 26, 5.0, 0.24, 1.0, WARM, 1.0)
		"remember":
			burst(_mask.global_position, 60, 11.0, 0.36, 1.3, CloudModels.HUES[e[1]], 0.0)
			shake(0.45)
		"boss":
			if e[1] == "wake":
				shake(0.9)
			elif e[1] == "open":
				burst(_mask.global_position, 70, 12.0, 0.34, 1.4, WARM, 0.0)
