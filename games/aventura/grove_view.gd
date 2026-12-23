## Dibuja el capítulo 5: hormigas y cargas, trampolines, gotas de rocío, mariposas, la hoja en
## el charco, las libélulas y la reina tejedora. Cámara baja y cerca, como una foto macro.
class_name GroveView
extends AdventureStage

const S := GroveSim.Step
const SILK := Color("eaf4ff")
const TONES := [Color("ffc72a"), Color("2a9eff"), Color("ff4d6b"), Color("5ce675")]
const FLIES := [Color("38c8b8"), Color("ff7a5a"), Color("7a8cff"), Color("ffc04a"), Color("e86ac0"), Color("6ad05a"), Color("4ab0ff"), Color("b07aff")]

var sim: GroveSim
var land: GroveWorld
var _heading := 0.0  # hacia dónde mira la cámara: ángulo en el suelo
var _fill := OmniLight3D.new()
var _loads: Array = []
var _ants: Array = []
var _bugs: Array = []
var _pads: Array = []  # [nodo, resorte]
var _bells: Array = []  # [cerrada, abierta, luz]
var _planks: Array = []
var _ladies: Array = []
var _drops := {}  # id -> [nodo, resorte de inclinación, sacudón, tamaño, visto]
var _nozzles: Array = []
var _sprouts: Array = []  # [seco, vivo, platito, crecimiento]
var _moths: Array = []  # [raíz, cuerpo, alas, luz, vuelo]
var _spots: Array = []
var _raft := MeshInstance3D.new()
var _tilt := [Vector2.ZERO, Vector2.ZERO]
var _lamps: Array = []
var _falls: Array = []  # gotas que caen: se reusan
var _striders: Array = []
var _shy: Array = []  # libélulas que esperan
var _nets: Array = []
var _queen := {}
var _legs: Array = []
var _knots: Array = []
var _webs: Array = []
var _pups: Array = []
var _cocoons := {}
var _threads: Array = []
var _used := 0
var _fluffs: Array = []
var _end := 0.0
var _hop_dip: Array = [0.0, 0.0]
var _pull := 0.0
var live := Touchy.new(self)

func setup(p_sim: GroveSim, p_world: AdventureWorld) -> void:
	sim = p_sim
	_sim = p_sim
	world = p_world
	land = p_world as GroveWorld
	focus = sim.center
	_heading = _wanted_heading()
	_fire = Color("bff4ff")
	for h in sim.heroes:
		_add_body(h)
		var c := _node(_cocoon(), Vector3.ZERO)
		c.visible = false
		_cocoons[h] = c
	_setup_route(GroveModels.hoop(), GroveModels.midge(), func(i: int) -> Mesh: return GroveModels.pillar(i % 3))
	for q in sim.nets:
		var n := land.net(_sky(q[1], q[0]), Basis().scaled(Vector3.ONE * GroveSim.NET_R), self, 14.0, 9.0, 1.5)
		n.visibility_range_end = 260.0
		_nets.append([n, 0.0])
	for i in 6:
		_loads.append(_node(null, Vector3.ZERO))
	for i in 12:
		_ants.append([_node(GroveModels.ant(), Vector3.ZERO), 0.0])
	for i in 8:
		_bugs.append([_node(GroveModels.beetle(), Vector3.ZERO), 0.0])
	for i in GroveMap.PADS.size():
		var q: Array = GroveMap.PADS[i]
		var leaf: bool = q[5] == "leaf"
		var n := _node(GroveModels.pad(q[2], i) if leaf else GroveModels.shroom(0, q[3], 0.45), GroveMap.pad(i) - Vector3(0, 0.0 if leaf else q[2], 0))
		n.rotation.y = i * 2.0 if not leaf else 0.0
		_pads.append([n, [0.0, 0.0]])
	for i in GroveMap.BELLS.size():
		var at := GroveMap.bell(i)
		_bells.append([_node(GroveModels.bell(false), at), _node(GroveModels.bell(true), at), null])
		live.add(_bells[i][0], {"ring": false})
		live.add(_bells[i][1], {"ring": false})
		for n in _bells[i].slice(0, 2):
			n.scale = Vector3.ONE * 1.25
		_hang(at + Vector3(0, 3.2, -1.7))
	for i in 2:
		var at := GroveMap.ground(GroveMap.SEESAWS[i], 0.6)
		_planks.append(_node(GroveModels.seesaw(), at))
		var a := _node(GroveModels.acorn(), at - Vector3(0, 0.62, 0))
		a.scale = Vector3(0.55, 0.42, 0.55)
		_ladies.append(_node(GroveModels.beetle(true), at))
	for i in 3:
		_nozzles.append(_node(GroveModels.drop(), Vector3.ZERO))
	for i in GroveMap.SPROUTS.size():
		var big: bool = GroveMap.SPROUTS[i][1] > 1
		var at := GroveMap.ground(GroveMap.SPROUTS[i][0])
		_sprouts.append([_node(GroveModels.sprout(false, big), at), _node(GroveModels.sprout(true, big), at), _node(GroveModels.saucer(big), at), 0.0])
		live.add(_sprouts[i][0], {"r": 2.3, "pair": big, "color": Color("9ae8ff")})
	for i in GroveMap.MOTHS.size():
		_moths.append(_moth(i))
	for i in 14:
		var n := _node(GroveModels.spot(), Vector3.ZERO)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_spots.append(n)
	_raft.mesh = GroveModels.raft()
	add_child(_raft)
	for q in GroveMap.LAMPS:
		var at := Vector3(q.x, GroveMap.WATER, q.y)
		var pad_ := _node(GroveModels.raft(), at - Vector3(0, 0.08, 0))
		pad_.scale = Vector3.ONE * 0.36
		_lamps.append([_node(GroveModels.lamp(false), at), _node(GroveModels.lamp(true), at), null])
		live.add(_lamps[-1][0], {"ring": false})
		live.add(_lamps[-1][1], {"ring": false})
	for i in 10:
		var n := _node(GroveModels.drop(), Vector3.ZERO)
		n.visible = false
		_falls.append(n)
	for i in 5:
		_striders.append(_node(_strider(), Vector3.ZERO))
	for i in 8:
		var d := _fly(FLIES[i])
		_shy.append(d)
	_make_queen()
	for i in 12:
		var n := _node(GroveModels.seed_fluff(), sim.center)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.scale = Vector3.ONE * 0.7
		_fluffs.append([n, i * 3.7])
	_effects()
	_setup_camera()
	refresh()
	still(self)

## Tallo fino del que cuelga una campanilla.
func _hang(top: Vector3) -> void:
	var k := MeshKit.new()
	var foot := GroveMap.ground(Vector2(top.x + 1.6, top.z - 3.4), -0.4)
	GroveModels._stalk(k, [foot, foot.lerp(top, 0.5) + Vector3(0.5, 1.5, -0.8), top + Vector3(0.2, 1.4, -0.9), top + Vector3(0, 0.1, 0.05)], 0.16, Color(0.46, 0.62, 0.28), 0.0, 8)
	_node(k.commit(GroveModels.toy()), Vector3.ZERO)

static func _cocoon() -> Mesh:
	return GroveModels._once("cocoon", func():
		var k := MeshKit.new()
		for i in 13:
			var y := 0.15 + 0.12 * i
			var r := 0.80 * sin(PI * clampf((y + 0.25) / 2.0, 0.0, 1.0)) + 0.10
			k.paint(SILK.darkened(0.10 * (i % 2)), 0.6, -0.8, 0.06)
			var tilt := Basis(Vector3(sin(i * 2.0), 0, cos(i * 2.0)), 0.22)
			var p := []
			for a in RaceProps.arc(Vector3.ZERO, Vector3.RIGHT, Vector3.BACK, r, 0, TAU, 22):
				p.append(tilt * a + Vector3(0, y, 0))
			k.tube(p, 0.10, 6)
		return k.commit(GroveModels.toy()))

static func _strider() -> Mesh:
	return GroveModels._once("strider", func():
		var k := MeshKit.new()
		k.paint(Color("5a4a40"), 0.3, 0.4).ball(Vector3(0, 0.7, 0), Vector3(0.22, 0.18, 0.95), 12, 8)
		GroveModels._eyes(k, Vector3(0.14, 0.82, 0.82), 0.12)
		for sg in [-1.0, 1.0]:
			for z in [0.5, -0.1, -0.5]:
				k.paint(Color("6a584a"), 0.4).tube([Vector3(sg * 0.15, 0.7, z), Vector3(sg * 0.9, 1.0, z * 2.2), Vector3(sg * 1.7, 0.02, z * 3.4)], [0.05, 0.04, 0.03], 5)
		return k.commit(GroveModels.toy()))

func _fly(c: Color) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var parts := GroveModels.dragonfly(c)
	var body := MeshInstance3D.new()
	body.mesh = parts[0]
	root.add_child(body)
	var wings := []
	for back in 2:
		for sg in [1.0, -1.0]:
			var w := MeshInstance3D.new()
			w.mesh = parts[1 + back]
			w.position = Vector3(sg * 0.35, 0.62, 0.55 - 0.95 * back)
			w.scale.x = sg
			w.rotation.y = -sg * (0.10 - 0.24 * back)
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(w)
			wings.append(w)
	return {"root": root, "body": body, "wings": wings}

func _mount(c: Color) -> Dictionary: return _fly(c)

func _beat(d: Dictionary, phase: float, amount: float, rest: float) -> void:
	for i in d.wings.size():
		d.wings[i].set_instance_shader_parameter("flap", Vector4(phase - (1.3 if i > 1 else 0.0), amount, rest, 0.0))

func _moth(i: int) -> Array:
	var root := Node3D.new()
	add_child(root)
	root.position = GroveMap.ground(GroveMap.MOTHS[i], 0.05)
	var parts := GroveModels.moth(i)
	var body := MeshInstance3D.new()
	body.mesh = parts[0]
	root.add_child(body)
	var wings := []
	for back in 2:
		for sg in [1.0, -1.0]:
			var w := MeshInstance3D.new()
			w.mesh = parts[1 + back]
			w.scale.x = sg
			w.position.y = 0.05 + 0.03 * (1 - back)
			root.add_child(w)
			wings.append(w)
	return [root, body, wings, null, 0.0]

func _setup_camera() -> void:
	super._setup_camera()
	camera.fov = 50.0
	camera.near = 0.2
	camera.far = 700.0
	_fill.light_color = Color("ffeacc")
	_fill.light_energy = 1.5
	_fill.omni_range = 46.0
	_fill.omni_attenuation = 0.35
	_fill.light_specular = 0.3
	_fill.light_volumetric_fog_energy = 0.0
	_fill.light_cull_mask = 2
	_fill.position = Vector3(-2.5, 2.2, 0.5)
	camera.add_child(_fill)

func set_quality(level: int) -> void:
	for b: MeshInstance3D in _plush:
		b.material_override = CineKit.fur(level)
		b.layers = 3
	for h in _bodies:
		for f: MeshInstance3D in _bodies[h].feet + [_bodies[h].arm]:
			f.material_override = CineKit.skin()
			f.layers = 3
		_layer(_bodies[h].dragon.root)
	for q in _ants + _bugs + _pups:
		_layer(q[0])
	for n in _shy:
		_layer(n.root)
	_layer(_queen.root)
	for n: MeshInstance3D in _queen.hairy:
		n.material_override = GroveModels.fur(level)
	for l in _legs:
		for n: MeshInstance3D in l.segs + [l.foot]:
			n.material_override = GroveModels.fur(level, 0.17)
			n.layers = 3
		l.ring.layers = 3
	for q in _pups:
		q[0].material_override = GroveModels.fur(level, 0.17)
	for m: ShaderMaterial in GroveModels.mats():
		if not land._mats.has(m):
			land._mats.append(m)

static func _layer(n: Node) -> void:
	if n is VisualInstance3D:
		n.layers = 3
	for c in n.get_children():
		_layer(c)

# ---------------------------------------------------------------- mirada y joystick

func _wanted_heading() -> float:
	match sim.step:
		S.WINGS, S.GUARDIAN, S.DONE: return -PI * 0.5
		S.POND: return -0.40
	return -0.6435  # hacia (0,80, -0,60)

func _way() -> Vector2:
	return Vector2.from_angle(_heading)

## El joystick sigue a la cámara: arriba es siempre hacia donde se mira.
func steer(stick: Vector2) -> Vector2:
	if sim.flying():
		return stick
	var f := _way()
	return Vector2(-f.y, f.x) * stick.x - f * stick.y

func refresh() -> void:
	for i in GroveMap.GATES.size():
		if sim.wall() > GroveMap.GATES[i] + 1.0:
			world.open_gate(i, sim.step_time > 1.0 or sim.time < 0.1)

func bloom_goal() -> float:
	var from: float = [26.0, 95.0, 183.0, 272.0, 352.0, 446.0, 5000.0, 1474.0, 1900.0][sim.step]
	var to: float = [90.0, 178.0, 266.0, 344.0, 440.0, 476.0, 5000.0, 1524.0, 1900.0][sim.step]
	return lerpf(from, to, clampf(float(sim.done_count()) / sim.goal(), 0.0, 1.0))

func place() -> String:
	if sim.flying():
		return "rain" if sim.dist > sim.fly_length * 0.62 else "ride"
	if sim.in_arena():
		return "free" if sim.won() else "arena"
	return "pond" if sim.step == S.POND else "grove"

# ---------------------------------------------------------------- cada cuadro

func draw(dt: float) -> void:
	now += dt
	live.before()
	_spark_mat.set_shader_parameter("now", now)
	_mark_mat.set_shader_parameter("now", now)
	for e in sim.events:
		_event(e)
	sim.events.clear()
	var ahead := _ahead()
	var want := bloom_goal()
	if sim.won():
		_end += dt
		world.bloom = 1524.0 + pow(_end, 2.0) * 9.0
	else:
		if absf(world.bloom - want) > 500.0:
			world.bloom = want
		world.bloom = lerpf(world.bloom, want, 1.0 - exp(-0.9 * dt)) if now > 0.2 else want
	world.mood(place(), 1.0 if now < 0.2 else 1.0 - exp(-1.1 * dt))
	world.update(dt, camera.position, reach if not sim.flying() and tour < 0.0 else 0.0)
	world.trample(sim.heroes)
	world.show_crystal(_end)
	for h in sim.heroes:
		if sim.flying():
			_draw_rider(h, dt, ahead)
		else:
			_draw_hero(h, dt, ahead)
		_draw_cocoon(h, dt)
	_used = 0
	_spin_stars()
	_draw_route(dt)
	_draw_shots()
	_draw_ants(dt)
	_draw_leaves(dt)
	_draw_dew(dt)
	_draw_moths(dt)
	_draw_pond(dt)
	_draw_shy(dt)
	_draw_queen(dt)
	for i in range(_used, _threads.size()):
		_threads[i].visible = false
	_ambient(dt)
	live.after(dt, sim.heroes)
	_move_camera(dt)

func _draw_hero(h: AdventureBase.Hero, dt: float, ahead: float) -> void:
	super._draw_hero(h, dt, ahead)
	var b: Dictionary = _bodies[h]
	if h.carry == "load":  # empuja con todo el cuerpo
		b.body.rotation.x += 0.28
		b.arm.rotation.x = 1.3
	if sim.step == S.POND and sim.aboard(h):
		b.root.position.y += (Vector2(h.p.x, h.p.z) - sim.boat).dot(_tilt[0]) * -0.16

func _draw_cocoon(h: AdventureBase.Hero, dt: float) -> void:
	var n: MeshInstance3D = _cocoons[h]
	n.visible = sim.tied.has(h)
	if n.visible:
		n.position = _bodies[h].root.position
		n.rotation.z = 0.09 * sin(now * 17.0)
		n.scale = n.scale.lerp(Vector3.ONE * (0.75 + 0.05 * sim.tied[h]), 1.0 - exp(-12.0 * dt))

func _draw_rider(h: AdventureBase.Hero, dt: float, ahead: float) -> void:
	var b: Dictionary = _bodies[h]
	var d: Node3D = b.dragon.root
	d.visible = h.safe <= 0.0 or fmod(now * 12.0 + h.id * 0.37, 1.0) < 0.75
	d.position = _sky(h.f + h.fv * ahead, _sim.dist + AdventureBase.FLY_SPEED * ahead)
	var roll := TAU * smoothstep(0.7, 0.0, h.roll) if h.roll > 0.0 else 0.0
	var tilt: Vector2 = spring(b.tilt, Vector2(-h.fv.y * 0.040, h.fv.x * 0.060), 80.0, 9.0, dt)
	d.rotation = Vector3(tilt.x, PI - h.fv.x * 0.014, tilt.y + roll * (1.0 if h.fv.x >= 0 else -1.0))
	b.beat += dt * 34.0
	_beat(b.dragon, b.beat, 0.34, 0.10 + tilt.x * 0.3)
	d.position.y += 0.10 * sin(now * 5.1 + h.id * 2.0)
	var root: Node3D = b.root
	root.visible = d.visible
	root.transform = d.transform * Transform3D(Basis(), Vector3(0, 0.95, 0.05)).scaled_local(Vector3.ONE * 1.25)
	b.body.position = Vector3(0, 0.03 * sin(now * 7.0 + h.id), 0)
	b.body.rotation = Vector3(0.22 - tilt.x * 0.3, 0, -tilt.y * 0.5)
	b.body.scale = Vector3.ONE
	spring(b.hang, Vector3(h.fv.x * 0.030, -h.fv.y * 0.030, -0.18), 40.0, 6.0, dt)
	_pose(b, h, clampf(-h.fv.x * 0.05, -0.5, 0.5), tilt.x * 0.3, 0.6, 0.0)
	for i in 2:
		b.feet[i].position = Vector3((i * 2 - 1) * 0.46, -0.10, 0.1)
	for q in ["leaf", "fruit", "flame", "bubble"]:
		b[q].visible = false
	if _rng.randf() < dt * 40.0:
		spark(d.transform * Vector3(_rng.randf_range(-4, 4), 0.4, -1.5), Vector3.ZERO, 0.10, 0.6, h.color.lightened(0.3), 0.0, 1.0)

func _draw_route(dt: float) -> void:
	super._draw_route(dt)
	for i in _storms.size():
		if _storms[i].visible:
			_storms[i].rotation = Vector3(0.1 * sin(now * 3.0 + i), 0.25 * sin(now * 1.3 + i), 0.14 * sin(now * 19.0 + i))
			_storms[i].scale = Vector3.ONE * 1.7
	for i in _nets.size():
		var q: Array = sim.nets[i]
		var n: MeshInstance3D = _nets[i][0]
		if q[2]:
			_nets[i][1] = minf(1.2, _nets[i][1] + dt * 2.6)
		n.visible = sim.flying() and _nets[i][1] < 1.2 and q[0] > sim.dist - 12.0
		n.set_instance_shader_parameter("web", Vector4(_nets[i][1], 0.5, 1, i))
	if place() == "rain" and sim.flying():
		for i in 6:
			if _rng.randf() < dt * 60.0:
				spark(_sky(Vector2(_rng.randf_range(-26, 26), 18), sim.dist + _rng.randf_range(6, 60)), Vector3(-3, -46, 0), 0.16, 0.7, Color(0.75, 0.9, 1.0, 0.8), 0.0, 0.0)

## Bajo la lluvia, una gota es más grande que quien vuela.
func _bolt(i: int, x: float, d: float, dt: float) -> void:
	while _bolts.size() <= i:
		_bolts.append(_node(GroveModels.drop(), Vector3.ZERO))
	var n: Node3D = _bolts[i]
	n.visible = true
	var t := fmod(now * 1.9 + i * 0.37, 1.0)
	n.position = _sky(Vector2(x, 17.0 - 36.0 * t), d)
	n.scale = Vector3(1.5, 2.7, 1.5)
	for q in 2:
		if _rng.randf() < dt * 60.0:
			spark(_sky(Vector2(x + _rng.randf_range(-0.9, 0.9), _rng.randf_range(-12, 14)), d), Vector3(0, -30, 0), 0.30, 0.35, Color("c8f0ff"), 0.0, 0.0)

# ---------------------------------------------------------------- hilos

static var _thread_mesh: Mesh

## Un hilo de seda de `a` hasta `b`.
func _thread(a: Vector3, b: Vector3, r: float, dark := 0.0) -> void:
	if a.distance_to(b) < 0.05:
		return
	if _thread_mesh == null:
		var m := CylinderMesh.new()
		m.top_radius = 1.0
		m.bottom_radius = 1.0
		m.height = 1.0
		m.radial_segments = 6
		m.rings = 0
		_thread_mesh = m
	if _used >= _threads.size():
		var fresh := _node(_thread_mesh, Vector3.ZERO)
		fresh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_threads.append(fresh)
	var n: MeshInstance3D = _threads[_used]
	_used += 1
	n.visible = true
	n.material_override = _silk_mat(dark > 0.5)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP).normalized()
	n.transform = Transform3D(Basis(x * r, b - a, x.cross(y) * r), (a + b) * 0.5)

static func _silk_mat(dark: bool) -> StandardMaterial3D:
	return RaceLook._once("grove_silk%s" % dark, func():
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("5a4a90") if dark else SILK
		m.roughness = 0.25
		m.metallic = 0.3
		m.emission_enabled = true
		m.emission = Color("7a5ae0") if dark else SILK
		m.emission_energy_multiplier = 0.55
		return m)

# ---------------------------------------------------------------- 1 · hormigas

func _face(n: Node3D, way: Vector2, speed: float, dt: float) -> void:
	if way.length() > 0.15:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(way.x, way.y), 1.0 - exp(-speed * dt))

func _draw_ants(dt: float) -> void:
	var on := sim.step == S.ANTS
	var show_ := sim.step <= S.LEAVES and not sim.flying()
	for i in _loads.size():
		var n: MeshInstance3D = _loads[i]
		n.visible = on and i < sim.loads.size() and not sim.loads[i].done
		if not n.visible:
			continue
		var l: GroveSim.Load = sim.loads[i]
		n.mesh = GroveModels.cargo(l.kind)
		var up := 0.55 if l.ants <= 0 and not l.crew.is_empty() else 0.0
		var bob := 0.07 * sin(now * 11.0) * clampf(l.v.length() / 3.0, 0.0, 1.0)
		var at := GroveMap.ground(l.p, up + bob + (0.95 if l.kind == "acorn" else 0.0))
		n.position = n.position.lerp(at, 1.0 - exp(-16.0 * dt)) if n.position.distance_to(at) < 5.0 else at
		n.rotation = Vector3(0.05 * sin(now * 7.0 + i) * bob * 10.0 + (PI * 0.5 - 0.2 if l.kind == "acorn" else 0.0), i * 1.7, 0.04 * sin(now * 9.0) * clampf(l.v.length(), 0.0, 1.0))
		n.scale = Vector3.ONE * (1.35 if l.kind == "acorn" else 1.0)
		if l.need > 1 and _rng.randf() < dt * 9.0:
			var a := _rng.randf() * TAU
			spark(GroveMap.ground(l.p + Vector2.from_angle(a) * (l.r + 0.7), 0.2), Vector3(0, 1.6, 0), 0.17, 1.0, Color("b878ff"), 0.0, 0.5)
		elif _rng.randf() < dt * 3.0:
			spark(at + Vector3(_rng.randf_range(-1, 1), 2.0, _rng.randf_range(-1, 1)), Vector3(0, 1.0, 0), 0.13, 0.9, Color("ffe6a0"), 0.0, 0.5)
	for i in _ants.size():
		var n: MeshInstance3D = _ants[i][0]
		n.visible = show_ and i < sim.ants.size()
		if not n.visible:
			continue
		var a: GroveSim.Ant = sim.ants[i]
		var way := a.v
		var held: bool = a.awake and not sim.loads[a.of].done
		if held and a.v.length() < 1.2:
			way = sim.loads[a.of].p - a.p
		_ants[i][1] += dt * maxf(a.v.length(), 0.0) * 2.6
		n.position = GroveMap.ground(a.p)
		n.scale = Vector3.ONE * 0.86
		_face(n, way if a.awake else Vector2(sin(i * 2.0), cos(i * 2.0)), 9.0, dt)
		var sleep := 0.0 if a.awake else 0.30 + 0.05 * sin(now * 1.8 + i)
		n.set_instance_shader_parameter("gait", Vector4(_ants[i][1], clampf(a.v.length() / 3.0, 0.0, 1.0), sleep, 0.0 if a.awake else 0.10 + 0.10 * sin(now * 3.0)))
		if not a.awake and _rng.randf() < dt * 1.6:
			spark(n.position + Vector3(0.3, 1.5, 0), Vector3(0.4, 0.9, 0), 0.20, 1.6, Color("bcd8ff"), 0.0, 0.3)
	for i in _bugs.size():
		var n: MeshInstance3D = _bugs[i][0]
		n.visible = on and i < sim.bugs.size()
		if not n.visible:
			continue
		var b: GroveSim.Bug = sim.bugs[i]
		_bugs[i][1] += dt * (b.v.length() * 2.2 + (16.0 if b.away > 0.0 else 0.0))
		n.position = GroveMap.ground(b.p, 1.5 if b.away > 0.0 else 0.0)
		n.scale = Vector3.ONE * 1.15
		_face(n, b.v, 6.0, dt)
		n.rotation.z = lerp_angle(n.rotation.z, PI + 0.18 * sin(now * 8.0) if b.away > 0.0 else 0.0, 1.0 - exp(-9.0 * dt))
		n.set_instance_shader_parameter("gait", Vector4(_bugs[i][1], 1.0 if b.away > 0.0 else clampf(b.v.length() / 3.0, 0.0, 1.0), 0, 0))

# ---------------------------------------------------------------- 2 · trampolines

func _draw_leaves(dt: float) -> void:
	var near := sim.step >= S.ANTS and sim.step <= S.DEW
	for i in _pads.size():
		var n: MeshInstance3D = _pads[i][0]
		n.visible = near
		if not near:
			continue
		var dip: float = clampf(spring(_pads[i][1], 0.0, 190.0, 7.0, dt), -0.6, 0.6)
		if GroveMap.PADS[i][5] == "leaf":
			n.position = GroveMap.pad(i) + Vector3(0, dip * 1.1 + 0.05 * sin(now * 1.3 + i), 0)
			n.rotation = Vector3(0.05 * sin(now * 0.9 + i), 0, 0.05 * sin(now * 1.1 + i * 2.0) + dip * 0.12)
		else:
			n.scale = Vector3(1.0 - dip * 0.35, 1.0 + dip * 0.8, 1.0 - dip * 0.35)
	for i in _bells.size():
		var open: bool = sim.step > S.LEAVES or (sim.step == S.LEAVES and sim.got.has(i))
		var q: Array = _bells[i]
		q[0].visible = near and not open
		q[1].visible = near and open
		live.show(q[0], sim.step == S.LEAVES and not open)
		if open and sim.step == S.LEAVES:
			live.done(q[1])
		for j in 2:
			if not open and sim.step == S.LEAVES:
				q[j].position = sim.bell_at(i)
			q[j].rotation = Vector3(0.10 * sin(now * 1.4 + i), 0.0, 0.12 * sin(now * 1.1 + i * 2.0))
		if open and q[2] == null:
			q[2] = world._glow(GroveMap.bell(i) + Vector3(0, -1.0, 0.5), Color("b9a8ff"), 2.5, 9.0)
		elif not open and near and sim.step == S.LEAVES and _rng.randf() < dt * 5.0:
			spark(GroveMap.bell(i) + _jit(0.7), Vector3(0, -0.6, 0), 0.15, 1.2, Color("c8c0ff"), 0.0, 0.4)
	for i in 2:
		_planks[i].visible = near
		var tip: float = sim.tip[i]
		_planks[i].rotation.z = 0.17 * tip
		var l: MeshInstance3D = _ladies[i]
		l.visible = near
		if not near:
			continue
		var home := GroveMap.ground(GroveMap.SEESAWS[i] + Vector2(0.5, -4.4))
		l.scale = Vector3.ONE * 0.85
		var fly := 0.0
		if sim.step == S.LEAVES and sim.lady[i][1] >= 0.0:
			var t: float = 1.0 - sim.lady[i][1] / 0.8
			var to := GroveMap.ground(sim.tip_at(i, sim.lady[i][0]), 0.6)
			l.position = home.lerp(to, t) + Vector3(0, sin(t * PI) * 5.0, 0)
			_face(l, Vector2(to.x - home.x, to.z - home.z), 12.0, dt)
			fly = 1.0
		else:
			l.position = l.position.lerp(home, 1.0 - exp(-3.0 * dt)) if now > 0.2 else home
			_face(l, Vector2(-0.4, 1.0), 4.0, dt)
		l.set_instance_shader_parameter("gait", Vector4(now * 24.0, fly, 0.03 + 0.03 * sin(now * 2.0), 0))

# ---------------------------------------------------------------- 3 · rocío

func _draw_dew(dt: float) -> void:
	var on := sim.step == S.DEW
	var near := sim.step >= S.LEAVES and sim.step <= S.WINGS
	for i in 3:
		var n: MeshInstance3D = _nozzles[i]
		n.visible = near
		var t := clampf(1.0 - sim._drip / 2.2, 0.0, 1.0) if on and sim._ids % 3 == i and sim.drops.size() < 4 + sim.heroes.size() / 2 else 0.25
		var s := 0.25 + 0.95 * t * t
		n.position = GroveMap.ground(GroveMap.SPRINGS[i], 6.0 - s * 0.9)
		n.scale = Vector3(s, s * (1.1 + 0.25 * t), s)
		n.set_instance_shader_parameter("jelly", Vector4(0, 0, 0, 0.35 * t))
	for id in _drops:
		_drops[id][4] = false
	if on:
		for d: GroveSim.Drop in sim.drops:
			if not _drops.has(d.id):
				_drops[d.id] = [_node(GroveModels.drop(), GroveMap.ground(d.p, 5.0)), [Vector3.ZERO, Vector3.ZERO], 1.0, d.r(), true, Vector2.ZERO]
				_drops[d.id][0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var q: Array = _drops[d.id]
			q[4] = true
			var push: Vector2 = (d.v - q[5]) / maxf(dt, 0.004)
			q[5] = q[5].lerp(d.v, 1.0 - exp(-14.0 * dt))
			var lag: Vector3 = spring(q[1], Vector3(-d.v.x * 0.035 - push.x * 0.004, 0, -d.v.y * 0.035 - push.y * 0.004).limit_length(0.5), 90.0, 5.0, dt)
			q[2] = maxf(0.0, q[2] - dt * 1.3)
			q[3] = lerpf(q[3], d.r() * (1.0 - 0.18 * clampf(d.dry / 1.6, 0.0, 1.0)), 1.0 - exp(-8.0 * dt))
			var n: MeshInstance3D = q[0]
			var to := GroveMap.ground(d.p, q[3] * 0.72)
			n.position.x = to.x
			n.position.z = to.z
			n.position.y = maxf(to.y, n.position.y - dt * 14.0) if n.position.y > to.y + 0.3 else to.y
			n.scale = Vector3.ONE * q[3] * (1.0 - 0.25 * smoothstep(19.0, 22.0, d.idle))
			n.set_instance_shader_parameter("jelly", Vector4(lag.x, 0, lag.z, 0.12 + 0.8 * q[2] + 0.05 * d.v.length() * 0.2))
			if d.v.length() > 2.0 and _rng.randf() < dt * 10.0:
				spark(GroveMap.ground(d.p, 0.1) - Vector3(d.v.x, 0, d.v.y).normalized() * q[3] * 0.7, Vector3(0, 0.6, 0), 0.10, 0.7, Color("bff0ff"), 1.0, 1.0)
	for id in _drops.keys():
		if not _drops[id][4]:
			_drops[id][0].queue_free()
			_drops.erase(id)
	for i in _sprouts.size():
		var q: Array = _sprouts[i]
		var used := i < 5 or sim.heroes.size() >= 5
		var alive: bool = sim.step > S.DEW or (on and sim.got.has(i))
		q[3] = move_toward(q[3], 1.0 if alive else 0.0, dt * 0.8)
		q[0].visible = near and used and q[3] < 0.3
		q[1].visible = near and used and q[3] > 0.0
		q[2].visible = near and used and not alive
		live.show(q[0], on and used and not alive)
		if alive and on:
			live.done(q[0])
		var grow: float = q[3] * (1.0 + 0.35 * sin(q[3] * PI))
		q[1].scale = Vector3.ONE * maxf(0.01, grow)
		q[1].rotation = Vector3(0.03 * sin(now * 1.1 + i), i * 1.3, 0.03 * sin(now * 1.4 + i))
		if on and used and not alive and _rng.randf() < dt * 4.0:
			var c := Color("b888ff") if GroveMap.SPROUTS[i][1] > 1 else Color("9ae8ff")
			spark(q[0].position + Vector3(_rng.randf_range(-1.6, 1.6), 0.3, _rng.randf_range(-1.6, 1.6)), Vector3(0, 1.8, 0), 0.16, 1.1, c, 0.0, 0.4)

# ---------------------------------------------------------------- 4 · mariposas

func _draw_moths(dt: float) -> void:
	var near := sim.step >= S.DEW and sim.step <= S.POND
	var on := sim.step == S.WINGS
	for i in _moths.size():
		var q: Array = _moths[i]
		var solved: bool = sim.step > S.WINGS or (on and i < sim.moth)
		if solved:
			q[4] += dt
		var t: float = q[4]
		q[0].visible = near and t < 9.0
		if not q[0].visible:
			continue
		var home := GroveMap.ground(GroveMap.MOTHS[i], 0.05)
		var up := maxf(0.0, t - 0.7)
		q[0].position = home + Vector3(up * 1.5 + sin(up * 1.7) * 2.0, up * up * 1.5 + up * 1.8 + 0.8 * sin(up * 9.0) * smoothstep(0.0, 1.0, up), -up * 2.6)
		q[0].rotation = Vector3(0.35 * smoothstep(0.0, 1.5, up), 0.2 * sin(up * 1.3), 0.15 * sin(up * 2.0))
		var amp := 0.95 * smoothstep(0.0, 0.8, t)
		var glow := (0.12 + 0.10 * sin(now * 2.0)) if on and i == sim.moth else (0.25 * exp(-t) if solved else 0.0)
		for j in 4:
			q[2][j].set_instance_shader_parameter("flap", Vector4(t * 9.0 - (0.5 if j > 1 else 0.0), amp, 0.02 + 0.015 * sin(now * 1.3 + j) + 0.25 * smoothstep(0.0, 0.6, t), glow))
		if solved and _rng.randf() < dt * 40.0:
			spark(q[0].position + Vector3(_rng.randf_range(-7, 7), 0.3, _rng.randf_range(-4, 4)), Vector3(0, -1.2, 0), 0.16, 1.4, [Color("ffd070"), Color("90c8ff"), Color("ffa8f0")][i], 0.0, 0.5)
	var used := 0
	if on and sim.moth < _moths.size():
		var fresh := smoothstep(1.2, 0.2, sim.moth_rest)
		for j in sim.have.size():
			for side in [-1, 1]:
				var model: bool = side == sim.painted[j]
				var n: MeshInstance3D = _spots[used]
				used += 1
				n.visible = true
				var p := GroveMap.spot(sim.moth, j, side)
				n.position = GroveMap.ground(p, 0.20)
				var c: int = sim.want[j] if model else sim.have[j]
				var seen := fresh
				if model and not sim.shown():
					c = -1
				var pulse := 0.0 if model else 0.10 + 0.10 * sin(now * 3.0 + j)
				if sim._pair.has(j) and not model and sim.time - sim._pair[j][1] < AdventureBase.PAIR_TIME:
					pulse = 1.2
				n.set_instance_shader_parameter("look", Vector4(c, seen, 1.0 if sim.both[j] and not model else 0.0, pulse))
				if model and sim.moth == 2 and sim.shown() and _rng.randf() < dt * 7.0:  # luciérnagas
					spark(n.position + Vector3(_rng.randf_range(-1.2, 1.2), 0.3, _rng.randf_range(-1.2, 1.2)), Vector3(0, 0.8, 0), 0.20, 0.8, Color("e6ff8a"), 0.0, 0.5)
				if not model and sim.moth_t > AdventureBase.THINK_TIME and sim.have[j] != sim.want[j] and _rng.randf() < dt * 14.0:
					spark(n.position + _jit(0.8), Vector3(0, 2.4, 0), 0.18, 0.8, TONES[sim.want[j]])
	for i in range(used, _spots.size()):
		_spots[i].visible = false

# ---------------------------------------------------------------- 5 · el charco

func _draw_pond(dt: float) -> void:
	var near := sim.step >= S.WINGS and sim.step <= S.WAIT
	var on := sim.step == S.POND
	_raft.visible = near
	var lean: Vector2 = spring(_tilt, sim.lean * (1.0 + 1.3 * clampf(sim.tilt_t, 0.0, 1.0)) if on else Vector2.ZERO, 30.0, 4.0, dt)
	_raft.position = Vector3(sim.boat.x, GroveMap.WATER + 0.10 + 0.05 * sin(now * 1.7), sim.boat.y)
	_raft.rotation = Vector3(lean.y * 0.16 + 0.015 * sin(now * 1.3), _raft.rotation.y + dt * sim.boat_v.x * 0.01, -lean.x * 0.16 + 0.015 * sin(now * 1.9))
	if on and sim.boat_v.length() > 1.0 and _rng.randf() < dt * 3.0:
		land.ripple(sim.boat - sim.boat_v.normalized() * 4.0, 0.35)
	for i in _lamps.size():
		var lit: bool = sim.step > S.POND or (on and sim.got.has(i))
		var q: Array = _lamps[i]
		q[0].visible = near and not lit
		q[1].visible = near and lit
		live.show(q[0], on and not lit)
		if lit and on:
			live.done(q[1])
		for j in 2:
			q[j].position.y = GroveMap.WATER + 0.06 * sin(now * 1.5 + i)
			q[j].rotation = Vector3(0.05 * sin(now * 1.2 + i), i * 1.1, 0.05 * sin(now * 1.6 + i))
		if lit and q[2] == null:
			q[2] = world._glow(q[0].position + Vector3(0, 1.8, 0), Color("ffb8d8"), 1.4, 10.0)
		elif on and not lit and _rng.randf() < dt * 6.0:
			spark(q[0].position + Vector3(_rng.randf_range(-1, 1), 0.8, _rng.randf_range(-1, 1)), Vector3(0, 1.8, 0), 0.16, 1.2, Color("ffc8e6"), 0.0, 0.4)
	for i in _striders.size():
		var n: Node3D = _striders[i]
		n.visible = near
		var a := now * 0.11 + i * 1.3
		var hop := floorf(now * 0.8 + i * 0.3) + smoothstep(0.0, 0.35, fmod(now * 0.8 + i * 0.3, 1.0))  # avanza a tirones
		var b := hop * 0.16 + i * 1.25
		var p := Vector2(391.0 + 26.0 * cos(b), -4.0 + 15.0 * sin(b * 1.7))
		n.position = n.position.lerp(Vector3(p.x, GroveMap.WATER, p.y), 1.0 - exp(-6.0 * dt)) if now > 0.2 else Vector3(p.x, GroveMap.WATER, p.y)
		n.rotation.y = a * 6.0
	for i in _falls.size():
		_falls[i].visible = false
	if on:
		for i in mini(sim.ripples.size(), 5):
			var t: float = sim.ripples[i][1]
			_falls[i].visible = t < 0.75
			_falls[i].position = Vector3(sim.ripples[i][0].x, GroveMap.WATER + 34.0 * t, sim.ripples[i][0].y)
			_falls[i].scale = Vector3(0.9, 1.25, 0.9)

# ---------------------------------------------------------------- 6 · libélulas tímidas

func _draw_shy(dt: float) -> void:
	var on := sim.step == S.WAIT or sim.step == S.POND
	var t := clampf(maxf(sim.still / 2.2, sim.wait / 13.0), 0.0, 1.0) if sim.step == S.WAIT else 0.0
	for i in _shy.size():
		var d: Dictionary = _shy[i]
		d.root.visible = on and sim.center.x > 385.0
		if not d.root.visible:
			continue
		var a := TAU * i / 8.0 + 0.2
		var far := GroveMap.LANDING + Vector2.from_angle(a + 0.25 * sin(now * 0.4 + i)) * (17.0 + 3.0 * sin(i * 2.0))
		var close := GroveMap.LANDING + Vector2.from_angle(a) * 7.4
		var p := far.lerp(close, smoothstep(0.0, 1.0, t))
		var y := lerpf(8.0 + 2.5 * sin(now * 0.9 + i * 1.7), 1.7, smoothstep(0.1, 1.0, t))
		var to := GroveMap.ground(p, y) + Vector3(0.5 * sin(now * 1.7 + i), 0.3 * sin(now * 2.3 + i), 0)
		d.root.position = d.root.position.lerp(to, 1.0 - exp(-2.6 * dt)) if now > 0.2 else to
		var look := GroveMap.LANDING - p
		d.root.rotation = Vector3(0.08 * sin(now * 1.9 + i), atan2(look.x, look.y), 0.08 * sin(now * 1.5 + i))
		d.root.scale = Vector3.ONE * 0.8
		_beat(d, now * 38.0 + i, 0.34 * (1.0 - 0.6 * t), 0.10)

# ---------------------------------------------------------------- 8 · la reina

func _make_queen() -> void:
	var root := Node3D.new()
	add_child(root)
	var parts := GroveModels.queen()
	var out := []
	for m in parts + [GroveModels.queen_gems()]:
		var n := MeshInstance3D.new()
		n.mesh = m
		root.add_child(n)
		out.append(n)
	out[3].reparent(out[0], false)
	out[2].reparent(out[1], false)
	out[0].position = Vector3(0, 1.3, -4.6)
	_queen = {"root": root, "belly": out[0], "head": out[1], "hairy": [out[0], out[1]], "look": [Vector2.ZERO, Vector2.ZERO]}
	for i in 8:
		var sg := -1.0 if i < 4 else 1.0
		var k := i % 4
		var segs := []
		for j in 3:
			segs.append(_node(GroveModels.limb(j), Vector3.ZERO))
		_legs.append({"segs": segs, "ring": _node(GroveModels.bangle(false), Vector3.ZERO), "foot": _node(GroveModels.bangle(true), Vector3.ZERO), "hip": Vector3(sg * 1.5, -0.5, 1.0 - 0.75 * k), "home": Vector3(sg * [5.0, 7.2, 7.4, 5.8][k], 0, [5.2, 2.0, -2.4, -6.4][k]), "at": Vector3.ZERO, "from": Vector3.ZERO, "t": 1.0, "side": sg, "k": k})
	for i in 6:
		_knots.append([_node(GroveModels.knot(false), Vector3.ZERO), _node(GroveModels.knot(true), Vector3.ZERO), 0.0])
	for i in 7:
		var n := land.net(Vector3.ZERO, Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3.ONE * 2.8), self, 16.0, 9.0, 2.0)
		_webs.append([n, [0.0, 0.0]])
	for i in 5:
		var p := GroveModels.pompom()
		var n := _node(p[0], Vector3.ZERO)
		var e := MeshInstance3D.new()
		e.mesh = p[1]
		n.add_child(e)
		_pups.append([n, 0.0, e])

func _leg_bone(n: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var y := b - a
	var up := y.normalized()
	var x := up.cross(Vector3.BACK if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	n.transform = Transform3D(Basis(x, y, x.cross(up)), a)

func _draw_queen(dt: float) -> void:
	var on := sim.in_arena()
	_queen.root.visible = on
	for l in _legs:
		for n in l.segs + [l.ring, l.foot]:
			n.visible = on
	for q in _knots:
		q[0].visible = false
		q[1].visible = false
	for q in _webs + _pups:
		q[0].visible = false
	if not on:
		return
	var won := sim.won()
	var c := Vector3(sim.queen_at().x, 0, sim.queen_at().y)
	var joy := smoothstep(0.0, 2.5, _end) if won else 0.0
	var free := sim.boss_mode == "free"
	var rise := smoothstep(0.0, 3.0, sim.boss_t) if sim.boss_mode == "wake" else 1.0
	_pull = lerpf(_pull, 1.0 if not sim.slams.is_empty() or free else 0.0, 1.0 - exp(-5.0 * dt))
	var root: Node3D = _queen.root
	var tall := lerpf(2.6, 5.0, rise) + 0.18 * sin(now * 1.5) + 0.7 * joy * absf(sin(now * 3.2)) - (0.5 * sin(sim.boss_t * 9.0) * exp(-sim.boss_t) if free else 0.0)
	root.position = c + Vector3(0.12 * sin(now * 0.9), tall, 0)
	root.rotation = Vector3(0.10 - 0.16 * _pull, 0.10 * sin(now * 0.6), 0.04 * sin(now * 1.1) + 0.06 * joy * sin(now * 6.4))
	var belly: Node3D = _queen.belly
	belly.position = Vector3(0, 1.4 + 0.14 * sin(now * 1.5 - 0.8), -4.7)
	belly.rotation = Vector3(-0.16 + 0.05 * sin(now * 1.5 - 0.6), 0.09 * sin(now * 0.8 - 0.7), 0.05 * sin(now * 1.0))
	belly.scale = Vector3.ONE * (1.0 + 0.018 * sin(now * 1.5))
	var mid := _crowd()[0] as Vector3
	var look := Vector2(clampf((mid.x - c.x) * 0.035, -0.5, 0.5), clampf(0.30 - (mid.y - 1.0) * 0.05, -0.35, 0.32)) if rise > 0.7 else Vector2(0, 0.42)
	var eye: Vector2 = spring(_queen.look, look, 18.0, 7.0, dt)
	_queen.head.rotation = Vector3(eye.y + 0.03 * sin(now * 1.7), eye.x, 0.07 * sin(now * 0.7) + 0.12 * joy * sin(now * 3.2))
	for i in _legs.size():
		_draw_leg(_legs[i], root, i, joy, dt)
	# nudos y sus hilos
	var hub := root.position + Vector3(0, 1.8, -1.0)
	for i in mini(sim.knots.size(), _knots.size()):
		var q: Array = sim.knots[i]
		var n: Node3D = _knots[i][1 if q[2] else 0]
		_knots[i][2] = move_toward(_knots[i][2], 0.0 if q[1] or won else 1.0, dt * 2.5)
		var size: float = _knots[i][2]
		n.visible = size > 0.02
		if not n.visible:
			continue
		var at := sim.knot_at(i) + Vector3(0.25 * sin(now * 1.1 + i), 0.2 * sin(now * 1.6 + i * 2.0), 0)
		n.position = at
		var hot: bool = q[2] and sim.time - q[4] < GroveSim.TWICE
		n.rotation = Vector3(now * 0.4 + i, now * 0.6, 0) * (3.0 if hot else 1.0)
		n.scale = Vector3.ONE * size * (1.15 + 0.06 * sin(now * 4.0 + i) + (0.15 * sin(now * 16.0) if hot else 0.0))
		_thread(at, hub + Vector3(0.7 * (i - 1.5), 0, 0), 0.055 * size, 1.0)
		_thread(at, at + Vector3((at.x - c.x) * 0.9, 20, -12), 0.045 * size, 1.0)
		_thread(at, Vector3(at.x + (at.x - c.x) * 0.8, 0, at.z - 6.0), 0.035 * size, 1.0)
		if _rng.randf() < dt * 7.0:
			spark(at + _jit(1.0), Vector3(0, -0.8, 0), 0.20, 0.9, Color("c080ff") if q[2] else Color("80a8ff"), 0.0, 0.5)
	for i in mini(sim.webs.size(), _webs.size()):
		var q: Array = sim.webs[i]
		var n: MeshInstance3D = _webs[i][0]
		n.visible = true
		var fresh := smoothstep(GroveSim.WEB_LIFE, GroveSim.WEB_LIFE - 0.6, q[1])
		var dip: float = spring(_webs[i][1], 0.0, 160.0, 6.0, dt)
		n.position = Vector3(q[0].x, GroveSim.WEB_Y - 0.05, q[0].y)
		n.scale = Vector3.ONE * 2.8 * fresh
		var fade := smoothstep(0.0, 1.0, q[1]) * (1.0 if q[1] > 3.0 or fmod(now * 6.0, 1.0) < 0.6 else 0.45)
		n.set_instance_shader_parameter("web", Vector4(0, clampf(0.12 - dip, -0.5, 0.65), fade, i))
		for j in 5:
			var a := TAU * j / 5.0 + i
			var rim := Vector3(q[0].x + cos(a) * 2.75 * fresh, GroveSim.WEB_Y, q[0].y + sin(a) * 2.75 * fresh)
			_thread(rim, Vector3(rim.x + cos(a) * 0.7, 0.0, rim.z + sin(a) * 0.7), 0.035 * fade)
	for i in _falls.size():
		_falls[i].visible = i < sim.slams.size() and sim.slams[i][1] < 0.8
		if _falls[i].visible:
			_falls[i].position = Vector3(sim.slams[i][0].x, 0.8 + 30.0 * sim.slams[i][1], sim.slams[i][0].y)
			_falls[i].scale = Vector3(1.2, 1.6, 1.2)
	for q in sim.silks:
		var t := 1.0 - clampf(q[1] / 0.7, 0.0, 1.0)
		if t > 0.0:
			var from := root.position + Vector3(0, -0.6, 3.0)
			var to := Vector3(q[0].x, 0.4, q[0].y)
			var p := from.lerp(to, t) + Vector3(0, sin(t * PI) * 3.0, 0)
			_thread(from, p, 0.05)
			for k in 2:
				spark(p + _jit(0.2), Vector3.ZERO, 0.4, 0.25, SILK)
	for i in mini(sim.bugs.size(), _pups.size()):
		var b: GroveSim.Bug = sim.bugs[i]
		var n: Node3D = _pups[i][0]
		n.visible = true
		_pups[i][1] += dt * (b.v.length() * 3.0 + (18.0 if b.away > 0.0 else 0.0))
		n.position = GroveMap.ground(b.p, (0.9 if b.away > 0.0 else 0.0) + 0.25 * absf(sin(_pups[i][1] * 0.5)))
		_face(n, b.v, 8.0, dt)
		n.rotation.z = lerp_angle(n.rotation.z, PI if b.away > 0.0 else 0.0, 1.0 - exp(-9.0 * dt))
		_pups[i][2].set_instance_shader_parameter("gait", Vector4(_pups[i][1], 1.0, 0, 0))
	if won and _rng.randf() < dt * 50.0:
		spark(root.position + _jit(5.0), Vector3(0, 1.6, 0), 0.26, 1.4, [Color("ffe08a"), Color("ffb8e8"), Color("a8f0ff")][_rng.randi() % 3], 0.0, 0.4)

## Cada pata pisa firme y sólo se levanta cuando el cuerpo se alejó: nunca patina.
func _draw_leg(l: Dictionary, root: Node3D, i: int, joy: float, dt: float) -> void:
	var home: Vector3 = Vector3(root.position.x, 0, root.position.z) + l.home
	home.y = 0.1
	if l.at.distance_to(home) > 25.0:
		l.at = home
		l.from = home
	if l.t >= 1.0 and l.at.distance_to(home) > 1.1 + 0.35 * (i % 3):
		l.from = l.at
		l.t = 0.0
	var foot: Vector3 = l.at
	if l.t < 1.0:
		l.t = minf(1.0, l.t + dt * 3.2)
		var s := smoothstep(0.0, 1.0, l.t)
		foot = l.from.lerp(home, s) + Vector3(0, sin(s * PI) * 1.2, 0)
		if l.t >= 1.0:
			l.at = home
	var play := maxf(_pull * 0.8, joy) if l.k == 0 else 0.0  # las de adelante tiran de los hilos o aplauden
	if play > 0.01:
		var up := root.position + Vector3(l.side * (3.4 + 0.8 * sin(now * 5.0 + l.side)), 2.6 + 0.9 * sin(now * 6.0 + l.side * 1.4), 3.4)
		foot = foot.lerp(up, play)
		if sim.boss_mode == "hunt":
			_thread(foot, foot + Vector3(l.side * 2.0, 22, -10), 0.04)
	var hip: Vector3 = root.transform * l.hip
	var flat := foot - hip
	var out := Vector3(flat.x, 0, flat.z).normalized()
	var arch := clampf(6.4 - flat.length() * 0.42, 1.2, 4.6)
	var a := hip.lerp(foot, 0.26) + Vector3(0, arch, 0) + out * 0.3
	var b := hip.lerp(foot, 0.74) + Vector3(0, arch * 0.80, 0) + out * 0.8
	_leg_bone(l.segs[0], hip, a)
	_leg_bone(l.segs[1], a, b)
	_leg_bone(l.segs[2], b, foot)
	_leg_bone(l.ring, b, b + (foot - b).normalized())
	l.foot.position = foot - Vector3(0, 0.12, 0)
	l.foot.rotation.y = atan2(out.x, out.z)

# ---------------------------------------------------------------- ambiente

func _ambient(dt: float) -> void:
	var c := focus if not sim.flying() else _sky(Vector2.ZERO, sim.dist + 26.0)
	for q in _fluffs:  # panaderos que cruzan flotando
		var n: Node3D = q[0]
		var t: float = now * 0.35 + q[1]
		n.position += (Vector3(world.breeze.x, 0.0, world.breeze.y) * 1.3 * world.gale + Vector3(0.5 * sin(t * 2.0), 0.35 * sin(t * 1.3), 0.5 * cos(t * 1.7))) * dt
		var off := n.position - c
		n.visible = n.position.distance_squared_to(camera.position) > 90.0
		if off.length() > 34.0:
			off = Vector3(_rng.randf_range(-26, 10), _rng.randf_range(1.5, 13.0), _rng.randf_range(-24, 14))
			n.position = c + off
		n.rotation = Vector3(0.25 * sin(t * 2.0), t, 0.25 * cos(t * 1.6))
	if tour >= 0.0 or sim.flying():
		return
	for i in 3:  # polen a contraluz
		if _rng.randf() < dt * 14.0:
			var p := c + Vector3(_rng.randf_range(-16, 22), _rng.randf_range(0.2, 9.0), _rng.randf_range(-20, 10))
			if p.distance_squared_to(camera.position) < 60.0:
				continue
			spark(p, Vector3(0.5, 0.15, 0.1) + _jit(0.3), 0.06, 3.5, Color("ffeeb0") if p.x < world.bloom else Color(0.6, 0.7, 0.9, 0.6), 0.0, 0.1)

# ---------------------------------------------------------------- cámara

func _move_camera(dt: float) -> void:
	var j := _jolt(dt)
	var slow := _ease(dt)
	if tour >= 0.0:  # baja entre los pastos hasta quedar a la altura de un bicho
		var t := smoothstep(0.0, 1.0, tour)
		camera.position = Vector3(lerpf(46.0, -9.0, t), lerpf(21.0, 3.6, t), lerpf(17.0, 10.0, t))
		camera.look_at(Vector3(lerpf(78.0, 9.0, t), lerpf(6.0, 4.2, t), lerpf(-26.0, -4.0, t)))
		world.set_focus(lerpf(34.0, 14.0, t))
		focus = sim.center
		return
	if sim.flying():
		_follow_route(j, slow)
		return
	_heading = lerp_angle(_heading, _wanted_heading(), 1.0 if now < 0.2 else 1.0 - exp(-1.4 * dt))
	var box := _crowd()
	var c: Vector3 = box[0]
	var half: Vector3 = box[1]
	var spread := Vector2(half.x, half.z).length()
	var least: float = [9.5, 14.5, 15.0, 20.0, 19.0, 15.0, 15.0, 25.0, 25.0][sim.step]
	var want := clampf(maxf(least, 9.5 + maxf(0.0, spread - 0.8) * 2.0) + half.y * 1.5, least, 54.0)
	var pitch := deg_to_rad(lerpf(13.0, 34.0, smoothstep(9.5, 24.0, want)))
	var up := 1.5
	var lead := 2.4
	match sim.step:
		S.LEAVES:
			pitch = deg_to_rad(lerpf(8.0, 24.0, smoothstep(14.0, 30.0, want)))
			up = 2.6
		S.DEW: pitch = deg_to_rad(lerpf(23.0, 38.0, smoothstep(15.0, 32.0, want)))
		S.WINGS:
			pitch = deg_to_rad(47.0)
			lead = 0.0
			if sim.moth < GroveMap.MOTHS.size():
				var m := GroveMap.ground(GroveMap.MOTHS[sim.moth])
				if Vector2(c.x - m.x, c.z - m.z).length() < 16.0:
					c = c.lerp(m, 0.75)
					want = maxf(want, 21.0)
		S.POND:
			pitch = deg_to_rad(30.0)
			if sim.sailing:
				c = Vector3(sim.boat.x, GroveMap.WATER, sim.boat.y)
				want = 21.0
				lead = 4.0
		S.GUARDIAN, S.DONE:
			c = Vector3(lerpf(GroveMap.ARENA.x, c.x, 0.35), maxf(1.2, c.y * 0.45), lerpf(GroveMap.ARENA.y + 3.0, c.z, 0.35))
			pitch = deg_to_rad(lerpf(17.0, 9.0, smoothstep(0.0, 4.0, _end)))
			want = maxf(want, 25.0) if not sim.won() else 21.0
			up = 3.4
	if focus.distance_to(c) > 200.0 or now < 0.2:
		focus = c
		reach = want
	reach = lerpf(reach, want, 1.0 - exp(-(3.2 if want > reach else 0.9) * dt))
	focus = focus.lerp(c, slow)
	var f := Vector3(_way().x, 0, _way().y)
	var at := focus + Vector3(0, up, 0) - f * cos(pitch) * reach + Vector3(0, sin(pitch) * reach, 0)
	at.y = maxf(at.y, GroveMap.height(at.x, at.z) + 0.8)
	at += Vector3(sin(now * 0.43) * 0.05, sin(now * 0.61) * 0.04, 0)
	camera.position = at + j
	camera.look_at(focus + Vector3(0, up, 0) + f * lead + j)
	world.set_focus(reach + (6.0 if sim.in_arena() else 0.0))

# ---------------------------------------------------------------- chispas y avisos

## Mismo criterio que el bosque de cine: de cerca, las chispas sumadas quemaban la imagen.
func spark(p: Vector3, v: Vector3, size: float, life: float, c: Color, gravity := 0.0, drag := 2.0, grow := 0.0, shape := 0.0) -> void:
	super.spark(p, v, size * 0.75, life, Color(c.r * 0.5, c.g * 0.5, c.b * 0.5, c.a), gravity, drag, grow, shape)

func mark(p: Vector3, r: float, life: float, kind: float, c: Color) -> void:
	if kind > 0.0:
		super.mark(p, r, life, kind, c)
		return
	for i in 20:
		var a := TAU * i / 20.0
		var d := Vector3(cos(a), 0, sin(a))
		spark(p + d * 0.4 + Vector3(0, 0.25, 0), d * r * 1.1 + Vector3(0, 0.8, 0), 0.14, 0.8, c, 1.5, 2.0)

func _event(e: Array) -> void:
	super._event(e)
	match e[0]:
		"step":
			refresh()
			if e[1] == S.WAIT:
				land.ripple(sim.boat, 1.0)
		"got":
			var c: Color = {"load": Color("ffd48a"), "bell": Color("b8a8ff"), "sprout": Color("a8ff8a"), "moth": Color("ffd0a0"), "lamp": Color("ffb8dc"), "heart": Color("ffd070")}[e[2]]
			burst(e[1], 44, 8.0, 0.26, 1.2, c, 1.0)
			mark(e[1] - Vector3(0, 0.8, 0), 4.0, 0.8, 0.0, c)
			if e[2] == "heart":
				burst(e[1], 110, 15.0, 0.40, 1.5, c, 3.0)
				shake(0.6)
		"ant": burst(e[1] + Vector3(0, 0.5, 0), 20, 5.0, 0.18, 0.7, Color("ffd48a"), 2.0)
		"grab": burst(e[1] + Vector3(0, 0.6, 0), 8, 2.5, 0.14, 0.4, Color("fff0c0"), 0.0)
		"ease": burst(e[1], 40, 6.0, 0.24, 1.0, Color("c890ff"), 1.0)
		"flip": burst(e[1], 18, 6.0, 0.20, 0.6, Color("8affe0"), 6.0)
		"boing": _pads[e[1]][1][1] -= 5.5
		"perfect": burst(e[1] + Vector3(0, 0.5, 0), 22, 7.0, 0.20, 0.7, e[2].lightened(0.3), 0.0)
		"fling":
			burst(e[1], 26, 7.0, 0.22, 0.7, Color("d0b0ff"), 3.0)
			shake(0.15)
		"wobble", "merge":
			if _drops.has(e[1]):
				_drops[e[1]][2] = 1.0
			burst(e[2], 12 if e[0] == "wobble" else 26, 4.0, 0.14, 0.6, Color("c8f4ff"), 6.0)
		"drink": burst(e[1] + Vector3(0, 1.0, 0), 36, 6.0, 0.20, 0.9, Color("a8f0ff"), 8.0)
		"small":
			burst(e[1], 10, 3.0, 0.18, 0.7, Color("c890ff"), 2.0)
			live.touch(_sprouts[e[2]][0], 0.8)
			mark(GroveMap.ground(GroveMap.SPROUTS[e[2]][0]), 2.6, 0.7, 1.0, Color("b878ff"))
		"sip", "burst_drop": burst(e[1], 24, 5.0, 0.18, 0.6, Color("c8f4ff"), 9.0)
		"paint": burst(GroveMap.ground(sim.blank(e[1]), 0.5) if e[1] < sim.painted.size() and sim.moth < 3 else focus, 18, 5.0, 0.20, 0.6, TONES[e[2]], 2.0)
		"half": mark(GroveMap.ground(sim.blank(e[1]), 0.3), 2.2, AdventureBase.PAIR_TIME, 1.0, Color("b878ff"))
		"warn_drop": mark(Vector3(e[1].x, GroveMap.WATER + 0.45, e[1].y), 1.8, e[2], 1.0, Color("bfeaff"))
		"plop", "splash":
			land.ripple(Vector2(e[1].x, e[1].z), 1.6)
			burst(e[1], 34, 8.0, 0.24, 0.9, Color("d8f6ff"), 14.0)
		"bonk":
			land.ripple(Vector2(e[1].x, e[1].z), 0.8)
			burst(e[1], 14, 5.0, 0.2, 0.6, Color("d8f6ff"), 10.0)
			shake(0.18)
		"rip": burst(_sky(e[1], e[2]), 40, 10.0, 0.26, 0.8, SILK, 2.0)
		"boss":
			if e[1] == "free":
				shake(0.4)
		"weave": burst(Vector3(e[1].x, 1.0, e[1].y), 26, 5.0, 0.2, 0.8, SILK, 1.0)
		"web_hop":
			for i in mini(sim.webs.size(), _webs.size()):
				if sim.webs[i][0].distance_to(Vector2(e[1].x, e[1].z)) < 2.6:
					_webs[i][1][1] -= 5.0
			burst(e[1], 10 + 8 * int(e[2]), 6.0, 0.2, 0.6, SILK, 1.0)
		"cut":
			burst(e[1], 56, 11.0, 0.32, 1.0, Color("c8a0ff"), 4.0)
			shake(0.25)
		"snag": burst(e[1], 22, 6.0, 0.24, 0.7, Color("b878ff"), 1.0)
		"warn_slam": mark(Vector3(e[1].x, 0.12, e[1].y), 2.7, e[2], 1.0, Color("8ad8ff"))
		"warn_silk": mark(Vector3(e[1].x, 0.12, e[1].y), 2.2, e[2], 1.0, Color("ffffff"))
		"slam":
			burst(Vector3(e[1].x, 0.5, e[1].y), 44, 10.0, 0.26, 0.8, Color("c8f0ff"), 14.0)
			shake(0.16)
		"silk", "untie": burst(Vector3(e[1].x, 0.6, e[1].y) if e[0] == "silk" else e[1], 22, 5.0, 0.2, 0.7, SILK, 3.0)
