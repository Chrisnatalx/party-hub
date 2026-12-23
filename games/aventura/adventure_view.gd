## Dibuja lo que pasa en AdventureSim: personajes, dragones, criaturas, objetos, magia y cámara.
class_name AdventureView
extends Node3D

const SPARKS := 2600
const MARKS := 80
const HERO_SCALE := 1.0
const DRAGON_SCALE := 0.72

var sim: AdventureSim
var world: AdventureWorld
var camera := Camera3D.new()
var now := 0.0
var focus := Vector3.ZERO
var reach := 17.0  # distancia de la cámara al grupo
var tour := -1.0  # 0..1: paseo de presentación
var _bodies := {}
var _things: Array = []  # objetos de la misión actual
var _stars: Array = []
var _shadows: Array = []
var _jellies: Array = []
var _bflies: Array = []  # [nodo, ala, ala, centro, fase]
var _turtle := MeshInstance3D.new()
var _nest: Array = []  # dragones que duermen en el nido
var _guardian := MeshInstance3D.new()
var _fists: Array = []
var _core := MeshInstance3D.new()  # cristal del puño
var _hoops: Array = []
var _storms: Array = []
var _bolts: Array = []
var _falling: Array = []  # piedras del guardián
var _pads: Array = []
var _pad_glow := PackedFloat32Array([0, 0, 0, 0, 0])
var _shots: MultiMesh
var _sparks: MultiMesh
var _marks: MultiMesh
var _spark_mat: ShaderMaterial
var _mark_mat: ShaderMaterial
var _spark_i := 0
var _mark_i := 0
var _shake := 0.0
var _rng := RandomNumberGenerator.new()
var _flash := 0.0
var _end := 0.0
var _done_t := 0.0
var _plush: Array = []  # cuerpos de los personajes: el pelo depende de la calidad

func setup(p_sim: AdventureSim, p_world: AdventureWorld) -> void:
	sim = p_sim
	world = p_world
	focus = sim.center
	for h in sim.heroes:
		_add_body(h)
	for q in sim.stars:
		_stars.append(_node(AdventureModels.star(), q))
	for s in sim.shadows:
		_shadows.append(_node(AdventureModels.shadow(), Vector3.ZERO))
	for i in AdventureSim.JELLIES:
		_jellies.append(_node(AdventureModels.jelly(i % 3), Vector3.ZERO))
	_turtle.mesh = AdventureModels.turtle()
	add_child(_turtle)
	for i in 3:
		var d := _dragon([Color("e0567a"), Color("4fa3d8"), Color("7fbf5a")][i])
		d.root.scale = Vector3.ONE * [1.0, 0.8, 0.7][i]
		var a: float = [0.4, 2.4, 4.4][i]
		d.root.position = _ground(ValleyMap.NEST + Vector2(cos(a), sin(a)) * 2.4) + Vector3(0, 0.95 * d.root.scale.y, 0)
		d.root.rotation.y = a + 1.7
		_nest.append(d)
	_guardian.mesh = AdventureModels.guardian()
	add_child(_guardian)
	for i in 2:
		_fists.append(_node(AdventureModels.fist(), Vector3.ZERO))
	_core.mesh = AdventureModels.crystal(Color("ff6fd0"))
	add_child(_core)
	for i in 12:
		_falling.append(_node(_stone(), Vector3.ZERO))
		_falling[i].visible = false
	for i in 5:
		_pads.append(_node(_pad(i), _ground(ValleyMap.PADS[i])))
	for q in sim.rings:
		var n := _node(AdventureModels.hoop(), _sky(q[1], q[0]))
		n.visibility_range_end = 420.0
		n.scale = Vector3.ONE * sim.ring_size()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hoops.append(n)
	for q in sim.foes:
		var n := _node(AdventureModels.storm(), _sky(q[1], q[0]))
		n.visibility_range_end = 420.0
		_storms.append(n)
	for q in sim.pillars:
		var n := _node(AdventureWorld.spire(int(q[0]) % 4), _sky(Vector2(q[1], -26), q[0]))
		n.scale = Vector3(q[2] / 5.0, 1.35, q[2] / 5.0)
		n.visibility_range_end = 500.0
	for i in 26:
		var at := Vector2(_rng.randf_range(0, 400), _rng.randf_range(-20, 20))
		var c: Color = [Color("ffb13d"), Color("8ad0ff"), Color("ff8fc8"), Color("d6a0ff")][i % 4]
		var n := Node3D.new()
		add_child(n)
		var wings := []
		for sg in [1.0, -1.0]:
			var w := MeshInstance3D.new()
			w.mesh = AdventureModels.butterfly_wing(c)
			w.scale.x = sg
			n.add_child(w)
			wings.append(w)
		_bflies.append([n, wings[0], wings[1], at, _rng.randf() * 10.0])
	_effects()
	camera.fov = 47.0
	camera.near = 0.5
	camera.far = 1500.0
	add_child(camera)
	camera.make_current()
	refresh()
	still(self)

func _node(m: Mesh, at: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.position = at
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(n)
	return n

func _ground(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, ValleyMap.height(p.x, p.y) + lift, p.y)

static func _sky(f: Vector2, d: float) -> Vector3:
	return AdventureWorld.FLIGHT + Vector3(f.x, f.y, -d)

static func _stone() -> Mesh:
	return AdventureModels._once("stone", func():
		var k := MeshKit.new()
		AdventureModels._rock(k, Vector3.ZERO, Vector3(1.1, 0.9, 1.0), 0.05)
		return k.commit(AdventureLook.rocky()))

static func _pad(i: int) -> Mesh:
	return AdventureModels._once("pad%d" % i, func():
		var k := MeshKit.new()
		k.paint(Color("4f9a4c"), 0.7).lathe([Vector2(1.7, -0.3), Vector2(1.6, 0.2), Vector2(1.2, 0.34)], 20)
		for ring in 2:
			for q in 9:
				var a := TAU * (q + ring * 0.5) / 9.0
				k.paint(AdventureModels.NOTES[i].lightened(0.25 * ring), 0.5, 0.0, 0.28).ball(Vector3(cos(a) * (1.25 - 0.4 * ring), 0.3 + 0.06 * ring, sin(a) * (1.25 - 0.4 * ring)), Vector3(0.45, 0.12, 0.45), 10, 6)
		k.paint(Color("fff3c0"), 0.4, 0.0, 0.7).ball(Vector3(0, 0.38, 0), Vector3(0.45, 0.14, 0.45), 14, 7)
		return k.commit(AdventureModels.mat(0.3)))

func _dragon(c: Color) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var body := MeshInstance3D.new()
	body.mesh = AdventureModels.dragon_body(c)
	root.add_child(body)
	var wings := []
	for sg in [1.0, -1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(sg * 0.55, 0.6, 0.6)
		pivot.scale.x = sg
		root.add_child(pivot)
		var w := MeshInstance3D.new()
		w.mesh = AdventureModels.dragon_wing(c)
		pivot.add_child(w)
		wings.append(w)
	return {"root": root, "wings": wings}

func _add_body(h: AdventureSim.Hero) -> void:
	var root := Node3D.new()
	add_child(root)
	var body := MeshInstance3D.new()
	body.mesh = BosqueModels.hero(h.kind, h.color)
	_plush.append(body)
	root.add_child(body)
	var arm := MeshInstance3D.new()
	arm.mesh = AdventureModels.wand(h.color)
	arm.position = Vector3(0.52, 0.78, 0.25)
	body.add_child(arm)
	var feet := []
	for sg in [-1.0, 1.0]:
		var f := MeshInstance3D.new()
		f.mesh = BosqueModels.foot(h.color)
		f.position.x = sg * 0.25
		root.add_child(f)
		feet.append(f)
	var leaf := MeshInstance3D.new()
	leaf.mesh = AdventureModels.glider(h.color)
	leaf.position.y = 2.1
	leaf.scale = Vector3.ONE * 1.3
	root.add_child(leaf)
	var fruit := MeshInstance3D.new()
	fruit.mesh = AdventureModels.fruit()
	fruit.position.y = 2.15
	root.add_child(fruit)
	var flame := OmniLight3D.new()
	flame.light_color = Color("ff9a3c")
	flame.light_energy = 3.5
	flame.omni_range = 8.0
	flame.position = Vector3(0.5, 1.7, 0.4)
	root.add_child(flame)
	var bubble := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.55
	ball.height = 3.1
	bubble.mesh = ball
	bubble.material_override = _bubble_mat()
	bubble.position.y = 1.1
	root.add_child(bubble)
	var dragon := _dragon(h.color)
	dragon.root.scale = Vector3.ONE * DRAGON_SCALE
	_bodies[h] = {"root": root, "body": body, "arm": arm, "feet": feet, "leaf": leaf, "fruit": fruit, "flame": flame, "bubble": bubble, "dragon": dragon, "walk": 0.0, "yaw": 0.0, "lean": 0.0, "open": 0.0, "cast": 0.0, "squash": 0.0}

static var _bub: StandardMaterial3D
static func _bubble_mat() -> StandardMaterial3D:
	if _bub == null:
		_bub = StandardMaterial3D.new()
		_bub.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bub.albedo_color = Color(0.75, 0.92, 1.0, 0.20)
		_bub.roughness = 0.03
		_bub.rim_enabled = true
		_bub.rim = 1.0
		_bub.emission_enabled = true
		_bub.emission = Color(0.12, 0.22, 0.30)
	return _bub

func _effects() -> void:
	_spark_mat = BosqueShader.make("spark")
	_spark_mat.set_shader_parameter("floor_y", -50.0)
	_mark_mat = BosqueShader.make("mark")
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_sparks = _multi(q, SPARKS, _spark_mat, true)
	var flat := PlaneMesh.new()
	flat.size = Vector2(2, 2)
	_marks = _multi(flat, MARKS, _mark_mat, true)
	for mm in [_sparks, _marks]:
		for i in mm.instance_count:
			mm.set_instance_custom_data(i, Color(-99, 0.01, 0, 0))
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 10
	ball.rings = 6
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	_shots = _multi(ball, 80, glow, false)

func _multi(m: Mesh, count: int, mat: Material, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = custom
	mm.mesh = m
	mm.instance_count = count
	mm.custom_aabb = AABB(Vector3(-9000, -200, -9000), Vector3(18000, 500, 18000))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm

# ---------------------------------------------------------------- estado de la misión

## Crea los objetos de la misión actual y deja el mundo como corresponde a lo ya logrado.
func refresh() -> void:
	for n in _things:
		n.queue_free()
	_things = []
	var list: Array = {0: ValleyMap.LIGHTS, 1: ValleyMap.LANTERNS, 3: ValleyMap.PEARLS, 5: ValleyMap.FRUITS}.get(sim.step, [])
	for i in list.size():
		var at := sim.spot(list, i)
		match sim.step:
			0: _things.append(_node(_wisp(), at))
			1: _things.append(_node(AdventureModels.lantern(false), at - Vector3(0, 0.9, 0)))
			3: _things.append(_node(AdventureModels.pearl(), at - Vector3(0, 0.7, 0)))
			5: _things.append(_node(AdventureModels.fruit(), at - Vector3(0, 0.6, 0)))
	if sim.step > AdventureSim.Step.LANTERNS and _done_lanterns.is_empty():
		for i in ValleyMap.LANTERNS.size():
			_light_lantern(i)
	for i in 4:
		if sim.wall() > ValleyMap.GATES[i] + 1.0:
			world.open_gate(i, sim.step_time > 1.0 or sim.time < 0.1)
	_guardian.visible = sim.step >= AdventureSim.Step.GUARDIAN

static func _wisp() -> Mesh:
	return AdventureModels._once("wisp", func():
		var k := MeshKit.new()
		k.paint(Color("ffe27a"), 0.2, 0.0, 1.0).ball(Vector3.ZERO, Vector3(0.26, 0.3, 0.26), 12, 9)
		for i in 5:
			var a := TAU * i / 5.0
			k.paint(Color("fff6cf"), 0.2, 0.0, 0.8).lathe_at(Vector3(cos(a) * 0.3, 0, sin(a) * 0.3), Vector3(cos(a), 0.5, sin(a)), [Vector2(0.08, 0), Vector2(0, 0.35)], 5)
		return k.commit(AdventureModels.mat()))

var _done_lanterns := {}
func _light_lantern(i: int) -> void:
	if _done_lanterns.has(i):
		return
	var at := sim.spot(ValleyMap.LANTERNS, i) - Vector3(0, 0.9, 0)
	_done_lanterns[i] = _node(AdventureModels.lantern(true), at)
	world._glow(at + Vector3(0, 2.4, 0), Color("ffb14a"), 6.0, 12.0)

## Hasta dónde llega el color: avanza con cada cosa que se logra.
func bloom_goal() -> float:
	var from: float = [6.0, 86.0, 154.0, 202.0, 300.0, 322.0, 420.0, 1472.0, 1900.0][sim.step]
	var to: float = [80.0, 148.0, 198.0, 290.0, 306.0, 402.0, 420.0, 1530.0, 1900.0][sim.step]
	return lerpf(from, to, clampf(float(sim.done_count()) / sim.goal(), 0.0, 1.0))

# ---------------------------------------------------------------- cada cuadro

func draw(dt: float) -> void:
	now += dt
	_spark_mat.set_shader_parameter("now", now)
	_mark_mat.set_shader_parameter("now", now)
	for e in sim.events:
		_event(e)
	sim.events.clear()
	var ahead := Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second if is_inside_tree() else 0.0
	var goal := bloom_goal()
	if sim.step == AdventureSim.Step.DONE:
		_end += dt
		world.bloom = 1506.0 + pow(_end, 2.0) * 9.0
	else:
		if absf(world.bloom - goal) > 500.0:  # cambio de lugar
			world.bloom = goal
		world.bloom = lerpf(world.bloom, goal, 1.0 - exp(-0.9 * dt)) if now > 0.2 else goal
	var place := "valley"
	if sim.flying():
		place = "storm" if sim.dist > AdventureSim.FLY_LENGTH * 0.7 and sim.dist < AdventureSim.FLY_LENGTH * 0.94 else "sky"
	elif sim.step >= AdventureSim.Step.GUARDIAN:
		place = "arena"
	elif sim.center.x > 88.0 and sim.center.x < 200.0 and tour < 0.0:
		place = "forest"
	world.mood(place, 1.0 if now < 0.2 else 1.0 - exp(-1.2 * dt))
	world.update(dt, camera.position, reach if sim.step < AdventureSim.Step.FLIGHT and tour < 0.0 else 0.0)
	world.show_crystal(_end)
	for h in sim.heroes:
		if sim.flying():
			_draw_rider(h, dt, ahead)
		else:
			_draw_hero(h, dt, ahead)
	_draw_things(dt)
	_draw_life(dt)
	_draw_shots()
	if sim.step >= AdventureSim.Step.GUARDIAN:
		_draw_guardian(dt)
	_ambient(dt)
	_move_camera(dt)

func _move_camera(dt: float) -> void:
	_shake = maxf(0.0, _shake - dt * 1.6)
	var j := Vector3(sin(now * 61.0), sin(now * 53.0), 0) * _shake * _shake * 0.5
	var slow := 1.0 if now < 0.2 else 1.0 - exp(-3.2 * dt)
	if tour >= 0.0:  # vuela de la laguna hasta el comienzo, sobre el valle dormido
		var t := smoothstep(0.0, 1.0, tour)
		var x := lerpf(300.0, 4.0, t)
		var at := Vector3(x, 26.0 - 12.0 * t, lerpf(40.0, 22.0, t))
		camera.position = at
		camera.look_at(Vector3(x - 26.0 * (1.0 - t) - 1.0, 4.0 - 1.0 * t, -10.0 + 8.0 * t))
		world.set_focus(45.0)
		focus = sim.center
		return
	if sim.flying():
		var mid := Vector2.ZERO
		var wide := 0.0
		for h in sim.heroes:
			mid += h.f / sim.heroes.size()
		for h in sim.heroes:
			wide = maxf(wide, absf(h.f.x - mid.x))
		reach = lerpf(reach, 15.0 + maxf(0.0, wide - 5.0) * 0.9, slow)
		focus = _sky(mid * 0.8, sim.dist)
		camera.position = _sky(mid * 0.8 + Vector2(0, 3.6), sim.dist - reach) + j
		camera.look_at(_sky(mid * 0.85 + Vector2(0, -0.8), sim.dist + 22.0) + j)
		world.set_focus(420.0)
		return
	# Encuadra la caja que ocupa el grupo, no el promedio: así nadie queda afuera.
	var low := Vector3.INF
	var high := -Vector3.INF
	for h in sim.heroes:
		if h.bubble <= 0.0:
			low = low.min(h.p)
			high = high.max(h.p)
	var c := sim.center if low == Vector3.INF else (low + high) * 0.5
	var half := Vector3.ZERO if low == Vector3.INF else (high - low) * 0.5
	var lift := 0.10
	if sim.step >= AdventureSim.Step.GUARDIAN:
		c = Vector3(lerpf(ValleyMap.ARENA.x, c.x, 0.3), 31.5, ValleyMap.ARENA.y + 4.0)
		reach = lerpf(reach, 37.0, slow)
		lift = 0.035
	else:
		var least := 24.0 if sim.step == AdventureSim.Step.TURTLE and sim.center.distance_to(Vector3(sim.turtle.x, 1.5, sim.turtle.y)) < 12.0 else 14.5
		var want := clampf(maxf(11.5 + half.x * 1.25, 11.0 + half.z * 2.1), least, 46.0)
		reach = lerpf(reach, want, 1.0 - exp(-(4.0 if want > reach else 1.2) * dt))  # abre rápido, cierra despacio
		c.x += 1.6 if half.x < 6.0 else 0.0
		c.y = maxf(c.y, -5.5)
		lift = lerpf(0.10, 0.02, smoothstep(14.5, 34.0, reach))
	if focus.distance_to(c) > 200.0:  # cambio de lugar: corte, no viaje
		focus = c
		reach = 37.0 if sim.step >= AdventureSim.Step.GUARDIAN else 14.5
	focus = focus.lerp(c, slow)
	camera.position = focus + Vector3(0, 0.56, 1.0).normalized() * reach + Vector3(0, 1.0, 0) + j
	camera.look_at(focus + Vector3(0, 1.0 + reach * lift, 0) + j)
	world.set_focus(reach)

func _draw_hero(h: AdventureSim.Hero, dt: float, ahead: float) -> void:
	var b: Dictionary = _bodies[h]
	b.dragon.root.visible = false
	var root: Node3D = b.root
	var flat := Vector2(h.v.x, h.v.z).length()
	var run := clampf(flat / AdventureSim.SPEED, 0.0, 1.0)
	var foot := run if h.ground else 0.0
	b.walk += dt * flat * 2.1
	b.yaw = lerp_angle(b.yaw, atan2(h.face.x, h.face.y), 1.0 - exp(-13.0 * dt))
	b.open = lerpf(b.open, 1.0 if h.glide else 0.0, 1.0 - exp(-14.0 * dt))
	b.lean = lerpf(b.lean, 1.0 if h.swim else 0.0, 1.0 - exp(-7.0 * dt))
	b.cast = maxf(0.0, b.cast - dt * 4.0)
	b.squash = lerpf(b.squash, 0.0, 1.0 - exp(-12.0 * dt))
	root.position = h.p + h.v * ahead * (1.0 if h.bubble <= 0.0 else 0.0)
	root.rotation = Vector3(0, b.yaw, 0)
	root.visible = h.safe <= 0.0 or h.bubble > 0.0 or fmod(now * 12.0, 1.0) < 0.7
	var body: Node3D = b.body
	var dive := clampf(-h.v.y * 0.14, -0.7, 0.7)
	body.position = Vector3(0, absf(sin(b.walk)) * 0.16 * foot + 0.45 * b.lean + sin(now * 2.2 + h.id) * 0.02, -0.9 * b.lean)
	body.rotation = Vector3(0.14 * foot + (1.15 + dive) * b.lean + 0.2 * b.open, 0, sin(b.walk) * 0.07 * foot + 0.12 * sin(now * 5.0) * b.lean)
	var tall: float = 1.0 - b.squash + clampf(absf(h.v.y) * 0.008, 0.0, 0.12) * (0.0 if h.ground else 1.0)
	body.scale = Vector3(2.0 - tall, tall, 2.0 - tall)
	for i in 2:
		var s := sin(b.walk + PI * i)
		b.feet[i].position.z = s * 0.26 * foot - (1.0 * b.lean)
		b.feet[i].position.y = maxf(0.0, cos(b.walk + PI * i)) * 0.14 * foot + b.lean * (0.35 + 0.18 * sin(now * 11.0 + PI * i)) + (0.0 if h.ground else 0.1)
	b.arm.rotation.x = 0.1 + 1.3 * b.cast
	b.leaf.visible = b.open > 0.05
	b.leaf.scale = Vector3.ONE * 1.3 * maxf(0.01, b.open)
	b.leaf.rotation.z = 0.10 * sin(now * 3.0 + h.id)
	b.fruit.visible = h.carry == "fruit"
	b.flame.visible = h.carry == "flame"
	b.bubble.visible = h.bubble > 0.0
	b.bubble.scale = Vector3.ONE * (1.0 + 0.04 * sin(now * 5.0))
	if h.carry == "flame":
		var tip := root.position + Vector3(sin(b.yaw + 0.9) * 0.62, 1.55, cos(b.yaw + 0.9) * 0.62)
		b.flame.light_energy = (3.0 + sin(now * 17.0) * 0.5) * clampf(h.carry_t / 5.0, 0.35, 1.0)
		if _rng.randf() < dt * 60.0:
			spark(tip + _jit(0.08), Vector3(0, 1.8, 0), 0.24 * clampf(h.carry_t / 6.0, 0.4, 1.0), 0.45, Color("ff8a2a").lerp(Color("ffe07a"), _rng.randf()), -1.0, 1.0, 0.2, 1.0)
	if h.swim and flat > 1.0 and not h.under and _rng.randf() < dt * 14.0:
		mark(h.p + Vector3(0, 0.80, 0), 1.3, 0.8, 0.0, Color(0.6, 0.9, 1.0, 0.35))
	if h.under and _rng.randf() < dt * 7.0:
		spark(h.p + Vector3(0, 1.2, 0) + _jit(0.3), Vector3(0, 1.8, 0), 0.09, 1.0, Color("bff4ff"), 0.0, 0.3)
	if h.ground and run > 0.7 and _rng.randf() < dt * 7.0:
		spark(h.p + Vector3(0, 0.1, 0), Vector3(0, 0.6, 0), 0.2, 0.5, Color(0.5, 0.45, 0.35, 0.35), 0.0, 1.0, 1.5, 1.0)

func _draw_rider(h: AdventureSim.Hero, dt: float, ahead: float) -> void:
	var b: Dictionary = _bodies[h]
	var d: Node3D = b.dragon.root
	d.visible = h.safe <= 0.0 or fmod(now * 12.0, 1.0) < 0.75
	var f := h.f + h.fv * ahead
	d.position = _sky(f, sim.dist + AdventureSim.FLY_SPEED * ahead)
	var roll := TAU * smoothstep(0.7, 0.0, h.roll) if h.roll > 0.0 else 0.0
	d.rotation = Vector3(-h.fv.y * 0.035, PI, h.fv.x * 0.045 + roll * (1.0 if h.fv.x >= 0 else -1.0))
	var beat := sin(now * (5.0 + maxf(0.0, h.fv.y) * 0.5) + h.id * 1.3)
	for w in b.dragon.wings:
		w.rotation.z = 0.12 + beat * 0.55
	var root: Node3D = b.root
	root.visible = d.visible
	root.transform = d.transform * Transform3D(Basis(), Vector3(0, 1.0, -0.05)).scaled_local(Vector3.ONE * 1.15)
	b.body.position = Vector3(0, 0.05 * beat, 0)
	b.body.rotation = Vector3(0.12, 0, 0)
	b.body.scale = Vector3.ONE
	for i in 2:
		b.feet[i].position = Vector3((i * 2 - 1) * 0.42, -0.15, 0.1)
	for q in ["leaf", "fruit", "flame", "bubble"]:
		b[q].visible = false
	if _rng.randf() < dt * 60.0:
		for sg in [-1.0, 1.0]:
			spark(d.transform * Vector3(sg * 4.6, 0.4, -0.4), Vector3.ZERO, 0.11, 0.5, h.color.lightened(0.25), 0.0, 1.0)

func _draw_things(dt: float) -> void:
	for i in _things.size():
		var n: Node3D = _things[i]
		var on := not sim.got.has(i)
		match sim.step:
			0:
				n.visible = on
				n.position = sim.spot(ValleyMap.LIGHTS, i) + Vector3(sin(now * 1.1 + i) * 0.4, 0.35 + 0.25 * sin(now * 2.0 + i), cos(now * 0.9 + i) * 0.4)
				n.rotation.y = now * 1.5
				if on and _rng.randf() < dt * 9.0:
					spark(n.position + _jit(0.4), Vector3(0, 0.7, 0), 0.14, 1.1, Color("ffe27a"))
			1:
				n.visible = on
			3:
				n.visible = on
				if on and _rng.randf() < dt * 3.0:
					spark(n.position + Vector3(0, 0.6, 0) + _jit(0.3), Vector3(0, 1.1, 0), 0.10, 2.0, Color("ffd8f4"), 0.0, 0.2)
			5:
				n.visible = on
				n.rotation.y = now
				n.position.y = sim.spot(ValleyMap.FRUITS, i).y - 0.6 + 0.12 * sin(now * 2.0 + i)
				if on and _rng.randf() < dt * 5.0:
					spark(n.position + _jit(0.6) + Vector3(0, 0.6, 0), Vector3(0, 0.6, 0), 0.12, 0.9, Color("ffb13d"))
	for i in _stars.size():
		_stars[i].visible = not sim.star_got.has(i) and not sim.flying()
		_stars[i].rotation.y = now * 2.0 + i
	for i in 5:
		_pad_glow[i] = maxf(0.0, _pad_glow[i] - dt * 1.7)
		_pads[i].scale = Vector3.ONE * (1.0 + 0.16 * _pad_glow[i])
	if sim.step == AdventureSim.Step.SONG and sim.song_at < 0 and _rng.randf() < dt * 14.0:
		var q := _rng.randi() % 5
		spark(_ground(ValleyMap.PADS[q], 0.5) + _jit(1.0) * Vector3(1, 0, 1), Vector3(0, 1.4, 0), 0.12, 0.9, AdventureModels.NOTES[q])

func _draw_life(dt: float) -> void:
	for i in sim.shadows.size():
		var s: AdventureSim.Shadow = sim.shadows[i]
		var n: Node3D = _shadows[i]
		n.visible = sim.step == AdventureSim.Step.LANTERNS and s.away <= 0.0
		if n.visible:
			var to := _ground(s.p, 0.15 + 0.12 * sin(s.t * 4.0))
			var d := to - n.position
			if d.length() > 0.01 and d.length() < 3.0:
				n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.z), 1.0 - exp(-6.0 * dt))
			n.position = to
			n.scale = Vector3(1.0 + 0.07 * sin(s.t * 5.0), 1.0 - 0.07 * sin(s.t * 5.0), 1.0 + 0.07 * sin(s.t * 5.0))
			if _rng.randf() < dt * 6.0:
				spark(to + _jit(0.7) + Vector3(0, 0.8, 0), Vector3(0, 0.8, 0), 0.3, 0.9, Color(0.30, 0.14, 0.55, 0.5), 0.0, 1.0, 0.5, 1.0)
	var lake := sim.step <= AdventureSim.Step.TURTLE
	for i in _jellies.size():
		_jellies[i].visible = lake
		if lake:
			var beat := sin(now * 2.4 + i * 1.7)
			_jellies[i].position = sim.jelly(i)
			_jellies[i].scale = Vector3(1.0 + 0.10 * beat, 1.0 - 0.13 * beat, 1.0 + 0.10 * beat)
	_turtle.visible = sim.step >= AdventureSim.Step.PEARLS and sim.step <= AdventureSim.Step.FRUITS
	if sim.step == AdventureSim.Step.PEARLS:  # duerme en el fondo; se le ve el jardín
		_turtle.position = Vector3(sim.turtle.x + 6.0, -5.2, sim.turtle.y - 1.0)
	else:
		_turtle.position = Vector3(sim.turtle.x, lerpf(_turtle.position.y, 0.05 + 0.06 * sin(now * 1.3), 1.0 - exp(-1.6 * dt)), sim.turtle.y)
		if sim.turtle_go and _rng.randf() < dt * 20.0:
			mark(Vector3(sim.turtle.x - 3.0, 0.1, sim.turtle.y + _rng.randf_range(-5, 5)), 2.4, 1.4, 0.0, Color(0.7, 0.95, 1.0, 0.35))
	var fed := sim.fed() if sim.step == AdventureSim.Step.FRUITS else (0 if sim.step < AdventureSim.Step.FRUITS else 9)
	for i in _nest.size():
		var up := fed >= (i + 1) * 2
		var d: Dictionary = _nest[i]
		d.root.visible = sim.step < AdventureSim.Step.FLIGHT
		for w in d.wings:
			w.rotation.z = lerpf(w.rotation.z, 0.35 + 0.35 * sin(now * 5.0 + i) if up else -0.35 + 0.03 * sin(now * 1.2 + i), 1.0 - exp(-4.0 * dt))
		if not up and _rng.randf() < dt * 1.2:
			spark(d.root.position + Vector3(0, 1.6, 0), Vector3(0.4, 0.9, 0), 0.22, 1.8, Color(0.6, 0.75, 1.0, 0.5), 0.0, 0.3, 0.8)
	for i in _hoops.size():
		_hoops[i].visible = sim.flying() and not sim.rings[i][2] and sim.rings[i][0] > sim.dist - 14.0
		_hoops[i].rotation.z = now * 0.7
	for i in _storms.size():
		var q: Array = sim.foes[i]
		_storms[i].visible = sim.flying() and q[2] and q[0] > sim.dist - 14.0
		if _storms[i].visible:
			_storms[i].position = _sky(sim.foe_at(q), q[0])
	for i in _bolts.size():
		_bolts[i].visible = false
	if sim.flying():
		var used := 0
		for q in sim.bolts:
			if q[2] > 0.0 and q[0] > sim.dist - 2.0:
				_bolt(used, q[1], q[0], dt)
				used += 1
	for q in _bflies:
		var n: Node3D = q[0]
		var t: float = now * 0.6 + q[4]
		var p := q[3] as Vector2 + Vector2(sin(t) + sin(t * 2.3) * 0.4, cos(t * 0.8)) * 3.0
		n.visible = p.x < world.bloom - 4.0 and absf(p.x - sim.center.x) < 45.0 and not sim.flying()
		if n.visible:
			n.position = _ground(p, 1.5 + sin(t * 3.1) * 0.5)
			n.rotation.y = -t * 1.2
			q[1].rotation.z = 0.2 + 0.9 * absf(sin(now * 13.0 + q[4]))
			q[2].rotation.z = -q[1].rotation.z

## Rayo: columna quebrada que cambia de forma varias veces por segundo.
func _bolt(i: int, x: float, d: float, dt: float) -> void:
	while _bolts.size() <= i:
		_bolts.append(_node(_bolt_mesh(), Vector3.ZERO))
	var n: MeshInstance3D = _bolts[i]
	n.visible = true
	var k := int(now * 11.0 + i * 3)
	n.position = _sky(Vector2(x, 0), d)
	n.scale = Vector3((1.0 if k % 2 == 0 else -1.0) * (1.0 + 0.25 * (k % 3)), 1.0 if k % 4 < 2 else -1.0, 1.0)
	if _rng.randf() < dt * 40.0:
		spark(_sky(Vector2(x + _rng.randf_range(-1, 1), _rng.randf_range(-12, 12)), d), _jit(4.0), 0.5, 0.3, Color("b8a8ff"))

static func _bolt_mesh() -> Mesh:
	return AdventureModels._once("bolt", func():
		var k := MeshKit.new()
		var r := RandomNumberGenerator.new()
		r.seed = 3
		k.paint(Color("d8ccff"), 0.2, 0.0, 1.0)
		var path := []
		for i in 15:
			path.append(Vector3(r.randf_range(-0.9, 0.9), 17.0 - i * 2.4, r.randf_range(-0.3, 0.3)))
		k.tube(path, 0.2, 5)
		for i in [4, 8, 11]:
			var a: Vector3 = path[i]
			k.tube([a, a + Vector3(1.5 - (i % 3) * 1.4, -1.2, 0), a + Vector3(2.0 - (i % 3) * 2.0, -2.8, 0)], [0.13, 0.09, 0.0], 5)
		return k.commit(AdventureModels.mat()))

func _draw_shots() -> void:
	var n := mini(sim.shots.size(), 80)
	for i in n:
		var s: Array = sim.shots[i]
		var p: Vector3 = s[0]
		if sim.flying():
			p = _sky(Vector2(p.x, p.y), p.z)
		var c: Color = s[3].color
		_shots.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * (0.42 if sim.flying() else 0.2)), p))
		_shots.set_instance_color(i, c.lightened(0.5) * 1.6)
		spark(p + _jit(0.1), Vector3.ZERO, 0.6 if sim.flying() else 0.3, 0.35, Color("ff9a3a") if sim.flying() else c.lightened(0.3))
	_shots.visible_instance_count = n

func _draw_guardian(dt: float) -> void:
	var c := Vector3(ValleyMap.ARENA.x, 30.0, ValleyMap.ARENA.y - 12.0)
	var won := sim.step == AdventureSim.Step.DONE
	var rise := smoothstep(0.0, 3.4, sim.boss_t) if sim.boss_mode == "wake" else 1.0
	_guardian.position = c + Vector3(0, -15.0 * (1.0 - rise) + 0.15 * sin(now * 1.1) - (1.6 * smoothstep(0.0, 3.0, _end) if won else 0.0), 0)
	_guardian.rotation = Vector3(0.05 * sin(now * 1.1) + (0.12 if won else 0.0), clampf((sim.boss_hand.x - c.x) * 0.02, -0.3, 0.3) if not won else 0.0, 0)
	_core.visible = not won and sim.boss_mode != "wake"
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var home := c + Vector3(side * 7.6, 1.6 - 14.0 * (1.0 - rise), 5.6)
		var active := (sim.boss_hand.x < ValleyMap.ARENA.x) == (i == 0) and not won
		var to := home
		if active:
			var hand := Vector3(sim.boss_hand.x, 30.0, sim.boss_hand.y)
			match sim.boss_mode:
				"raise":
					var t: float = sim.boss_t / (1.7 * (1.0 - 0.16 * sim.boss_phase))
					to = home.lerp(hand + Vector3(0, 9.5, 0), smoothstep(0.0, 0.7, t)).lerp(hand + Vector3(0, 1.3, 0), smoothstep(0.88, 1.0, t))
					_fists[i].position = to
				"stuck":
					to = hand + Vector3(sin(now * 38.0) * 0.05, 1.3, 0)
		var f: Node3D = _fists[i]
		f.position = f.position.lerp(to, 1.0 - exp(-7.0 * dt)) if now > 0.2 and f.position.y > 5.0 else to
		if active:
			_core.position = f.position + Vector3(0, 1.45, 0.1)
			_core.rotation.y = now
			_core.scale = Vector3.ONE * (0.8 + 0.12 * sin(now * 8.0) * (1.0 if sim.boss_mode == "stuck" else 0.0))
			if sim.boss_mode == "stuck" and _rng.randf() < dt * 22.0:
				spark(_core.position + _jit(0.8), Vector3(0, 2.0, 0), 0.18, 0.6, Color("ff9ae0"))
	for i in _falling.size():
		_falling[i].visible = i < sim.rocks.size()
	for i in mini(sim.rocks.size(), _falling.size()):
		_falling[i].position = Vector3(sim.rocks[i][0].x, 30.6 + 16.0 * sim.rocks[i][1], sim.rocks[i][0].y)
		_falling[i].rotation = Vector3(now * 3.0, i, now * 2.0)

func _ambient(dt: float) -> void:
	if sim.flying() or tour >= 0.0:
		return
	if _rng.randf() < dt * 16.0:
		var p := Vector2(sim.center.x + _rng.randf_range(-24, 24), sim.center.z + _rng.randf_range(-16, 10))
		var lit := p.x < world.bloom
		var y := maxf(ValleyMap.height(p.x, p.y), 0.0) + _rng.randf_range(0.5, 4.0)
		spark(Vector3(p.x, y, p.y), _jit(0.6), 0.09, 3.0, [Color("fff09a"), Color("ffb0dc"), Color("9affd0")][_rng.randi() % 3] if lit else Color(0.5, 0.55, 0.75, 0.6))
	if absf(sim.center.x - ValleyMap.FIRE.x) < 45.0:
		for i in 2:
			if _rng.randf() < dt * 45.0:
				spark(_ground(ValleyMap.FIRE, 0.5) + _jit(0.45), Vector3(0, 2.6, 0), 0.65, 0.75, Color("ff7a1f").lerp(Color("ffd04a"), _rng.randf()), -1.0, 1.0, -0.4, 1.0)

# ---------------------------------------------------------------- efectos

func _jit(r: float) -> Vector3:
	return Vector3(_rng.randf_range(-r, r), _rng.randf_range(-r, r), _rng.randf_range(-r, r))

func spark(p: Vector3, v: Vector3, size: float, life: float, c: Color, gravity := 0.0, drag := 2.0, grow := 0.0, shape := 0.0) -> void:
	var i := _spark_i
	_spark_i = (_spark_i + 1) % SPARKS
	_sparks.set_instance_transform(i, Transform3D(v, Vector3(size, gravity, drag), Vector3.BACK, p))
	_sparks.set_instance_color(i, c)
	_sparks.set_instance_custom_data(i, Color(now, life, grow, shape))

func burst(p: Vector3, count: int, speed: float, size: float, life: float, c: Color, gravity := 6.0) -> void:
	for i in count:
		var d := Vector3(_rng.randfn(), absf(_rng.randfn()) * 0.9, _rng.randfn()).normalized()
		spark(p, d * speed * _rng.randf_range(0.4, 1.0), size * _rng.randf_range(0.6, 1.2), life * _rng.randf_range(0.6, 1.1), c, gravity, 2.5)

func mark(p: Vector3, r: float, life: float, kind: float, c: Color) -> void:
	var i := _mark_i
	_mark_i = (_mark_i + 1) % MARKS
	_marks.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(r, 1, r)), p + Vector3(0, 0.12 + 0.002 * (i % 10), 0)))
	_marks.set_instance_color(i, c)
	_marks.set_instance_custom_data(i, Color(now, life, kind, 0))

func shake(amount: float) -> void:
	_shake = minf(1.2, _shake + amount)

func _event(e: Array) -> void:
	match e[0]:
		"step": refresh()
		"land":
			_nearest(e[1]).squash = 0.22
			mark(e[1], 0.9, 0.35, 0.0, Color(1, 1, 1, 0.3))
		"jump": burst(e[1], 5, 2.5, 0.18, 0.35, Color(0.7, 0.7, 0.6, 0.5), 0.0)
		"bounce":
			mark(e[1], 2.2, 0.5, 0.0, Color("ff8fa8"))
			burst(e[1], 16, 6.0, 0.2, 0.6, Color("ffb0c0"))
		"splash": burst(Vector3(e[1].x, 0.2, e[1].z), 18, 5.0, 0.2, 0.6, Color("c8f6ff"), 12.0)
		"cast":
			_nearest(e[1]).cast = 1.0
			burst(e[1], 5, 3.0, 0.14, 0.3, e[2].lightened(0.4), 0.0)
		"got":
			var c: Color = {"light": Color("ffe27a"), "lantern": Color("ffb14a"), "pearl": Color("ffc8f0"), "song": Color("ff9ad0"), "fruit": Color("ffb13d"), "crystal": Color("ff7ad8")}[e[2]]
			burst(e[1], 46, 8.0, 0.28, 1.1, c, 1.0)
			mark(e[1] - Vector3(0, 0.8, 0), 5.0, 0.8, 0.0, c)
			if e[2] == "lantern":
				for i in ValleyMap.LANTERNS.size():
					if sim.got.has(i) or sim.step > AdventureSim.Step.LANTERNS:
						_light_lantern(i)
			if e[2] == "crystal":
				burst(e[1], 120, 16.0, 0.45, 1.5, c, 4.0)
				shake(0.9)
		"star": burst(e[1], 26, 6.0, 0.22, 0.8, Color("ffe27a"), 2.0)
		"flame": burst(e[1] + Vector3(0, 1.4, 0), 14, 3.0, 0.28, 0.5, Color("ff9a3a"), -2.0)
		"drop": burst(e[1] + Vector3(0, 1.4, 0), 8, 2.0, 0.3, 0.7, Color(0.5, 0.5, 0.6, 0.5), -1.0)
		"butterfly": burst(e[1], 40, 6.0, 0.24, 1.3, [Color("d6a0ff"), Color("8ad0ff"), Color("ffb13d")][_rng.randi() % 3], -1.5)
		"ouch":
			burst(e[1] + Vector3.UP, 14, 6.0, 0.24, 0.4, Color("ff5a5a"))
			shake(0.2)
		"bubble": burst(e[1] + Vector3.UP, 22, 4.0, 0.2, 0.9, Color("bff4ff"), -1.0)
		"pop": burst(e[1] + Vector3.UP, 26, 6.0, 0.2, 0.6, Color("dffaff"))
		"note":
			_pad_glow[e[1]] = 1.0
			var at := _ground(ValleyMap.PADS[e[1]], 0.5)
			mark(at, 3.2, 0.7, 0.0, AdventureModels.NOTES[e[1]])
			for i in 26:
				var a := TAU * i / 26.0
				spark(at + Vector3(cos(a), 0, sin(a)) * 1.1, Vector3(0, _rng.randf_range(3, 8), 0), 0.26, 0.9, AdventureModels.NOTES[e[1]])
		"wrong": burst(e[1] + Vector3.UP, 20, 4.0, 0.3, 0.7, Color(0.45, 0.45, 0.6, 0.7), 5.0)
		"fire": burst(_sky(e[1], sim.dist + 3.4), 4, 4.0, 0.4, 0.25, Color("ff9a3a"), 0.0)
		"ring": burst(_sky(e[1], sim.dist + 6.0), 40, 12.0, 0.35, 0.8, Color("ffe27a"), 0.0)
		"poof": burst(_sky(e[1], e[2]), 46, 11.0, 0.6, 0.9, Color("d8c8ff"), 0.0)
		"bump":
			burst(_sky(e[1], sim.dist + 1.0), 20, 9.0, 0.4, 0.5, Color("ff8a8a"))
			shake(0.45)
		"flap": burst(_sky(e[1], sim.dist), 12, 7.0, 0.3, 0.5, Color(0.9, 0.95, 1.0, 0.6), 0.0)
		"crack":
			burst(e[1], 12, 7.0, 0.24, 0.4, Color("ff9ae0"))
			shake(0.06)
		"boss":
			if e[1] == "raise":
				var hurry := 1.0 - 0.16 * sim.boss_phase
				mark(Vector3(sim.boss_hand.x, 30.05, sim.boss_hand.y), 3.6, 1.7 * hurry, 1.0, Color("ff2f4a"))
			elif e[1] == "stuck":
				var at := Vector3(sim.boss_hand.x, 30.05, sim.boss_hand.y)
				mark(at, 27.0, 2.6, 0.0, Color("ffb46a"))
				burst(at, 50, 13.0, 0.5, 0.7, Color("c8b8a8"), 14.0)
				shake(0.7)
			elif e[1] == "wake":
				shake(1.0)
		"warn_rock": mark(Vector3(e[1].x, 30.05, e[1].y), 2.1, 1.5, 1.0, Color("ff2f4a"))
		"rock":
			burst(Vector3(e[1].x, 30.3, e[1].y), 26, 9.0, 0.45, 0.5, Color("a8a0b8"), 14.0)
			shake(0.25)

func _nearest(p: Vector3) -> Dictionary:
	var best: AdventureSim.Hero = sim.heroes[0]
	for h in sim.heroes:
		if h.p.distance_squared_to(p) < best.p.distance_squared_to(p):
			best = h
	return _bodies[best]

func set_quality(level: int) -> void:
	for b: MeshInstance3D in _plush:
		b.material_override = AdventureLook.plush(level >= 3)

## Lo que se mueve no participa de la luz que rebota: dejaría manchas al pasar.
static func still(n: Node) -> void:
	if n is GeometryInstance3D:
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for c in n.get_children():
		still(c)
