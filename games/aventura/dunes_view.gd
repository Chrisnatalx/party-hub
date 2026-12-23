## Dibuja el capítulo 3: reloj de sol, barriletes, rayos de luz, losas, tormenta, tablas y el
## escorpión de vidrio.
class_name DunesView
extends AdventureStage

const BEAM_Y := 1.9  # alto de los rayos sobre el piso
const TAIL := 8  # eslabones de la cola
const SAND := Color("dca078")
const DUSTS := 900

var sim: DunesSim
var _digs: Array = []
var _pieces: Array = []
var _kites: Array = []
var _strings: Array = []
var _kite_gone := {}
var _bugs: Array = []
var _faces: Array = []  # por sala, por espejo
var _goals: Array = []  # [apagada, prendida, sala, cuál, luz]
var _duos: Array = []  # [nodo, [sala, espejo]]
var _rays: Array = []  # tramos de luz: se reusan
var _used := 0
var _plates: Array = []  # [apagada, prendida, violeta apagada, violeta prendida]
var _boards: Array = []
var _boss := Node3D.new()
var _links: Array = []
var _stinger := MeshInstance3D.new()
var _claws: Array = []  # [pinza, eslabón, eslabón]
var _shields: Array = []  # espejos de la arena
var _tip := Vector3.ZERO
var _raise := 0.0
var _end := 0.0
var _dust: MultiMesh
var _dust_mat: ShaderMaterial
var _dust_i := 0
var live := Touchy.new(self)

func setup(p_sim: DunesSim, p_world: AdventureWorld) -> void:
	sim = p_sim
	_sim = p_sim
	world = p_world
	focus = sim.center
	wave = DunesMap.wave
	_fire = Color("ffd070")
	for h in sim.heroes:
		_add_body(h)
		var s := MeshInstance3D.new()
		s.mesh = DunesModels.scarf(h.color)
		_bodies[h].body.add_child(s)
	_setup_route(DunesModels.hoop(), DunesModels.bug(), func(i: int) -> Mesh: return DunesModels.shards(1.4, 4.0, i % 4))
	var i := 0
	for n in get_children():  # las rocas de cristal nacen de la arena
		if n is MeshInstance3D and n.visibility_range_end == 500.0:
			var q: Array = sim.pillars[i]
			n.scale = Vector3(q[2] / 1.3, 1.25, q[2] / 1.3)
			n.position = _sky(Vector2(q[1], 0), q[0])
			i += 1
	for q in sim.ramps:
		_node(DunesModels.ramp(), _sky(Vector2(q[1], 0), q[0])).visibility_range_end = 420.0
	for q in DunesMap.DIGS:
		_digs.append(_node(DunesModels.mound(), DunesMap.ground(q)))
		live.add(_digs[-1], {"r": 1.9, "color": Color("ffd98a")})
	for j in DunesMap.PIECES:
		_pieces.append(_node(DunesModels.piece(), Vector3.ZERO))
		live.add(_pieces[-1], {"r": 1.3, "color": Color("5fe8dc"), "soft": 0.4})
	for j in DunesMap.KITES.size():
		_kites.append(_node(DunesModels.kite(j), DunesMap.kite(j)))
	for r in DunesMap.ROOMS.size():
		var row := []
		var room: Dictionary = DunesMap.ROOMS[r]
		for j in room.mirrors.size():
			var at := DunesMap.ground(room.mirrors[j][0])
			row.append(_node(DunesModels.mirror_face(), at))
			if sim.heavy[r].has(j):
				_duos.append([_node(DunesModels.duo(), at), [r, j]])
				live.add(_duos[-1][0], {"r": 2.6, "pair": true, "ring": false, "soft": 0.0})
			live.add(row[j], {"r": 1.7, "soft": 0.35, "ring": not sim.heavy[r].has(j)})
		_faces.append(row)
		for j in room.goals.size():
			var at := DunesMap.ground(room.goals[j])
			_goals.append([_node(DunesModels.source(false, false), at), _node(DunesModels.source(false, true), at), r, j, null])
			live.add(_goals[-1][0], {"ring": false, "soft": 0.4})
			live.add(_goals[-1][1], {"ring": false, "soft": 0.7})
	for j in 9:
		_plates.append([_node(DunesModels.plate(false), Vector3.ZERO), _node(DunesModels.plate(true), Vector3.ZERO), _node(DunesModels.plate(false, true), Vector3.ZERO), _node(DunesModels.plate(true, true), Vector3.ZERO)])
		for q in 4:
			live.add(_plates[j][q], {"r": 2.1, "color": Color("ffc860"), "pair": q > 1, "ring": q % 2 == 0, "soft": 0.6})
	for j in 8:  # tablas esperando clavadas en la arena
		var a := lerpf(PI * 1.1, PI * 1.9, j / 7.0)
		var n := _node(DunesModels.board([Color("ff5f7a"), Color("4fb0ff"), Color("ffb03f"), Color("5fe0b0")][j % 4]), DunesMap.ground(DunesMap.BOARDS + Vector2(cos(a), sin(a)) * 8.0, 1.7))
		n.rotation = Vector3(-PI * 0.5 + 0.12, 0.3 * sin(j * 2.0), 0)
		_boards.append(n)
	for m in DunesMap.MIRRORS:
		var n := _node(DunesModels.mirror_face(), DunesMap.ground(DunesMap.ARENA + m))
		n.scale = Vector3.ONE * 1.25
		_shields.append(n)
		live.add(n, {"r": 2.2, "color": Color("9fe8ff"), "soft": 0.4})
	var body := MeshInstance3D.new()
	body.mesh = DunesModels.scorpion()
	_boss.add_child(body)
	add_child(_boss)
	for j in TAIL:
		_links.append(_node(DunesModels.tail_link(j / float(TAIL - 1)), Vector3.ZERO))
	_stinger.mesh = DunesModels.stinger()
	add_child(_stinger)
	live.add(_stinger, {"ring": false})
	for sg in 2:
		_claws.append([_node(DunesModels.claw(), Vector3.ZERO), _node(DunesModels.tail_link(0.3), Vector3.ZERO), _node(DunesModels.tail_link(0.6), Vector3.ZERO)])
	_effects()
	_dust_mat = AdventureLook.shader("dust")
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	_dust = _multi(card, DUSTS, _dust_mat, true)
	for j in DUSTS:
		_dust.set_instance_custom_data(j, Color(-99, 0.01, 0, 0))
	_setup_camera()
	camera.far = 1100.0
	refresh()
	still(self)

func _mount(c: Color) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var n := MeshInstance3D.new()
	n.mesh = DunesModels.board(c)
	n.scale = Vector3.ONE * 1.5
	root.add_child(n)
	return {"root": root, "body": n, "wings": []}

# ---------------------------------------------------------------- estado de la misión

func refresh() -> void:
	for i in 5:
		if sim.wall() > DunesMap.GATES[i] + 1.0:
			world.open_gate(i, sim.step_time > 1.0 or sim.time < 0.1)
	for n in _boards:
		n.visible = sim.step <= DunesSim.Step.BOARDS

func bloom_goal() -> float:
	var from: float = [8.0, 92.0, 176.0, 266.0, 334.0, 440.0, 480.0, 1472.0, 1900.0][sim.step]
	var to: float = [86.0, 168.0, 258.0, 326.0, 430.0, 480.0, 480.0, 1530.0, 1900.0][sim.step]
	var t := float(sim.done_count()) / sim.goal()
	if sim.step == DunesSim.Step.STORM:
		t = clampf((sim.center.x - 336.0) / 84.0, 0.0, 1.0)
	return lerpf(from, to, clampf(t, 0.0, 1.0))

func place() -> String:
	if sim.flying():
		return "dusk" if sim.dist > sim.fly_length * 0.66 else "ride"
	if sim.in_arena():
		return "arena"
	if tour >= 0.0:
		return "dunes"
	if sim.step == DunesSim.Step.STORM and sim.center.x > 333.0:
		return "storm"
	return "temple" if sim.center.x > 174.0 and sim.center.x < 332.0 else "dunes"

# ---------------------------------------------------------------- cada cuadro

func draw(dt: float) -> void:
	now += dt
	live.before()
	_spark_mat.set_shader_parameter("now", now)
	_dust_mat.set_shader_parameter("now", now)
	_mark_mat.set_shader_parameter("now", now)
	for e in sim.events:
		_event(e)
	sim.events.clear()
	var ahead := _ahead()
	var want := bloom_goal()
	if sim.won():
		_end += dt
		world.bloom = 1506.0 + pow(_end, 2.0) * 9.0
	else:
		if absf(world.bloom - want) > 500.0:
			world.bloom = want
		world.bloom = lerpf(world.bloom, want, 1.0 - exp(-0.9 * dt)) if now > 0.2 else want
	world.mood(place(), 1.0 if now < 0.2 else 1.0 - exp(-1.1 * dt))
	world.update(dt, camera.position, reach if sim.step < DunesSim.Step.RIDE and tour < 0.0 else 0.0)
	world.trample(sim.heroes)
	world.show_crystal(_end)
	for h in sim.heroes:
		if sim.flying():
			_draw_rider(h, dt, ahead)
		else:
			_draw_hero(h, dt, ahead)
			if h.ground and Vector2(h.v.x, h.v.z).length() > AdventureBase.SPEED * 1.12 and _rng.randf() < dt * 40.0:  # se desliza
				dust(h.p + _jit(0.2), Vector3(-h.v.x * 0.2, 1.6, -h.v.z * 0.2), 0.32, 0.6, Color(SAND, 0.7), 2.0, 1.0, 1.4, 0.0)
	_used = 0
	_spin_stars()
	_draw_route(dt)
	_draw_shots()
	_draw_missions(dt)
	_draw_boss(dt)
	for i in range(_used, _rays.size()):
		_rays[i].visible = false
	live.after(dt, sim.heroes)
	_ambient(dt)
	_move_camera(dt)

func _draw_route(dt: float) -> void:
	super._draw_route(dt)
	for i in _storms.size():
		if _storms[i].visible:
			_storms[i].position.y -= 0.9
			_storms[i].scale = Vector3.ONE * 1.5
			_storms[i].rotation.z = 0.12 * sin(now * 14.0 + i)

## En el desierto no caen rayos: son remolinos.
func _bolt(i: int, x: float, d: float, dt: float) -> void:
	while _bolts.size() <= i:
		_bolts.append(_node(DunesModels.whirl(), Vector3.ZERO))
	var n: Node3D = _bolts[i]
	n.visible = true
	n.position = _sky(Vector2(x, -0.4), d)
	n.rotation.y = -now * 9.0 + i
	n.scale = Vector3.ONE * (1.0 + 0.06 * sin(now * 7.0 + i))
	if _rng.randf() < dt * 60.0:
		var a := _rng.randf() * TAU
		dust(n.position + Vector3(cos(a) * 1.6, _rng.randf() * 3.0, sin(a) * 1.6), Vector3(-sin(a) * 7.0, 5.0, cos(a) * 7.0), 0.5, 0.7, Color(SAND, 0.7), 0.0, 1.0, 1.0, 0.0)

func _draw_rider(h: AdventureBase.Hero, dt: float, ahead: float) -> void:
	var b: Dictionary = _bodies[h]
	var d: Node3D = b.dragon.root
	d.visible = h.safe <= 0.0 or fmod(now * 12.0 + h.id * 0.37, 1.0) < 0.75
	var f := h.f + h.fv * ahead
	var at := sim.dist + AdventureBase.FLY_SPEED * ahead
	d.position = _sky(Vector2(f.x, maxf(0.0, f.y) + 0.12), at)
	var air := clampf(h.f.y / 2.0, 0.0, 1.0)
	var hill := atan((DunesMap.wave(at + 2.0) - DunesMap.wave(at - 2.0)) / 4.0)
	b.lean = lerpf(b.lean, h.fv.x * 0.028, 1.0 - exp(-9.0 * dt))
	b.squash = lerpf(b.squash, 0.0, 1.0 - exp(-7.0 * dt))
	d.rotation = Vector3(-hill * (1.0 - air) - clampf(h.fv.y * 0.02, -0.4, 0.4) * air, PI - h.fv.x * 0.02, b.lean)
	var root: Node3D = b.root
	root.visible = d.visible
	root.transform = d.transform * Transform3D(Basis(Vector3.UP, 0.55), Vector3(0, 0.12, 0)).scaled_local(Vector3.ONE * 1.4)
	var tall: float = 1.0 - b.squash - 0.10 * (1.0 - air)
	b.body.position = Vector3.ZERO
	b.body.rotation = Vector3(0.16 + 0.10 * air, 0, 0.06 * sin(now * 6.0 + h.id))
	b.body.scale = Vector3(2.0 - tall, tall, 2.0 - tall)
	spring(b.hang, Vector3(h.fv.x * 0.03, clampf(-h.fv.y * 0.03, -0.3, 0.3), -0.26), 60.0, 7.0, dt)
	_pose(b, h, 0.3 + clampf(h.fv.x * -0.03, -0.4, 0.4), 0.1 * air, 1.0, 0.0)
	for i in 2:
		b.feet[i].position = Vector3((i * 2 - 1) * 0.36, 0.0, 0.1)
	b.arm.rotation.x = 0.4 + 0.3 * sin(now * 4.0 + h.id)
	for q in ["leaf", "fruit", "flame", "bubble"]:
		b[q].visible = false
	if h.f.y <= 0.02:  # estela de arena
		for i in 2:
			if _rng.randf() < dt * 55.0:
				dust(d.position + Vector3(_rng.randf_range(-0.6, 0.6), 0.1, 1.6), Vector3(-h.fv.x * 0.5 + _rng.randf_range(-2, 2), _rng.randf_range(1.5, 4.5), 6.0), 0.5, 0.6, Color(SAND, 0.7), 7.0, 0.8, 1.6, 0.0)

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
	reach = lerpf(reach, 14.0 + maxf(0.0, wide - 5.0) * 0.9, slow)
	focus.y = lerpf(focus.y, high * 0.45, slow)  # acompaña los saltos sin copiarlos
	camera.position = _sky(Vector2(mid * 0.8, 5.0 + focus.y), at - reach) + j
	camera.look_at(_sky(Vector2(mid * 0.85, 1.4 + focus.y * 0.7), at + 20.0) + j)
	world.set_focus(420.0)

func _move_camera(dt: float) -> void:
	var j := _jolt(dt)
	var slow := _ease(dt)
	if tour >= 0.0:  # baja del sol poniente al reloj
		var t := smoothstep(0.0, 1.0, tour)
		camera.position = Vector3(lerpf(118.0, 4.0, t), lerpf(26.0, 10.0, t), lerpf(34.0, 19.0, t))
		camera.look_at(Vector3(lerpf(60.0, 2.0, t), lerpf(14.0, 2.5, t), lerpf(-40.0, -2.0, t)))
		world.set_focus(140.0)
		focus = sim.center
		return
	if sim.flying():
		_follow_ride(j, slow)
		return
	var box := _crowd()
	var c: Vector3 = box[0]
	var half: Vector3 = box[1]
	var tilt := 0.52
	if sim.in_arena():
		c = Vector3(lerpf(DunesMap.ARENA.x, c.x, 0.25), 2.6, DunesMap.ARENA.y + 0.5)
		reach = lerpf(reach, 31.0, slow)
		tilt = 0.46
	else:
		var least: float = [17.0, 20.0, 27.0, 23.0, 20.0, 18.0][sim.step]
		var want := clampf(maxf(maxf(12.5 + half.x * 1.25, 12.0 + half.z * 1.8), 12.5 + half.y * 2.4), least, 48.0)
		reach = lerpf(reach, want, 1.0 - exp(-(4.0 if want > reach else 1.2) * dt))
		c.x += 1.6 if half.x < 6.0 else 0.0
		c.y += 0.6
		if sim.step == DunesSim.Step.MIRRORS:  # que se lea el recorrido de la luz
			tilt = 0.85
			for i in DunesMap.ROOMS.size():
				if not sim.got.has(i):
					var low := Vector2.INF
					var top := -Vector2.INF
					for q in DunesMap.ROOMS[i].mirrors:
						low = low.min(q[0])
						top = top.max(q[0])
					var mid := (low + top) * 0.5
					c = c.lerp(Vector3(mid.x, c.y, mid.y), 0.45 * smoothstep(30.0, 14.0, absf(c.x - mid.x)))
					break
		elif sim.step == DunesSim.Step.PLATES:
			tilt = 0.68
	if focus.distance_to(c) > 200.0:
		focus = c
		reach = 31.0 if sim.in_arena() else 18.0
	focus = focus.lerp(c, slow)
	camera.position = focus + Vector3(0, tilt, 1.0).normalized() * reach + j
	camera.position.y = maxf(camera.position.y, DunesMap.height(camera.position.x, camera.position.z) + 2.0)
	camera.look_at(focus + Vector3(0, 0.6, 0) + j)
	world.set_focus(reach + (20.0 if sim.in_arena() else 0.0))

# ---------------------------------------------------------------- polvo

## Nubecita de arena. `long`: cuánto se estira en la dirección en que vuela.
func dust(p: Vector3, v: Vector3, size: float, life: float, c: Color, gravity := 0.0, drag := 1.0, grow := 1.0, long := 0.0) -> void:
	var i := _dust_i
	_dust_i = (_dust_i + 1) % DUSTS
	_dust.set_instance_transform(i, Transform3D(v, Vector3(size, gravity, drag), Vector3.BACK, p))
	_dust.set_instance_color(i, c)
	_dust.set_instance_custom_data(i, Color(now, life, grow, long))

func puff(p: Vector3, count: int, speed: float, size: float, life: float, c: Color, gravity := 6.0) -> void:
	for i in count:
		var d := Vector3(_rng.randfn(), absf(_rng.randfn()) * 0.9, _rng.randfn()).normalized()
		dust(p, d * speed * _rng.randf_range(0.4, 1.0), size * _rng.randf_range(0.8, 1.6), life * _rng.randf_range(0.7, 1.3), c, gravity * 0.6, 2.5, 1.6)

# ---------------------------------------------------------------- rayos de luz

static var _beam_mesh: Mesh
static var _beam_mats := {}

static func _beam_mat(c: Color, core: bool) -> StandardMaterial3D:
	var key := "%s%s" % [c.to_html(), core]
	if not _beam_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = c.lightened(0.25) * 1.25 if core else Color(c.r, c.g, c.b, 0.20)
		if not core:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_beam_mats[key] = m
	return _beam_mats[key]

## Un tramo de luz de `a` hasta `b`.
func _beam(a: Vector3, b: Vector3, r: float, c: Color) -> void:
	if a.distance_to(b) < 0.02:
		return
	if _beam_mesh == null:
		var m := CylinderMesh.new()
		m.top_radius = 1.0
		m.bottom_radius = 1.0
		m.height = 1.0
		m.radial_segments = 10
		m.rings = 0
		_beam_mesh = m
	if _used >= _rays.size():
		var n := _node(_beam_mesh, Vector3.ZERO)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var halo := MeshInstance3D.new()
		halo.mesh = _beam_mesh
		halo.scale = Vector3(3.4, 1.0, 3.4)
		halo.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(halo)
		_rays.append(n)
	var n: MeshInstance3D = _rays[_used]
	_used += 1
	n.visible = true
	n.material_override = _beam_mat(c, true)
	n.get_child(0).material_override = _beam_mat(c, false)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
	n.transform = Transform3D(Basis(x * r, b - a, x.cross(y) * r), (a + b) * 0.5)

# ---------------------------------------------------------------- misiones

func _draw_missions(dt: float) -> void:
	_draw_dial(dt)
	_draw_kites(dt)
	_draw_bugs(dt)
	_draw_mirrors(dt)
	_draw_plates(dt)

func _draw_dial(dt: float) -> void:
	for i in _digs.size():
		var on: bool = sim.step == DunesSim.Step.DIAL and sim.digs[i][1] > 0
		_digs[i].visible = on
		live.show(_digs[i], on)
		if not on:
			continue
		_digs[i].position = DunesMap.ground(sim.digs[i][2])
		_digs[i].scale = Vector3(1, 0.45 + 0.18 * sim.digs[i][1], 1)
		if _rng.randf() < dt * 7.0:  # destello que se ve de lejos
			spark(_digs[i].position + Vector3(_rng.randf_range(-0.7, 0.7), 0.6, _rng.randf_range(-0.7, 0.7)), Vector3(0, 2.4, 0), 0.16, 1.0, Color("ffe08a"), 0.0, 0.4)
	var top := DunesMap.ground(DunesMap.DIAL, 0.30)
	for i in _pieces.size():
		var n: Node3D = _pieces[i]
		var placed: bool = sim.step > DunesSim.Step.DIAL or (i < sim.pieces.size() and sim.pieces[i][2])
		n.visible = sim.step < DunesSim.Step.RIDE and (placed or i < sim.pieces.size())
		live.show(n, n.visible and not placed and sim.pieces[i][1] == null)
		if not n.visible:
			continue
		if placed:
			if sim.step == DunesSim.Step.DIAL:
				live.done(n)
			var a := TAU * i / 8.0
			n.rotation = Vector3(0, a, 0)
			n.scale = n.scale.lerp(Vector3.ONE, 1.0 - exp(-6.0 * dt))
			n.position = n.position.lerp(top + Vector3(sin(a), 0, cos(a)) * 3.2, 1.0 - exp(-7.0 * dt)) if now > 0.2 else top + Vector3(sin(a), 0, cos(a)) * 3.2
			continue
		var q: Array = sim.pieces[i]
		n.scale = Vector3.ONE * 0.62
		if q[1] == null:
			n.position = q[0] + Vector3(0, 0.3 + 0.15 * sin(now * 3.0), 0)
			n.rotation = Vector3(0.5, now * 1.5, 0)
			if _rng.randf() < dt * 14.0:
				spark(n.position + _jit(0.7), Vector3(0, 1.2, 0), 0.14, 0.8, Color("ffe08a"))
		else:
			n.position = _bodies[q[1]].root.position + Vector3(0, 2.35, 0)
			n.rotation = Vector3(0.05 * sin(now * 9.0), _bodies[q[1]].yaw, 0)
	if sim.step > DunesSim.Step.DIAL and sim.step <= DunesSim.Step.KITES and sim.center.x < 120.0:
		_beam(top + Vector3(0, 0.4, 0), top + Vector3(0, 60, 0), 0.5, Color("ffc860"))

func _draw_kites(dt: float) -> void:
	for i in _kites.size():
		var n: Node3D = _kites[i]
		var at := DunesMap.kite(i)
		var free: bool = sim.step > DunesSim.Step.KITES or sim.got.has(i) if sim.step >= DunesSim.Step.KITES else false
		if free:
			_kite_gone[i] = _kite_gone.get(i, 0.0) + dt
		var t: float = _kite_gone.get(i, 0.0)
		n.visible = sim.step < DunesSim.Step.MIRRORS and t < 9.0
		if not n.visible:
			continue
		var sway := Vector3(0.35 * sin(now * 1.1 + i), 0.22 * sin(now * 1.7 + i * 2.0), 0)
		n.position = at + sway + Vector3(-1.6 * t, 0.9 * t * t, -1.2 * t)  # al soltarla se va al cielo
		n.rotation = Vector3(-0.25, 0.25 * sin(now * 0.8 + i), 0.22 * sin(now * 1.3 + i) - 0.25)
		n.scale = Vector3.ONE * 1.15
		if t <= 0.0:
			_beam(DunesMap.ground(Vector2(at.x, at.z)), n.position - Vector3(0, 0.2, 0), 0.016, Color("fff0d0"))
	if sim.step != DunesSim.Step.KITES:
		return
	for i in DunesMap.JETS.size():
		var p := DunesMap.ground(DunesMap.JETS[i], 0.3)
		if absf(p.x - sim.center.x) > 44.0:
			continue
		var on := sim.jet_on(i)
		if on:
			for q in 3:
				if _rng.randf() < dt * 42.0:
					dust(p + Vector3(_rng.randf_range(-0.7, 0.7), 0, _rng.randf_range(-0.7, 0.7)), Vector3(_rng.randf_range(-1.2, 1.2), _rng.randf_range(11, 17), _rng.randf_range(-1.2, 1.2)), 0.55, 0.9, Color(SAND, 0.75), 13.0, 0.4, 1.4, 0.0)
		elif sim.jet_t(i) > DunesSim.JET_EVERY - 1.0 and _rng.randf() < dt * 24.0:  # avisa que viene
			spark(p + _jit(0.9), Vector3(0, 2.2, 0), 0.2, 0.5, Color("ffb050"))

func _draw_bugs(dt: float) -> void:
	while _bugs.size() < sim.bugs.size():
		var fresh := _node(DunesModels.bug(), Vector3.ZERO)
		_bugs.append(fresh)
	for i in _bugs.size():
		_bugs[i].visible = i < sim.bugs.size()
		if not _bugs[i].visible:
			continue
		var b: DunesSim.Bug = sim.bugs[i]
		var n: Node3D = _bugs[i]
		n.scale = Vector3.ONE * 1.15
		n.position = DunesMap.ground(b.p)
		if b.away > 0.0:
			n.position.y += 1.15
			n.rotation = Vector3(0, n.rotation.y, lerp_angle(n.rotation.z, PI + 0.16 * sin(now * 9.0), 1.0 - exp(-9.0 * dt)))
		else:
			if b.v.length() > 0.2:
				n.rotation.y = lerp_angle(n.rotation.y, atan2(b.v.x, b.v.y), 1.0 - exp(-7.0 * dt))
			n.rotation.z = lerp_angle(n.rotation.z, 0.05 * sin(now * 18.0), 1.0 - exp(-9.0 * dt))
			n.position.y += 0.06 * absf(sin(now * 14.0 + i))

func _draw_mirrors(dt: float) -> void:
	var show_ := sim.step >= DunesSim.Step.KITES and sim.step <= DunesSim.Step.PLATES
	for r in _faces.size():
		for j in _faces[r].size():
			var to := PI * 0.25 if sim.mirrors[r][j] == 0 else -PI * 0.25
			var n: Node3D = _faces[r][j]
			live.show(n, sim.step == DunesSim.Step.MIRRORS and not sim.got.has(r))
			n.rotation.y = lerpf(n.rotation.y, to, 1.0 - exp(-9.0 * dt)) if now > 0.2 else to
	for q in _duos:
		q[0].visible = sim.step <= DunesSim.Step.MIRRORS and not (sim.step == DunesSim.Step.MIRRORS and sim.got.has(q[1][0]))
		live.show(q[0], q[0].visible)
		q[0].scale = Vector3.ONE * (1.0 + (0.05 * sin(now * 14.0) if sim.pushing(q[1]) else 0.0))
	for q in _goals:
		var on: bool = sim.step > DunesSim.Step.MIRRORS or (sim.step == DunesSim.Step.MIRRORS and sim.lit[q[2]].has(q[3]))
		q[0].visible = not on
		if on and not q[1].visible and now > 0.2:  # recién le llegó la luz
			live.touch(q[1], 1.3)
			burst(q[1].position + Vector3(0, 1.9, 0), 26, 5.0, 0.2, 0.9, Color("ffd98a"), -0.5)
		live.show(q[1], on)
		q[1].visible = on
		if on and q[4] == null:
			q[4] = world._glow(q[0].position + Vector3(0, 2.0, 0.6), Color("ffd070"), 4.5, 11.0)
		elif q[4] != null:
			q[4].visible = on
	if not show_:
		return
	for r in sim.beams.size():
		var solved: bool = sim.step > DunesSim.Step.MIRRORS or sim.got.has(r)
		for path in sim.beams[r]:
			for i in path.size() - 1:
				var a := Vector3(path[i].x, DunesMap.FLOOR + BEAM_Y, path[i].y)
				var b := Vector3(path[i + 1].x, DunesMap.FLOOR + BEAM_Y, path[i + 1].y)
				_beam(a, b, 0.13 if solved else 0.09 + 0.012 * sin(now * 7.0 + i), Color("ffd46a") if solved else Color("ffb048"))
				if absf(a.x - sim.center.x) < 40.0 and _rng.randf() < dt * 9.0:
					spark(a.lerp(b, _rng.randf()) + _jit(0.2), _jit(0.5), 0.08, 1.1, Color("ffe6a0"))

func _draw_plates(dt: float) -> void:
	var on := sim.step == DunesSim.Step.PLATES
	for i in _plates.size():
		for n in _plates[i]:
			n.visible = false
		if not on or i >= sim.plates.size():
			continue
		var stay: bool = sim.held[i]
		var lit: bool = sim.plates[i] > 0.0
		var n: Node3D = _plates[i][(2 if stay else 0) + (1 if lit else 0)]
		n.visible = true
		live.show(n, true)
		n.position = sim.plate_at(i)
		n.scale = Vector3.ONE * (1.0 if sim.plates_rest <= 0.0 else smoothstep(1.2, 0.3, sim.plates_rest) + 0.01)
		if lit:  # columna de luz: se acorta a medida que se apaga
			var left := 1.0 if stay else clampf(sim.plates[i] / sim.hold(), 0.0, 1.0)
			_beam(n.position + Vector3(0, 0.2, 0), n.position + Vector3(0, 0.3 + 5.0 * left, 0), 0.10, Color("b878ff") if stay else Color("ffc050"))

# ---------------------------------------------------------------- el escorpión

func _draw_boss(dt: float) -> void:
	var on := sim.in_arena()
	_boss.visible = on
	_stinger.visible = on
	for n in _links:
		n.visible = on
	for q in _claws:
		for n in q:
			n.visible = on
	for i in _shields.size():
		var n: Node3D = _shields[i]
		n.visible = on
		if not on:
			continue
		var d := sim.boss_at() - sim.mirror_at(i)
		n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.y), 1.0 - exp(-4.0 * dt))
		var dim: bool = sim.dull[i] > 0.0
		live.show(n, not dim and sim.boss_mode == "hunt")
		n.rotation.x = lerpf(n.rotation.x, 0.35 if dim else 0.0, 1.0 - exp(-6.0 * dt))
		if not dim and sim.boss_mode == "hunt" and _rng.randf() < dt * 5.0:
			spark(n.position + Vector3(0, 2.4, 0) + _jit(1.1), Vector3(0, 0.8, 0), 0.13, 0.8, Color("bff4ff"))
	if not on:
		return
	var won := sim.won()
	var rise := smoothstep(0.0, 3.2, sim.boss_t) if sim.boss_mode == "wake" else 1.0
	var open := sim.boss_mode == "open"
	var c := Vector3(sim.boss_at().x, 0, sim.boss_at().y)
	if sim.boss_mode == "wake" and rise < 1.0:
		for i in 4:
			if _rng.randf() < dt * 40.0:
				dust(c + Vector3(_rng.randf_range(-5, 5), 0.2, _rng.randf_range(-4, 4)), Vector3(_rng.randf_range(-3, 3), _rng.randf_range(4, 9), _rng.randf_range(-1, 4)), 0.7, 1.0, Color(SAND, 0.8), 9.0, 0.6, 1.4, 0.0)
	_boss.position = c + Vector3(0.10 * sin(now * 2.0), -8.5 * (1.0 - rise) + 0.12 * sin(now * 2.6) - (0.7 if open else 0.0) - (0.8 * smoothstep(0.0, 2.0, _end) if won else 0.0), 0)
	_boss.rotation = Vector3(0.10 if open else 0.0, 0.10 * sin(now * 0.9), 0.02 * sin(now * 5.0))
	# cola: curva desde atrás del cuerpo hasta el aguijón
	var goal := sim.sting() if not won else c + Vector3(3.0, 5.0, -3.0)
	goal.y -= 8.5 * (1.0 - rise)
	if not sim.aim.is_empty():
		goal += Vector3(cos(sim.aim.a), -0.4, sin(sim.aim.a)) * 1.2 + _jit(0.05 * sim.aim.t)
	elif not open:
		goal += Vector3(0.7 * sin(now * 1.2), 0.35 * sin(now * 1.9), 0)
	_tip = goal if _tip.distance_to(goal) > 30.0 else _tip.lerp(goal, 1.0 - exp(-7.0 * dt))
	var p0 := _boss.position + Vector3(0, 3.0, -4.2)
	var p1 := p0 + Vector3(0, 6.5, -6.0)
	var p2 := _tip + Vector3(0, 6.0 if open else 3.4, -2.2 if open else -4.4)
	for i in TAIL:
		var t := (i + 0.4) / TAIL
		_links[i].position = p0.bezier_interpolate(p1, p2, _tip, t)
		var ahead: Variant = p0.bezier_interpolate(p1, p2, _tip, minf(1.0, t + 0.06)) - _links[i].position
		if ahead.length() > 0.01 and absf(ahead.normalized().x) < 0.99:
			_links[i].look_at(_links[i].position + ahead, Vector3.RIGHT, true)
	_stinger.position = _tip
	var face := Vector3(0, -0.35, 1.0)
	if not sim.aim.is_empty():
		face = Vector3(cos(sim.aim.a), -0.45, sin(sim.aim.a))
	_stinger.look_at(_tip + face, Vector3.UP, true)
	_stinger.scale = _stinger.scale.lerp(Vector3.ONE * (1.25 if open else 1.0), 1.0 - exp(-8.0 * dt))
	live.show(_stinger, open)
	live.fill(_stinger, 1.0 if open else (0.55 * clampf(sim.aim.t, 0.0, 1.0) if not sim.aim.is_empty() else 0.0))
	if open:
		for i in 2:
			if _rng.randf() < dt * 22.0:
				spark(_tip + _jit(1.4), Vector3(0, 1.8, 0), 0.24, 0.7, Color("ff9ae0"))
	# pinzas: se levantan antes de golpear
	_raise = lerpf(_raise, 1.0 if not sim.slams.is_empty() else 0.0, 1.0 - exp(-6.0 * dt))
	for i in 2:
		var sg := i * 2.0 - 1.0
		var hand := _boss.position + Vector3(sg * (5.0 + 0.3 * sin(now * 1.7 + i)), 1.7 + 3.6 * _raise + 0.25 * sin(now * 2.3 + i * 2.0) - (1.0 if open or won else 0.0), 4.4 + (1.0 if open else 0.0))
		var root := _boss.position + Vector3(sg * 2.0, 2.0, 2.6)
		_claws[i][0].position = hand
		_claws[i][0].rotation = Vector3(-0.7 * _raise + 0.12, -sg * 0.35, 0)
		_claws[i][0].scale = Vector3.ONE * 1.15
		for q in 2:
			_claws[i][q + 1].position = root.lerp(hand, 0.30 + 0.36 * q) + Vector3(sg * 0.5, 0.35, 0)
			_claws[i][q + 1].scale = Vector3.ONE * (0.85 - 0.12 * q)
	# puntería: rojo si va a la gente, dorado si lo va a parar un espejo
	if not sim.aim.is_empty():
		var a: float = sim.aim.a
		var dir := Vector2.from_angle(a)
		var hit := sim.mirror_on(a)
		var far: float = (sim.mirror_at(hit) - sim.boss_at()).dot(dir) if hit >= 0 else 34.0
		var end := sim.boss_at() + dir * far
		var late: bool = sim.aim.t > (DunesSim.AIM_TIME * (1.0 - 0.12 * sim.boss_phase)) - DunesSim.LOCK
		var r: Variant = 0.03 + 0.03 * sim.aim.t
		if not late or fmod(now * 14.0, 1.0) < 0.6:
			_beam(_tip, Vector3(end.x, 2.4 if hit >= 0 else 0.3, end.y), r, Color("ffc840") if hit >= 0 else Color("ff3050"))
		if _rng.randf() < dt * 40.0:  # junta energía
			var s := _jit(3.0)
			spark(_tip + s, -s * 2.4, 0.22, 0.4, Color("ff9ae0"), 0.0, 0.0)
	if not sim.ray.is_empty():
		var k: float = 1.0 - sim.ray[3] / 0.6
		var to := Vector3(sim.ray[1].x, 2.4 if sim.ray[2] >= 0 else 0.3, sim.ray[1].y)
		_beam(_tip, to, 0.42 * k + 0.02, Color("ff5ac0"))
		if sim.ray[2] >= 0:
			_beam(to, _boss.position + Vector3(0, 3.2, 2.0), 0.42 * k + 0.02, Color("ffd050"))

func _ambient(dt: float) -> void:
	if tour >= 0.0:
		return
	if sim.flying():
		for i in 2:  # arena que corre a los costados
			if _rng.randf() < dt * 30.0:
				dust(_sky(Vector2(_rng.randf_range(-22, 22), _rng.randf_range(0.3, 3.0)), sim.dist + _rng.randf_range(20, 70)), Vector3(-6, 0.4, 0), 0.22, 1.4, Color(SAND, 0.6), 0.0, 0.2, 0.6, 0.0)
		return
	var c := sim.center
	if place() == "storm":
		var gust := sim.wind == "gust"
		for i in 9 if gust else (5 if sim.wind == "warn" else 3):
			if _rng.randf() < dt * 55.0:
				var p := Vector2(c.x + _rng.randf_range(-6, 34), c.z + _rng.randf_range(-20, 14))
				dust(DunesMap.ground(p, _rng.randf_range(0.2, 6.0)), Vector3(-38.0 if gust else -15.0, _rng.randf_range(-0.6, 1.0), _rng.randf_range(-2, 2)), 0.75 if gust else 0.5, 0.9, Color(SAND, 0.24 if gust else 0.22), 0.0, 0.1, 1.2, 4.0 if gust else 2.0)
		if gust:
			_shake = maxf(_shake, 0.22)
		return
	for i in 2:
		if _rng.randf() < dt * 12.0:
			var p := Vector2(c.x + _rng.randf_range(-24, 26), c.z + _rng.randf_range(-18, 12))
			var alive := p.x < world.bloom
			spark(DunesMap.ground(p, _rng.randf_range(0.3, 5.0)), Vector3(-1.4, 0.3, 0.2), 0.07, 3.0, Color("ffe0a0") if alive else Color(0.6, 0.6, 0.8, 0.5), 0.0, 0.2)

# ---------------------------------------------------------------- avisos

func _event(e: Array) -> void:
	super._event(e)
	match e[0]:
		"step": refresh()
		"got":
			var c: Color = {"piece": Color("ffd060"), "kite": Color("ff9ac0"), "ray": Color("ffe08a"), "plates": Color("ffd070"), "storm": Color("9affc0"), "heart": Color("ff7ad8")}[e[2]]
			burst(e[1], 46, 9.0, 0.28, 1.2, c, 1.0)
			mark(e[1] - Vector3(0, 0.8, 0), 5.0, 0.8, 0.0, c)
			if e[2] == "heart":
				burst(e[1], 120, 16.0, 0.45, 1.5, c, 4.0)
				shake(0.9)
		"dig":
			var q := live.close_by(e[1], 2.0)
			if q != null:
				live.touch(q, 1.0)
			puff(e[1] + Vector3(0, 0.3, 0), 18, 6.0, 0.34, 0.6, Color(SAND, 0.8), 12.0)
		"found": burst(e[1] + Vector3(0, 0.8, 0), 34, 7.0, 0.24, 1.0, Color("ffe08a"), 3.0)
		"bug": burst(e[1] + Vector3(0, 0.5, 0), 26, 7.0, 0.3, 0.7, Color("6fb8ff"), 8.0)
		"pick": burst(e[1], 12, 3.0, 0.16, 0.5, Color("ffe08a"), -1.0)
		"flip": burst(e[1], 20, 6.0, 0.22, 0.6, Color("8fd0ff"), 6.0)
		"turn":
			var p := DunesMap.ground(DunesMap.ROOMS[e[1]].mirrors[e[2]][0], 1.9)
			burst(p, 16, 5.0, 0.18, 0.5, Color("e8f8ff"), 0.0)
			live.touch(_faces[e[1]][e[2]], 1.0)
		"push":
			var p := DunesMap.ground(DunesMap.ROOMS[e[1]].mirrors[e[2]][0], 0.3)
			mark(p, 3.0, DunesSim.PAIR_TIME, 0.0, Color("b878ff"))
			live.touch(_faces[e[1]][e[2]], 0.6)
			burst(p + Vector3(0, 0.6, 0), 10, 3.0, 0.18, 0.5, Color("c890ff"), 0.0)
		"plate":
			burst(e[1] + Vector3(0, 0.3, 0), 16, 5.0, 0.18, 0.6, Color("ffe08a"), 0.0)
			mark(e[1], 2.4, 0.5, 0.0, Color("ffd070"))
			for i in mini(sim.plates.size(), _plates.size()):
				if sim.plate_at(i).distance_to(e[1]) < 1.2:
					for n in _plates[i]:
						live.touch(n, 0.9)
		"fade": burst(e[1] + Vector3(0, 0.3, 0), 8, 2.0, 0.2, 0.6, Color(0.6, 0.6, 0.8, 0.6), -1.0)
		"wind":
			if e[1] == "warn":  # marca los reparos
				for q in DunesMap.SHELTERS:
					if absf(q.x - sim.center.x) < 32.0:
						mark(DunesMap.ground(q + Vector2(-3.0, 0), 0.1), 2.8, DunesSim.WARN + DunesSim.GUST, 0.0, Color("7affb0"))
						mark(DunesMap.ground(q + Vector2(-3.0, 0), 0.1), 2.8, DunesSim.WARN, 0.0, Color("7affb0"))
			elif e[1] == "gust":
				shake(0.5)
		"thud":
			puff(_sky(e[1], sim.dist), 22, 8.0, 0.5, 0.6, Color(SAND, 0.8), 9.0)
			for h in sim.heroes:
				if h.f.distance_to(e[1]) < 1.0:
					_bodies[h].squash = 0.25
		"ramp": burst(_sky(e[1], sim.dist), 24, 9.0, 0.3, 0.7, DunesModels.TURQ, 2.0)
		"ray":
			shake(0.35)
			if e[1] >= 0:
				burst(DunesMap.ground(sim.mirror_at(e[1]), 2.4), 40, 11.0, 0.3, 0.7, Color("ffe08a"), 0.0)
				live.touch(_shields[e[1]], 1.5)
		"glass":
			burst(Vector3(sim.boss_at().x, 3.5, sim.boss_at().y + 2.0), 60, 13.0, 0.34, 1.0, Color("c8a0ff"), 9.0)
			shake(0.5)
		"boss":
			if e[1] == "wake":
				shake(1.0)
			elif e[1] == "open":
				burst(sim.sting(), 60, 10.0, 0.4, 1.0, Color("ff9ae0"), 0.0)
		"crack":
			burst(e[1], 12, 7.0, 0.24, 0.4, Color("ff9ae0"))
			live.touch(_stinger, 1.0)
			shake(0.05)
		"warn_slam": mark(Vector3(e[1].x, 0.05, e[1].y), 2.7, e[2], 1.0, Color("ff5a5a"))
		"slam":
			puff(Vector3(e[1].x, 0.3, e[1].y), 26, 9.0, 0.5, 0.7, Color(SAND, 0.8), 9.0)
			mark(Vector3(e[1].x, 0.05, e[1].y), 3.4, 0.4, 0.0, Color("ffb070"))
			shake(0.25)
