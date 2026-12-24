## Dibuja el capítulo 1: criaturas, objetos de cada misión, guardián y cámara.
class_name AdventureView
extends AdventureStage

var sim: AdventureSim
var _things: Array = []  # objetos de la misión actual
var _shadows: Array = []
var _jellies: Array = []
var _bflies: Array = []  # [nodo, ala, ala, centro, fase]
var _turtle := MeshInstance3D.new()
var _nest: Array = []  # dragones que duermen en el nido
var _guardian := MeshInstance3D.new()
var _fists: Array = []
var _core := MeshInstance3D.new()  # cristal del puño
var _falling: Array = []  # piedras del guardián
var _duos: Array = []  # marca violeta de los faroles que se prenden de a dos: [nodo, farol]
var _pads: Array = []
var _pad_glow := PackedFloat32Array([0, 0, 0, 0, 0])
var _flash := 0.0
var _end := 0.0
var _done_t := 0.0
var live := Touchy.new(self)  # lo que se toca: aro que lo señala, se despereza, responde y festeja

func setup(p_sim: AdventureSim, p_world: AdventureWorld) -> void:
	sim = p_sim
	_sim = p_sim
	world = p_world
	_crew.fill_with(Color(0.20, 0.21, 0.26))
	focus = sim.center
	for h in sim.heroes:
		_add_body(h)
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
	live.add(_core, {"r": 1.5, "color": Color("ff9ae0"), "ring": false})
	for i in 12:
		_falling.append(_node(_stone(), Vector3.ZERO))
		_falling[i].visible = false
	for i in 5:
		_pads.append(_node(Relics.pad(i), _ground(ValleyMap.PADS[i])))
		live.add(_pads[i], {"r": 1.9, "color": AdventureModels.NOTES[i]})
	_setup_route(AdventureModels.hoop(), AdventureModels.storm(), func(i: int) -> Mesh: return AdventureWorld.spire(i % 4))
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
	_setup_camera()
	refresh()
	still(self)

func _ground(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, ValleyMap.height(p.x, p.y) + lift, p.y)

static func _stone() -> Mesh:
	return AdventureModels._once("stone", func():
		var k := MeshKit.new()
		AdventureModels._rock(k, Vector3.ZERO, Vector3(1.1, 0.9, 1.0), 0.05)
		return k.commit(AdventureLook.rocky()))

# ---------------------------------------------------------------- estado de la misión

## Crea los objetos de la misión actual y deja el mundo como corresponde a lo ya logrado.
func refresh() -> void:
	for n in _things:
		live.retire(n)
	_things = []
	for q in _duos:
		live.retire(q[0])
	_duos = []
	if sim.step == AdventureSim.Step.LANTERNS:
		for i in sim.twins:
			_duos.append([_node(DunesModels.duo(), sim.spot(ValleyMap.LANTERNS, i) - Vector3(0, 0.72, 0)), i])
			live.add(_duos[-1][0], {"r": 2.6, "pair": true, "ring": false, "soft": 0.0})
	var list: Array = {0: ValleyMap.LIGHTS, 1: ValleyMap.LANTERNS, 3: ValleyMap.PEARLS, 5: ValleyMap.FRUITS}.get(sim.step, [])
	for i in list.size():
		var at := sim.spot(list, i)
		match sim.step:
			0:
				_things.append(_node(Relics.wisp(), at))
				_things[-1].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # es una luz
			1: _things.append(_node(AdventureModels.lantern(false), at - Vector3(0, 0.9, 0)))
			3: _things.append(_node(AdventureModels.pearl(), at - Vector3(0, 0.7, 0)))
			5: _things.append(_node(AdventureModels.fruit(sim.fruit_kind[i]), at - Vector3(0, 0.6, 0)))
		if _things.size() > i:
			_touchable(i, at)
	if sim.step > AdventureSim.Step.LANTERNS and _done_lanterns.is_empty():
		for i in ValleyMap.LANTERNS.size():
			_light_lantern(i)
	for i in 4:
		if sim.wall() > ValleyMap.GATES[i] + 1.0:
			world.open_gate(i, sim.step_time > 1.0 or sim.time < 0.1)
	_guardian.visible = sim.step >= AdventureSim.Step.GUARDIAN

## Cada cosa por tocar tiene su aro en el piso. Los faroles de a dos ya tienen su marca violeta.
func _touchable(i: int, at: Vector3) -> void:
	var ground := Vector3(at.x, ValleyMap.height(at.x, at.z), at.z)
	for q in ValleyMap.near(at.x):  # si está arriba de algo, el aro va ahí
		if q[0].distance_to(Vector2(at.x, at.z)) < q[1]:
			ground.y = maxf(ground.y, minf(at.y - 0.4, ground.y + q[2]))
	var here := func(_p: Vector3) -> Vector3: return ground
	match sim.step:
		0: live.add(_things[i], {"r": 1.0, "color": Color("ffe27a"), "ground": here, "leave": true})
		1: live.add(_things[i], {"r": 1.5, "color": Color("ffc070"), "ground": here, "soft": 0.35, "ring": not sim.twins.has(i)})
		3: live.add(_things[i], {"r": 1.4, "color": Color("ffb8e8"), "ground": here, "leave": true})
		5: live.add(_things[i], {"r": 1.1, "color": [Color("ff7a60"), Color("6fb4ff"), Color("ffe25a")][sim.fruit_kind[i]], "ground": here, "leave": true})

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
	live.before()
	_spark_mat.set_shader_parameter("now", now)
	_mark_mat.set_shader_parameter("now", now)
	for e in sim.events:
		_event(e)
	sim.events.clear()
	var ahead := _ahead()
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
		place = "storm" if sim.dist > sim.fly_length * 0.7 and sim.dist < sim.fly_length * 0.94 else "sky"
	elif sim.step >= AdventureSim.Step.GUARDIAN:
		place = "arena"
	elif sim.center.x > 88.0 and sim.center.x < 200.0 and tour < 0.0:
		place = "forest"
	world.mood(place, 1.0 if now < 0.2 else 1.0 - exp(-1.2 * dt))
	world.update(dt, camera.position, reach if sim.step < AdventureSim.Step.FLIGHT and tour < 0.0 else 0.0)
	world.trample(sim.heroes)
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
	live.after(dt, sim.heroes)
	_ambient(dt)
	_move_camera(dt)

func _move_camera(dt: float) -> void:
	var j := _jolt(dt)
	var slow := _ease(dt)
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
		_follow_route(j, slow)
		return
	var box := _crowd()
	var c: Vector3 = box[0]
	var half: Vector3 = box[1]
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

func _draw_things(dt: float) -> void:
	for i in _things.size():
		var n: Node3D = _things[i]
		var on := not sim.got.has(i)
		live.show(n, on)
		if not on:
			live.done(n)
		var stay := on or live.leaving(n)
		match sim.step:
			0:
				n.visible = stay
				n.position = sim.spot(ValleyMap.LIGHTS, i) + Vector3(sin(now * 1.1 + i) * 0.4, 0.35 + 0.25 * sin(now * 2.0 + i), cos(now * 0.9 + i) * 0.4)
				n.rotation.y = now * 1.5
				if on and _rng.randf() < dt * 9.0:
					spark(n.position + _jit(0.4), Vector3(0, 0.7, 0), 0.14, 1.1, Color("ffe27a"))
			1:
				n.visible = on
				if on and sim.half.has(i):  # una llama sola: se va achicando
					var left: float = sim.half[i] / AdventureSim.TWIN_TIME
					if _rng.randf() < dt * 60.0:
						spark(n.position + Vector3(0, 2.35, 0) + _jit(0.2), Vector3(0, 1.6, 0), 0.25 + 0.45 * left, 0.6, Color("c890ff").lerp(Color("ffb060"), _rng.randf()), -1.0, 1.0, -0.2, 1.0)
				elif on and sim.twins.has(i) and _rng.randf() < dt * 8.0:
					spark(n.position + Vector3(0, 2.4, 0) + _jit(0.5), Vector3(0, 0.7, 0), 0.14, 1.1, Color("b878ff"))
			3:
				n.visible = stay
				if on and _rng.randf() < dt * 3.0:
					spark(n.position + Vector3(0, 0.6, 0) + _jit(0.3), Vector3(0, 1.1, 0), 0.10, 2.0, Color("ffd8f4"), 0.0, 0.2)
			5:
				n.visible = stay
				n.rotation.y = now
				n.position.y = sim.spot(ValleyMap.FRUITS, i).y - 0.6 + 0.12 * sin(now * 2.0 + i)
				if on and _rng.randf() < dt * 5.0:
					spark(n.position + _jit(0.6) + Vector3(0, 0.6, 0), Vector3(0, 0.6, 0), 0.12, 0.9, [Color("ff7a60"), Color("6fb4ff"), Color("ffe25a")][sim.fruit_kind[i]])
	for q in _duos:
		q[0].visible = not sim.got.has(q[1])
		live.show(q[0], q[0].visible)
	_spin_stars()
	for i in 5:
		_pad_glow[i] = maxf(0.0, _pad_glow[i] - dt * 1.7)
		live.show(_pads[i], sim.step == AdventureSim.Step.SONG)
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
			_jellies[i].scale = Vector3(1.0, 1.0 - 0.10 * beat, 1.0)
			_jellies[i].set_instance_shader_parameter("beat", Vector3(now * 2.4 + i * 1.7 + 0.001, 0, 0))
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
		d.body.set_instance_shader_parameter("beat", Vector3(now * (3.2 if up else 1.1) + i, 0, 0))  # respira y mueve la cola
		d.body.set_instance_shader_parameter("hang", Vector3(0.10 * sin(now * 0.6 + i), 0, 0))
		for w in d.wings:
			w.rotation.z = lerpf(w.rotation.z, 0.35 + 0.35 * sin(now * 5.0 + i) if up else -0.35 + 0.03 * sin(now * 1.2 + i), 1.0 - exp(-4.0 * dt))
		if not up and _rng.randf() < dt * 1.2:
			spark(d.root.position + Vector3(0, 1.6, 0), Vector3(0.4, 0.9, 0), 0.22, 1.8, Color(0.6, 0.75, 1.0, 0.5), 0.0, 0.3, 0.8)
	_draw_route(dt)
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
			_core.scale = Vector3.ONE * 0.8
			live.show(_core, sim.boss_mode == "stuck")
			live.fill(_core, 0.25 + 0.75 * float(sim.boss_mode == "stuck"))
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
		spark(Vector3(p.x, y, p.y), Vector3(1.3, 0.25, 0.3) + _jit(0.6), 0.09, 3.6, [Color("fff09a"), Color("ffb0dc"), Color("9affd0")][_rng.randi() % 3] if lit else Color(0.5, 0.55, 0.75, 0.6))
	if absf(sim.center.x - ValleyMap.FIRE.x) < 45.0:
		for i in 2:
			if _rng.randf() < dt * 45.0:
				spark(_ground(ValleyMap.FIRE, 0.5) + _jit(0.45), Vector3(0, 2.6, 0), 0.65, 0.75, Color("ff7a1f").lerp(Color("ffd04a"), _rng.randf()), -1.0, 1.0, -0.4, 1.0)

func _event(e: Array) -> void:
	super._event(e)
	match e[0]:
		"step": refresh()
		"splash": burst(Vector3(e[1].x, 0.2, e[1].z), 18, 5.0, 0.2, 0.6, Color("c8f6ff"), 12.0)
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
		"half":
			burst(e[1], 26, 4.0, 0.28, 0.8, Color("b878ff"), -1.0)
			for q in [live.close_by(e[1], 3.5)]:
				if q != null:
					live.touch(q, 0.8)
			mark(e[1] - Vector3(0, 2.3, 0), 3.4, AdventureSim.TWIN_TIME, 1.0, Color("b878ff"))
		"fade": burst(e[1], 20, 2.0, 0.4, 1.2, Color(0.5, 0.5, 0.65, 0.7), -1.0)
		"sneeze": burst(e[1], 46, 9.0, 0.35, 0.8, Color("bfe0ff"), 1.0)
		"flame": burst(e[1] + Vector3(0, 1.4, 0), 14, 3.0, 0.28, 0.5, Color("ff9a3a"), -2.0)
		"butterfly": burst(e[1], 40, 6.0, 0.24, 1.3, [Color("d6a0ff"), Color("8ad0ff"), Color("ffb13d")][_rng.randi() % 3], -1.5)
		"note":
			_pad_glow[e[1]] = 1.0
			live.touch(_pads[e[1]], 1.3)
			var at := _ground(ValleyMap.PADS[e[1]], 0.5)
			mark(at, 3.2, 0.7, 0.0, AdventureModels.NOTES[e[1]])
			for i in 26:
				var a := TAU * i / 26.0
				spark(at + Vector3(cos(a), 0, sin(a)) * 1.1, Vector3(0, _rng.randf_range(3, 8), 0), 0.26, 0.9, AdventureModels.NOTES[e[1]])
		"wrong": burst(e[1] + Vector3.UP, 20, 4.0, 0.3, 0.7, Color(0.45, 0.45, 0.6, 0.7), 5.0)
		"crack":
			burst(e[1], 12, 7.0, 0.24, 0.4, Color("ff9ae0"))
			live.touch(_core, 1.0)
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

