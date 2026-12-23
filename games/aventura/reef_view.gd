## Dibuja el capítulo 2: peces, almejas, medusa farol, mantas, pulpo y cámara bajo el agua.
class_name ReefView
extends AdventureStage

const SCHOOL := 34  # peces de cada cardumen de adorno
const LINKS := 8  # eslabones de cada anguila

var sim: ReefSim
var _corals: Array = []  # [dormido, despierto, luz]
var _fish: Array = []
var _eels: Array = []  # [cabeza, [eslabones], burbuja, [rastro]]
var _wheels: Array = []
var _duos: Array = []  # marcas violetas de las almejas de a dos: [nodo, almeja]
const SHELLS := [Color("ff8a24"), Color("ff5fa8"), Color("5fd04a")]  # mandarina, flamenco, rana
var _clams: Array = []  # [nodo, valva de arriba, lengua]
var _orbs: Array = []
var _jelly := Node3D.new()
var _bell := MeshInstance3D.new()
var _jelly_light := OmniLight3D.new()
var _eyes: Array = []
var _mantas: Array = []  # las que esperan en la orilla del cañón
var _octo := MeshInstance3D.new()
var _heart := MeshInstance3D.new()
var _arm := MeshInstance3D.new()
var _holders: Array = []  # [tentáculo, brote]
var _helmets := {}
var _schools: Array = []  # [MultiMesh, centro, fase]
var _end := 0.0
var _beat := 0.0
var live := Touchy.new(self)

func setup(p_sim: ReefSim, p_world: AdventureWorld) -> void:
	sim = p_sim
	_sim = p_sim
	world = p_world
	focus = sim.center
	_lean_idle = 0.3
	_fire = Color("9fe8ff")
	for h in sim.heroes:
		_add_body(h)
		_helmets[h] = _helmet(_bodies[h].body)
	_setup_route(ReefModels.hoop(), ReefModels.puffer(), func(i: int) -> Mesh: return ReefModels.stack(2.0, 8.0, i % 2))
	var column := 0
	for n in get_children():  # las columnas del cañón llegan del piso al techo
		if n is MeshInstance3D and n.visibility_range_end == 500.0:
			var q: Array = sim.pillars[column]
			n.scale = Vector3(q[2] / 2.0, 6.6, q[2] / 2.0)
			n.position = _sky(Vector2(q[1], -23), q[0])
			column += 1
	for i in ReefMap.CORALS.size():
		var at := ReefMap.at(ReefMap.CORALS[i])
		if ReefMap.CORALS[i].y > 1.5:  # los altos crecen sobre una repisa
			var post := _node(ReefModels.stack(1.2, snappedf(maxf(2.0, ReefMap.CORALS[i].y), 1.0), i % 2), Vector3(at.x, at.y - 0.55 - snappedf(maxf(2.0, ReefMap.CORALS[i].y), 1.0), at.z))
			post.scale = Vector3(0.62, 1.0, 0.62)
		_corals.append([_node(ReefModels.coral_lamp(i, false), at), _node(ReefModels.coral_lamp(i, true), at), null])
		live.add(_corals[i][0], {"r": 1.3, "color": ReefModels.TONES[i % 6]})
		live.add(_corals[i][1], {"ring": false})
	for i in ReefMap.FISH.size():
		_fish.append(_node(ReefModels.fish(i % 4), Vector3.ZERO))
	for e in sim.eels:
		var links := []
		for i in LINKS:
			links.append(_node(ReefModels.eel_link(i / float(LINKS - 1)), e.p))
		var ball := _node(AdventureModels._once("ball", func() -> Mesh:
			var m := SphereMesh.new()
			m.radius = 1.0
			m.height = 2.0
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.get_mesh_arrays())
			return am), e.p)
		ball.material_override = _bubble_mat()
		_eels.append([_node(ReefModels.eel_head(), e.p), links, ball, []])
	for q in ReefMap.WHEELS:
		_wheels.append(_node(ReefModels.wheel(), ReefMap.ground(q, 0.1)))
		live.add(_wheels[-1], {"r": 4.7, "color": Color("7ff5e4"), "soft": 0.3})
	for i in ReefMap.CLAMS.size():
		var root := Node3D.new()
		root.position = ReefMap.ground(ReefMap.CLAMS[i], 0.35)
		root.rotation.y = 0.5 * sin(i * 2.1)
		add_child(root)
		var parts := []
		for q in [ReefModels.shell(false), ReefModels.shell(true), ReefModels.tongue()]:
			var mi := MeshInstance3D.new()
			mi.mesh = q
			root.add_child(mi)
			parts.append(mi)
		parts[1].position.y = 0.05
		_clams.append([root, parts[1], parts[2], parts[0]])
		live.add(root, {"r": 2.2, "soft": 0.6})
		_orbs.append(_node(ReefModels.light_orb(), Vector3.ZERO))
		live.add(_orbs[i], {"r": 1.0, "color": Color("ffe9a0"), "leave": true})
	_bell.mesh = ReefModels.lamp_jelly()
	_bell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # la luz está adentro
	_jelly.add_child(_bell)
	_jelly_light.light_color = Color("bfe8ff")
	_jelly_light.light_energy = 9.0
	_jelly_light.omni_range = 22.0
	_jelly_light.omni_attenuation = 0.9
	_jelly_light.shadow_enabled = true
	_jelly.add_child(_jelly_light)
	add_child(_jelly)
	for i in ReefSim.EYES:
		_eyes.append(_node(ReefModels.eyes(), Vector3.ZERO))
	for i in 3:
		var m := _mount([Color("4f8fe0"), Color("8a6fd8"), Color("3fb8a8")][i])
		m.root.scale = Vector3.ONE * [1.25, 0.9, 0.8][i]
		_mantas.append(m)
	_octo.mesh = ReefModels.octopus()
	add_child(_octo)
	_heart.mesh = AdventureModels.crystal(Color("ff6fd0"))
	add_child(_heart)
	live.add(_heart, {"ring": false})
	_arm.mesh = ReefModels.sweeper()
	add_child(_arm)
	for i in ReefSim.BUDS:
		_holders.append([_node(ReefModels.holder(1.0), Vector3.ZERO), _node(ReefModels.bud(), Vector3.ZERO)])
		live.add(_holders[i][1], {"r": 1.4, "color": Color("ffb45a"), "ground": func(p: Vector3) -> Vector3: return Vector3(p.x, ReefMap.ARENA_Y, p.z)})
	for i in 11:
		_school(i)
	_effects()
	_setup_camera()
	camera.far = 700.0
	refresh()
	still(self)

func _mount(c: Color) -> Dictionary:
	var root := Node3D.new()
	add_child(root)
	var body := MeshInstance3D.new()
	body.mesh = ReefModels.manta_body(c)
	root.add_child(body)
	var wings := []
	for sg in [1.0, -1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(sg * 0.75, 0.05, 0.2)
		pivot.scale.x = sg
		root.add_child(pivot)
		var w := MeshInstance3D.new()
		w.mesh = ReefModels.manta_wing(c)
		pivot.add_child(w)
		wings.append(w)
	return {"root": root, "body": body, "wings": wings}

## La burbuja de luna: casco transparente para respirar.
func _helmet(body: Node3D) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.92
	m.height = 1.84
	n.mesh = m
	n.material_override = _bubble_mat()
	n.position = Vector3(0, 1.30, 0.05)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(n)
	return n

func _school(i: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ReefModels.fish(i % 4)
	mm.instance_count = SCHOOL
	mm.custom_aabb = AABB(Vector3(-100, -60, -100), Vector3(200, 120, 200))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_schools.append([mm, mi, _rng.randf() * TAU])

# ---------------------------------------------------------------- estado de la misión

func refresh() -> void:
	for i in 5:
		if sim.wall() > ReefMap.GATES[i] + 1.0:
			world.open_gate(i, sim.step_time > 1.0 or sim.time < 0.1)
	_octo.visible = sim.step >= ReefSim.Step.GUARDIAN
	if sim.step == ReefSim.Step.CLAMS and _duos.is_empty():  # recién ahora se sortearon
		for i in _clams.size():
			var c: Array = sim.clams[i]
			_clams[i][3].mesh = ReefModels.shell(false, SHELLS[c[3]], 0.45)
			_clams[i][1].mesh = ReefModels.shell(true, SHELLS[c[3]], 0.45)
			if c[4]:
				_clams[i][0].scale = Vector3.ONE * 1.4
				var n := _node(DunesModels.duo(), ReefMap.ground(ReefMap.CLAMS[i] + Vector2(0, 1.2), 0.12))
				n.scale = Vector3.ONE * 1.5
				_duos.append([n, i])
				live.add(n, {"r": 3.4, "pair": true, "ring": false, "soft": 0.0})
				live.pair(_clams[i][0], true)
			else:
				live.pair(_clams[i][0], false, SHELLS[c[3]])

func _wake_coral(i: int) -> void:
	if _corals[i][2] == null:
		_corals[i][2] = world._glow(ReefMap.at(ReefMap.CORALS[i]) + Vector3(0, 1.0, 0.8), ReefModels.TONES[i % 6].lightened(0.3), 3.6, 9.0)

func bloom_goal() -> float:
	var from: float = [8.0, 90.0, 176.0, 248.0, 312.0, 440.0, 480.0, 1472.0, 1900.0][sim.step]
	var to: float = [86.0, 170.0, 244.0, 306.0, 430.0, 480.0, 480.0, 1530.0, 1900.0][sim.step]
	var t := float(sim.done_count()) / sim.goal()
	if sim.step == ReefSim.Step.LAMP:
		t = sim.lamp / ReefMap.lamp_long()
	return lerpf(from, to, clampf(t, 0.0, 1.0))

func place() -> String:
	if sim.flying():
		return "deep" if sim.dist > sim.fly_length * 0.68 and sim.dist < sim.fly_length * 0.95 else "ride"
	if sim.in_arena():
		return "arena"
	var x := sim.center.x
	if tour >= 0.0 or x < 92.0:
		return "reef"
	if x < 176.0:
		return "kelp"
	if x < 248.0:
		return "city"
	if x < 313.0:
		return "garden"
	return "trench" if x < 432.0 else "reef"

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
		world.bloom = 1506.0 + pow(_end, 2.0) * 9.0
	else:
		if absf(world.bloom - want) > 500.0:
			world.bloom = want
		world.bloom = lerpf(world.bloom, want, 1.0 - exp(-0.9 * dt)) if now > 0.2 else want
	world.mood(place(), 1.0 if now < 0.2 else 1.0 - exp(-1.1 * dt))
	world.update(dt, camera.position, reach if sim.step < ReefSim.Step.FLIGHT and tour < 0.0 else 0.0)
	world.trample(sim.heroes)
	world.show_crystal(_end)
	for h in sim.heroes:
		_helmets[h].visible = h.bubble <= 0.0 and h.kind >= 0
		if sim.flying():
			_draw_rider(h, dt, ahead)
		else:
			_draw_hero(h, dt, ahead)
	_spin_stars()
	_draw_route(dt)
	_draw_shots()
	_draw_missions(dt)
	_draw_boss(dt)
	live.after(dt, sim.heroes)
	_draw_schools()
	_ambient(dt)
	_move_camera(dt)

func _move_camera(dt: float) -> void:
	var j := _jolt(dt)
	var slow := _ease(dt)
	if tour >= 0.0:  # baja desde la superficie hasta el arrecife
		var t := smoothstep(0.0, 1.0, tour)
		camera.position = Vector3(lerpf(96.0, 4.0, t), lerpf(26.0, 9.0, t), lerpf(26.0, 19.0, t))
		camera.look_at(Vector3(lerpf(66.0, 2.0, t), lerpf(6.0, 2.5, t), lerpf(-16.0, -2.0, t)))
		world.set_focus(45.0)
		focus = sim.center
		return
	if sim.flying():
		_follow_route(j, slow)
		return
	var box := _crowd()
	var c: Vector3 = box[0]
	var half: Vector3 = box[1]
	var tilt := 0.40  # más baja que en tierra: se ve el azul del fondo
	if sim.in_arena():
		c = Vector3(lerpf(ReefMap.ARENA.x, c.x, 0.25), 4.6, ReefMap.ARENA.y + 1.0)
		reach = lerpf(reach, 30.0, slow)
		tilt = 0.26
	else:
		var least := 21.0 if sim.step == ReefSim.Step.LAMP else (18.0 if sim.step == ReefSim.Step.MANTA else 15.0)
		var wide := 1.6 if sim.step == ReefSim.Step.WHEELS else 1.25  # se reparten: más aire a los costados
		var want := clampf(maxf(maxf(12.5 + half.x * wide, 12.0 + half.z * 1.7 * wide / 1.25), 12.5 + half.y * 2.6), least, 46.0)
		reach = lerpf(reach, want, 1.0 - exp(-(4.0 if want > reach else 1.2) * dt))
		c.x += 1.6 if half.x < 6.0 else 0.0
		c.y += 0.8
		if sim.step == ReefSim.Step.LAMP:
			c = c.lerp(sim.lamp_pos(), 0.4)
	if focus.distance_to(c) > 200.0:
		focus = c
		reach = 30.0 if sim.in_arena() else 16.0
	focus = focus.lerp(c, slow)
	var sway := Vector3(sin(now * 0.37), sin(now * 0.51), 0) * 0.22  # la corriente
	camera.position = focus + Vector3(0, tilt, 1.0).normalized() * reach + sway + j
	var bed := ReefMap.height(camera.position.x, camera.position.z) + 1.2
	camera.position.y = maxf(camera.position.y, bed)
	camera.look_at(focus + Vector3(0, 0.4, 0) + sway * 0.6 + j)
	world.set_focus(reach)

func _draw_missions(dt: float) -> void:
	var corals_on := sim.step == ReefSim.Step.CORALS
	for i in _corals.size():
		var lit := not corals_on or sim.got.has(i)
		_corals[i][0].visible = not lit
		_corals[i][1].visible = lit
		live.show(_corals[i][0], corals_on and not lit)
		if lit and corals_on:
			live.done(_corals[i][1])
		if lit:
			_wake_coral(i)
		elif _rng.randf() < dt * 5.0:
			spark(_corals[i][0].position + _jit(0.6) + Vector3(0, 0.6, 0), Vector3(0, 0.7, 0), 0.12, 1.2, ReefModels.TONES[i % 6])
	# pececitos
	for i in _fish.size():
		var n: Node3D = _fish[i]
		n.visible = sim.step >= ReefSim.Step.FISH and sim.step <= ReefSim.Step.WHEELS
		if not n.visible:
			continue
		var home: bool = sim.step > ReefSim.Step.FISH or sim.fish[i][2]
		var to: Vector3 = sim.fish_home(i) if home else sim.fish[i][0]
		var d := to - n.position
		if d.length() > 6.0:
			n.position = to
		elif d.length() > 0.002:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(d.x, d.z), 1.0 - exp(-7.0 * dt)) + 0.05 * sin(now * 16.0 + i)
			n.position = n.position.lerp(to, 1.0 - exp(-14.0 * dt))
		n.scale = Vector3.ONE * 1.15
		if not home and _rng.randf() < dt * 3.0:
			spark(n.position + _jit(0.3), Vector3(0, 0.9, 0), 0.10, 1.0, Color("ffe9a0"))
	for i in _eels.size():
		_draw_eel(i, dt)
	for i in _wheels.size():
		_wheels[i].mesh = ReefModels.wheel(sim.step == ReefSim.Step.WHEELS and sim.sisters.has(i))
		_wheels[i].rotation.y = -(sim.turns[i] if sim.step == ReefSim.Step.WHEELS else (ReefSim.TURNS if sim.step > ReefSim.Step.WHEELS else 0.0)) * TAU
		live.show(_wheels[i], sim.step == ReefSim.Step.WHEELS and sim.turns[i] < ReefSim.TURNS)
		live.pair(_wheels[i], sim.step == ReefSim.Step.WHEELS and sim.sisters.has(i), Color("7ff5e4"))
		if sim.step == ReefSim.Step.WHEELS and sim.turns[i] >= ReefSim.TURNS:
			live.done(_wheels[i])
		if sim.step == ReefSim.Step.WHEELS and sim.turns[i] < ReefSim.TURNS and _rng.randf() < dt * 16.0:  # huella que muestra para dónde
			var a := now * 1.6 + _rng.randf() * 0.5 + (PI if _rng.randf() < 0.5 else 0.0)
			spark(ReefMap.ground(ReefMap.WHEELS[i], 1.0) + Vector3(cos(a), 0, sin(a)) * 5.0, Vector3(-sin(a), 0.1, cos(a)) * 2.4, 0.2, 0.9, Color("c890ff") if sim.sisters.has(i) else Color("8dfff0"))
	if sim.step == ReefSim.Step.WHEELS:  # un hilo de luz une a las hermanas que faltan
		var left: Array = sim.sisters.filter(func(q): return sim.turns[q] < ReefSim.TURNS)
		for i in left.size() - 1:
			if _rng.randf() < dt * (50.0 if sim.waiting else 25.0):
				var t := _rng.randf()
				var p: Vector2 = ReefMap.WHEELS[left[i]].lerp(ReefMap.WHEELS[left[i + 1]], t)
				spark(ReefMap.ground(p, 1.6 + 1.6 * sin(t * PI)), Vector3(0, 0.2, 0), 0.2, 1.0, Color("ffd27a") if sim.waiting else Color("b878ff"))
	# almejas
	for q in _duos:
		q[0].visible = sim.step == ReefSim.Step.CLAMS and not sim.clams[q[1]][1]
		live.show(q[0], q[0].visible)
	for i in _clams.size():
		var open := 0.12 + 0.05 * sin(now * 1.1 + i)
		if sim.step > ReefSim.Step.CLAMS or (sim.step == ReefSim.Step.CLAMS and sim.clams[i][1]):
			open = 1.05
		elif sim.step == ReefSim.Step.CLAMS and _rng.randf() < dt * 0.8:  # ronca burbujitas
			spark(_clams[i][0].position + Vector3(0, 0.6, 1.2), Vector3(0, 1.6, 0), 0.13, 1.6, Color("d8f6ff"), -0.4, 0.4)
		live.show(_clams[i][0], sim.step == ReefSim.Step.CLAMS and not sim.clams[i][1])
		_clams[i][1].rotation.x = lerpf(_clams[i][1].rotation.x, -open, 1.0 - exp(-7.0 * dt))
		_clams[i][2].visible = _clams[i][1].rotation.x < -0.3
		_orbs[i].visible = sim.step == ReefSim.Step.CLAMS and sim.clams[i][0] == "light" and sim.clams[i][1] and not sim.got.has(i)
		live.show(_orbs[i], _orbs[i].visible)
		if sim.step == ReefSim.Step.CLAMS and sim.got.has(i):
			live.done(_orbs[i])
			_orbs[i].visible = live.leaving(_orbs[i])
		elif _orbs[i].visible:
			_orbs[i].position = sim.clams[i][2]
			_orbs[i].rotation = Vector3(now, now * 1.7, 0)
			if _rng.randf() < dt * 20.0:
				spark(sim.clams[i][2] + _jit(0.4), Vector3(0, 0.5, 0), 0.16, 0.8, Color("ffe9a0"))
	# medusa farol
	_jelly.visible = sim.step >= ReefSim.Step.CLAMS and sim.step <= ReefSim.Step.MANTA
	if _jelly.visible:
		var to := sim.lamp_pos() if sim.step == ReefSim.Step.LAMP else ReefMap.ground(ReefMap.lamp_at(0.0 if sim.step < ReefSim.Step.LAMP else 999.0), 4.6)
		_beat += dt * (3.4 if sim.lamp_on else 1.6)
		var beat := sin(_beat)
		_jelly.position = to + Vector3(0, 0.25 * beat, 0)
		_bell.scale = Vector3(1.0, 1.0 - 0.07 * beat, 1.0)
		_bell.set_instance_shader_parameter("beat", Vector3(_beat + 0.001, 0, 0))
		_jelly_light.light_energy = (15.0 + beat) if sim.step == ReefSim.Step.LAMP else 3.0
		if _rng.randf() < dt * 10.0:
			spark(to + _jit(1.8), Vector3(0, -0.5, 0), 0.10, 2.0, Color("bfeaff"), 0.0, 0.3)
	for i in _eyes.size():
		var n: Node3D = _eyes[i]
		n.visible = sim.step == ReefSim.Step.LAMP and fmod(now * 0.31 + i * 0.37, 1.0) > 0.08  # parpadean
		if n.visible:
			n.position = n.position.lerp(sim.eye(i), 1.0 - exp(-1.6 * dt)) if n.position.distance_to(sim.eye(i)) < 12.0 else sim.eye(i)
			n.look_at(camera.position, Vector3.UP, true)
			n.scale = Vector3.ONE * (1.3 + 0.4 * sin(i * 3.0))
	for i in _mantas.size():
		var m: Dictionary = _mantas[i]
		m.root.visible = sim.step >= ReefSim.Step.LAMP and sim.step <= ReefSim.Step.MANTA
		var a := now * 0.22 + i * 2.1
		var near := smoothstep(0.0, 3.0, sim.step_time) if sim.step == ReefSim.Step.MANTA else 0.0
		m.root.position = ReefMap.ground(ReefMap.MANTA, lerpf(7.5, [4.6, 6.2, 7.4][i], near) + 0.4 * sin(now * 0.8 + i)) + Vector3(cos(a), 0, sin(a)) * ([1.0, 6.5, 8.0][i]) + Vector3(0, 0, -5.0 if i == 0 else 0.0)
		m.root.rotation = Vector3(0, -a, 0.12 * sin(now * 0.7 + i))
		for w in [m.body] + m.wings:
			w.set_instance_shader_parameter("beat", Vector3(now * 2.1 + i, 0, 0))
			w.set_instance_shader_parameter("pose", Vector4(0.55, 0, 0, 0))

## Cuerpo que sigue el rastro de la cabeza.
func _draw_eel(i: int, dt: float) -> void:
	var e: ReefSim.Eel = sim.eels[i]
	var q: Array = _eels[i]
	var on := sim.step == ReefSim.Step.FISH
	q[0].visible = on
	q[2].visible = on and e.away > 0.0
	for n in q[1]:
		n.visible = on
	if not on:
		return
	var trail: Array = q[3]
	var last: Vector3 = trail[0] if not trail.is_empty() else e.p - Vector3(0, 0, 0.1)
	var d := e.p - last
	if trail.is_empty():
		for k in LINKS + 1:
			trail.append(e.p - Vector3(0, 0, 0.72 * k))
	trail[0] = e.p
	if d.length() > 0.004:
		var flat := Vector2(d.x, d.z)
		q[0].rotation.y = lerp_angle(q[0].rotation.y, atan2(flat.x, flat.y), 1.0 - exp(-8.0 * dt))
		q[0].rotation.x = lerp_angle(q[0].rotation.x, -atan2(d.y, maxf(0.01, flat.length())) * 0.5, 1.0 - exp(-5.0 * dt))
	q[0].position = e.p
	for k in range(1, LINKS + 1):  # cada tramo queda a su distancia del anterior
		var back: Vector3 = trail[k] - trail[k - 1]
		trail[k] = trail[k - 1] + (back.normalized() if back.length() > 0.001 else Vector3.BACK) * 0.68
		var n: Node3D = q[1][k - 1]
		var side := Vector3(-back.z, 0, back.x).normalized() * 0.14 * sin(now * 7.0 - k * 0.9)
		n.position = trail[k] + side
		var ahead: Vector3 = trail[k - 1] - trail[k]
		if ahead.length() > 0.01 and absf(ahead.normalized().y) < 0.98:
			n.look_at(n.position + ahead, Vector3.UP, true)
	if e.away > 0.0:
		q[2].position = trail[3]
		q[2].scale = Vector3.ONE * (2.4 + 0.1 * sin(now * 4.0))
	elif _rng.randf() < dt * 12.0:
		var p: Vector3 = trail[_rng.randi() % LINKS]
		spark(p + _jit(0.4), _jit(2.0), 0.16, 0.22, Color("ffe45c"))

func _draw_boss(dt: float) -> void:
	var c := Vector3(sim.boss_at().x, ReefMap.ARENA_Y, sim.boss_at().y)
	var on := sim.in_arena()
	_octo.visible = on
	var won := sim.won()
	var rise := smoothstep(0.0, 3.6, sim.boss_t) if sim.boss_mode == "wake" else 1.0
	_octo.position = c + Vector3(0, -14.0 * (1.0 - rise) - (1.4 * smoothstep(0.0, 3.0, _end) if won else 0.0), 0)
	var breath := 0.018 * sin(now * 1.6)
	_octo.scale = Vector3(1.0 + breath, 1.0 - breath, 1.0 + breath)
	_octo.rotation.x = 0.10 * smoothstep(0.0, 2.0, _end) if won else 0.0
	_heart.visible = on and not won and sim.boss_mode != "wake"
	_heart.position = sim.heart() - Vector3(0, 0.9, 0)
	_heart.rotation.y = now * 0.8
	var open := sim.boss_mode == "open"
	live.show(_heart, open)
	live.fill(_heart, 1.0 if open else 0.0)
	_heart.scale = _heart.scale.lerp(Vector3.ONE * (1.25 if open else 0.35), 1.0 - exp(-6.0 * dt))
	if open and _rng.randf() < dt * 26.0:
		spark(sim.heart() + _jit(1.2), Vector3(0, 1.6, 0), 0.2, 0.7, Color("ff9ae0"))
	for i in _holders.size():
		var alive: bool = on and i < sim.buds.size() and sim.boss_mode in ["guard", "open"]
		_holders[i][0].visible = alive
		_holders[i][1].visible = alive and sim.buds[i][1]
		live.show(_holders[i][1], _holders[i][1].visible)
		if not alive:
			continue
		var at: Vector3 = sim.buds[i][0]
		var high := at.y - ReefMap.ARENA_Y
		_holders[i][0].mesh = ReefModels.holder(high)
		_holders[i][0].position = Vector3(at.x, ReefMap.ARENA_Y - (0.0 if sim.buds[i][1] else minf(high * 0.6, 3.0)), at.z)
		_holders[i][0].rotation.z = 0.05 * sin(now * 1.3 + i)
		_holders[i][1].position = at + Vector3(0.05 * high * sin(now * 1.3 + i) * -1.0, -0.4, 0)
		_holders[i][1].scale = Vector3.ONE * (0.95 + 0.07 * sin(now * 5.0 + i)) * minf(1.0, 0.2 + sim.boss_t)
		if sim.buds[i][1] and _rng.randf() < dt * 6.0:
			spark(at + _jit(0.8), Vector3(0, 0.8, 0), 0.15, 0.9, Color("ffc86a"))
	_arm.visible = on and not sim.sweep.is_empty()
	if _arm.visible:
		var a: float = sim.sweep_angle()
		var y := 6.0 if sim.sweep[2] else 1.3
		var ready := smoothstep(-1.7, -0.6, sim.sweep[0])
		_arm.position = c + Vector3(0, lerpf(-6.0, y, ready), 0)
		_arm.rotation = Vector3(0, PI * 0.5 - a, 0)
		_arm.scale = Vector3(1, 1, 1) * lerpf(0.4, 1.0, ready)
		if sim.sweep[0] > 0.0:
			var dir := Vector3(cos(a), 0, sin(a))
			for i in 3:
				if _rng.randf() < dt * 40.0:
					spark(c + dir * _rng.randf_range(6, 32) + Vector3(0, y, 0) + _jit(0.8), Vector3(0, 0.8, 0), 0.24, 0.7, Color("d8f6ff"), -0.5)

func _draw_schools() -> void:
	for s in _schools.size():
		var q: Array = _schools[s]
		var t: float = now * 0.16 + q[2]
		var c: Vector3
		if sim.flying():
			c = _sky(Vector2(sin(t * 2.0) * 20.0 + (s % 3 - 1) * 14.0, sin(t * 3.1) * 7.0 - 2.0), floorf((sim.dist + 40.0 - s * 26.0) / 286.0 + 1.0) * 286.0 + s * 26.0 - 40.0)
		elif sim.in_arena():
			c = Vector3(ReefMap.ARENA.x, 9.0 + s % 5 * 2.0, -8.0) + Vector3(cos(t), 0, sin(t)) * (24.0 + s * 1.4)
		else:
			c = Vector3(sim.center.x + cos(t) * (14.0 + s * 2.0), 8.0 + s % 4 * 2.6, -13.0 + sin(t * 1.3) * 8.0)
			c.y += ReefMap.height(c.x, c.z)
		q[1].visible = s % 3 == 0 if place() == "trench" else true
		q[1].position = c
		var ahead := Vector3(-sin(t), 0.12 * sin(t * 3.0), cos(t)) * signf(1.0)
		if sim.flying():
			ahead = Vector3(cos(t * 2.0) * 0.6, 0.1, -1.0)
		var basis := Basis.looking_at(ahead.normalized(), Vector3.UP, true)
		var mm: MultiMesh = q[0]
		for i in SCHOOL:
			var a := i * 2.4
			var r := 0.5 * sqrt(i)
			var p := basis * Vector3(cos(a) * r, sin(a) * r * 0.6, 0.7 * sin(i * 1.7) * r)
			p += Vector3(sin(now * 1.3 + i), cos(now * 1.1 + i * 2.0), sin(now * 0.9 + i * 3.0)) * 0.16
			var wag := Basis(Vector3.UP, 0.06 * sin(now * 3.0 + i * 1.9))
			mm.set_instance_transform(i, Transform3D((basis * wag).scaled(Vector3.ONE * (0.55 + 0.2 * sin(i * 2.3))), p))

func _ambient(dt: float) -> void:
	if sim.flying() or tour >= 0.0:
		return
	for i in 2:
		if _rng.randf() < dt * 14.0:  # polvo que flota
			var p := Vector2(sim.center.x + _rng.randf_range(-26, 26), sim.center.z + _rng.randf_range(-18, 12))
			var lit := p.x < world.bloom
			spark(ReefMap.ground(p, _rng.randf_range(0.5, 9.0)), _jit(0.5), 0.06, 4.0, Color("c8fff0") if lit else Color(0.5, 0.6, 0.8, 0.6), 0.0, 0.3)
	if _rng.randf() < dt * 5.0:  # hilera de burbujas del fondo
		var p := ReefMap.ground(Vector2(floorf(sim.center.x / 9.0) * 9.0 + (_rng.randi() % 5 - 2) * 9.0, -9.0 + 4.0 * sin(floorf(sim.center.x / 9.0))), 0.2)
		for i in 5:
			spark(p + _jit(0.25) + Vector3(0, i * 0.5, 0), Vector3(0, 2.6, 0), _rng.randf_range(0.08, 0.18), 3.2, Color("c8f4ff"), -0.3, 0.25)

## Responde lo que esté más cerca de donde pasó.
func _nudge(at: Vector3, power: float) -> void:
	var n := live.close_by(at, 3.5)
	if n != null:
		live.touch(n, power)

func _event(e: Array) -> void:
	super._event(e)
	match e[0]:
		"step": refresh()
		"got":
			var c: Color = {"coral": Color("ffb0d0"), "fish": Color("ffe08a"), "wheel": Color("8dfff0"), "clam": Color("fff0b0"), "lamp": Color("bfe8ff"), "heart": Color("ff7ad8")}[e[2]]
			burst(e[1], 46, 8.0, 0.28, 1.2, c, -0.6)
			mark(e[1] - Vector3(0, 0.8, 0), 5.0, 0.8, 0.0, c)
			if e[2] == "heart":
				burst(e[1], 120, 16.0, 0.45, 1.5, c, -1.0)
				shake(0.9)
		"follow": burst(e[1], 12, 3.0, 0.16, 0.6, Color("ffe08a"), -1.0)
		"trapped": burst(e[1], 26, 5.0, 0.22, 0.8, Color("c8f4ff"), -2.0)
		"knock":
			burst(e[1], 26, 5.0, 0.24, 0.7, Color("b878ff"), -1.0)
			mark(e[1] - Vector3(0, 1.0, 0), 3.4, ReefSim.PAIR_TIME, 1.0, Color("b878ff"))
			_nudge(e[1], 0.9)
		"tick":
			live.touch(_wheels[e[1]], 0.5)
			burst(ReefMap.ground(ReefMap.WHEELS[e[1]], 1.6), 8, 5.0, 0.16, 0.5, Color("ffe08a"), 0.0)
		"clam":
			_nudge(e[1], 1.2)
			burst(e[1] + Vector3(0, 0.6, 0), 40 if e[2] == "puff" else 20, 7.0 if e[2] == "puff" else 4.0, 0.24, 1.2, Color("d8f6ff"), -3.0)
		"bubble": burst(e[1] + Vector3.UP, 22, 4.0, 0.2, 0.9, Color("bff4ff"), -1.0)
		"pop": burst(e[1] + Vector3.UP, 26, 6.0, 0.2, 0.6, Color("dffaff"))
		"crack":
			_nudge(e[1], 1.0)
			burst(e[1], 12, 7.0, 0.24, 0.4, Color("ff9ae0") if sim.boss_mode == "open" else Color("ffc86a"))
			shake(0.05)
		"bud":
			burst(e[1], 50, 9.0, 0.32, 0.9, Color("ffb04a"), -1.0)
			shake(0.2)
		"boss":
			if e[1] == "wake":
				shake(1.0)
			elif e[1] == "open":
				burst(sim.heart(), 60, 10.0, 0.4, 1.0, Color("ff9ae0"), 0.0)
		"warn_sweep":  # la franja del piso dice por dónde pasa; el color, si es alto o bajo
			var c: Color = Color("ff5a5a") if not e[1] else Color("ffb030")
			var from := Vector3(sim.boss_at().x, ReefMap.ARENA_Y + (4.4 if e[1] else 0.1), sim.boss_at().y)
			for i in 26:
				var a := PI * 0.5 + lerpf(-1.1, 1.1, i / 25.0)
				for r in [14.0, 21.0, 28.0]:
					spark(from + Vector3(cos(a), 0, sin(a)) * r, Vector3(0, 0.5, 0), 0.5, 1.6, c, 0.0, 1.0)
		"warn_ink": mark(Vector3(e[1].x, ReefMap.ARENA_Y + 0.05, e[1].y), 2.5, e[2], 1.0, Color("a040ff"))
		"ink":
			for i in 5:
				burst(Vector3(e[1].x, ReefMap.ARENA_Y + 0.4 + i * 1.6, e[1].y), 12, 6.0, 0.6, 0.8, Color("9a50ff"), 0.0)
			shake(0.2)
