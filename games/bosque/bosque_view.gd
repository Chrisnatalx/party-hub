## Dibuja lo que pasa en BosqueSim: personajes, bichos, disparos, chispas, marcas y cámara.
class_name BosqueView
extends Node3D

const SPARKS := 2600
const MARKS := 72
const ZAPS := 120
const ORBS := 180
const SHOTS := 420

var sim: BosqueSim
var camera := Camera3D.new()
var now := 0.0
var _bodies := {}  # Hero -> {root, body, arm, feet, blades, walk, tip}
var _bugs: Array[MultiMesh] = []
var _sparks: MultiMesh
var _marks: MultiMesh
var _zaps: MultiMesh
var _zap_end := PackedFloat32Array()
var _shots: MultiMesh
var _moons: MultiMesh
var _orbs: MultiMesh
var _spark_i := 0
var _mark_i := 0
var _zap_i := 0
var _spark_mat: ShaderMaterial
var _mark_mat: ShaderMaterial
var _shake := 0.0
var _focus := Vector2.ZERO
var _rng := RandomNumberGenerator.new()

func setup(p_sim: BosqueSim) -> void:
	sim = p_sim
	_focus = sim.light
	for h in sim.heroes:
		_add_body(h)
	for k in BosqueSim.BUGS.size():
		var mm := _multi(BosqueModels.bug(k), BosqueSim.MAX_BUGS if k != BosqueSim.Bug.BOSS else 1, false, true)
		_bugs.append(mm)
	_spark_mat = _shader("spark")
	_mark_mat = _shader("mark")
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_sparks = _multi(q, SPARKS, true, true, _spark_mat, false)
	var flat := PlaneMesh.new()
	flat.size = Vector2(2, 2)
	_marks = _multi(flat, MARKS, true, true, _mark_mat, false)
	for mm in [_sparks, _marks]:
		for i in mm.instance_count:
			mm.set_instance_custom_data(i, Color(-99, 0.01, 0, 0))
		mm.visible_instance_count = -1
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 10
	ball.rings = 6
	_shots = _multi(ball, SHOTS, true, false, _glow_mat(), false)
	_orbs = _multi(ball, ORBS, true, false, _glow_mat(), false)
	_moons = _multi(BosqueModels.moon(), 60, false, false, null, false)
	var box := BoxMesh.new()
	box.size = Vector3(1, 1, 1)
	_zaps = _multi(box, ZAPS, true, false, _glow_mat(), false)
	_zap_end.resize(ZAPS)
	_zaps.visible_instance_count = -1
	for i in ZAPS:
		_zaps.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))
	camera.fov = 47.0
	camera.near = 1.0
	camera.far = 140.0
	add_child(camera)
	camera.make_current()

func _shader(file: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(BosqueModels.DIR + file + ".gdshader")
	return m

func _glow_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	return m

func _multi(m: Mesh, count: int, colors: bool, custom: bool, mat: Material = null, shadow := true) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.use_custom_data = custom
	mm.mesh = m
	mm.instance_count = count
	mm.visible_instance_count = 0
	mm.custom_aabb = AABB(Vector3(-400, -10, -400), Vector3(1000, 60, 800))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm

func _add_body(h: BosqueSim.Hero) -> void:
	var root := Node3D.new()
	add_child(root)
	var body := MeshInstance3D.new()
	body.mesh = BosqueModels.hero(h.kind, h.color)
	root.add_child(body)
	var arm := Node3D.new()
	arm.position = Vector3(0.55, 0.78, 0.2)
	body.add_child(arm)
	var w := MeshInstance3D.new()
	w.mesh = BosqueModels.weapon(h.kind)
	arm.add_child(w)
	var feet := []
	for sg in [-1.0, 1.0]:
		var f := MeshInstance3D.new()
		f.mesh = BosqueModels.foot(h.color)
		f.position.x = sg * 0.25
		root.add_child(f)
		feet.append(f)
	var blades := []
	if h.kind == 7:
		for i in 3:
			var b := MeshInstance3D.new()
			b.mesh = BosqueModels.blade()
			add_child(b)
			blades.append(b)
	root.scale = Vector3.ONE * 1.3
	_bodies[h] = {"root": root, "body": body, "arm": arm, "feet": feet, "blades": blades, "walk": 0.0, "yaw": 0.0, "fall": 0.0}

static func v3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)

# ---------------------------------------------------------------- cada cuadro

func draw(dt: float) -> void:
	now += dt
	_spark_mat.set_shader_parameter("now", now)
	_mark_mat.set_shader_parameter("now", now)
	var ahead := Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second if is_inside_tree() else 0.0
	for e in sim.events:
		_event(e)
	sim.events.clear()
	for h in sim.heroes:
		_draw_hero(h, dt, ahead)
	_draw_bugs(ahead)
	_draw_shots(ahead)
	_draw_zaps()
	_ambient(dt)
	_move_camera(dt)

func _move_camera(dt: float) -> void:
	_shake = maxf(0.0, _shake - dt * 1.8)
	var mid := Vector2.ZERO
	var up := sim.standing()
	for h in up:
		mid += h.p - sim.light
	var want := sim.light + (mid / maxf(1.0, up.size())) * 0.22
	_focus = _focus.lerp(want, 1.0 - exp(-3.0 * dt))
	var j := Vector3(sin(now * 61.0), sin(now * 53.0), 0) * _shake * _shake * 0.55
	var back := 1.12 if sim.boss_on else 1.0
	camera.position = v3(_focus) + Vector3(0, 18.6, 18.8) * back + j
	camera.look_at(v3(_focus) + Vector3(0, 0, 0.5) + j)

func _draw_hero(h: BosqueSim.Hero, dt: float, ahead: float) -> void:
	var b: Dictionary = _bodies[h]
	var p := h.p + h.v * ahead
	b.walk += dt * h.v.length() * 2.3
	b.yaw = lerp_angle(b.yaw, atan2(h.face.x, h.face.y), 1.0 - exp(-14.0 * dt))
	b.fall = lerpf(b.fall, 1.0 if h.down else 0.0, 1.0 - exp(-9.0 * dt))
	var run := clampf(h.v.length() / BosqueSim.HERO_SPEED, 0.0, 1.0)
	var root: Node3D = b.root
	root.position = v3(p)
	root.rotation = Vector3(0, b.yaw, 0)
	var body: Node3D = b.body
	body.position.y = absf(sin(b.walk)) * 0.16 * run + b.fall * 0.35 + (sin(now * 2.2 + h.id) * 0.02)
	body.rotation = Vector3(0.14 * run - b.fall * 1.45, 0, sin(b.walk) * 0.07 * run)
	var squash := 1.0 + 0.12 * h.hurt
	body.scale = Vector3(squash, 2.0 - squash, squash)
	for i in 2:
		var s := sin(b.walk + PI * i)
		b.feet[i].position.z = s * 0.26 * run
		b.feet[i].position.y = maxf(0.0, cos(b.walk + PI * i)) * 0.14 * run
		b.feet[i].visible = b.fall < 0.5
	var arm: Node3D = b.arm
	match h.kind:
		4: arm.rotation = Vector3(-1.1 + 2.5 * (1.0 - h.swing) if h.swing > 0.0 else 0.15, 0, -0.2)
		0, 2, 6: arm.rotation = Vector3(0.15 + 0.25 * h.swing, 0, 0)
		_: arm.rotation = Vector3(0.1 + 0.7 * h.swing, 0, -0.12)
	arm.visible = not (h.kind == 5 and sim.shots.any(func(s): return s.owner == h and s.kind == 5))
	for i in b.blades.size():
		var a: float = h.spin + TAU * i / 3.0
		var big := 1.75 if h.special > 0.0 else 1.0
		var n: Node3D = b.blades[i]
		n.visible = not h.down
		n.transform = Transform3D(Basis(Vector3.UP, -a).scaled(Vector3.ONE * (1.15 * big)), v3(p + Vector2.from_angle(a) * 2.5 * big, 0.95))
	if h.dash > 0.0:
		for i in 2:
			spark(v3(p, 0.7) + _jit(0.4), v3(-h.v * 0.1), 0.3, 0.35, h.color)
	if h.charge >= 1.0 and not h.down and _rng.randf() < dt * 16.0:
		var a := _rng.randf() * TAU
		spark(v3(p + Vector2.from_angle(a) * 0.8, 0.1), Vector3(0, 2.6, 0), 0.13, 0.7, Color("ffe07a"))

func _draw_bugs(ahead: float) -> void:
	var used := [0, 0, 0, 0, 0]
	for k in _bugs.size():
		_bugs[k].visible_instance_count = 0
	for i in sim.n:
		var k := sim.kind[i]
		var mm := _bugs[k]
		var j: int = used[k]
		if j >= mm.instance_count:
			continue
		used[k] += 1
		var f := Vector2(sim.vx[i], sim.vz[i])
		var l := f.length()
		var fast := l
		f = f / l if l > 0.2 else Vector2(0, 1)
		if k == BosqueSim.Bug.BOSS:
			fast = 1.2 if sim.boss_mode != "charge" else 3.5
		var s: float = 1.15 + 0.3 * sim.phase[i] if k != BosqueSim.Bug.BOSS else 1.0 + 0.03 * sin(now * 5.0)
		var y := 0.0
		if k == BosqueSim.Bug.MOTH:
			s *= 0.8
			y = 0.25 * sin(now * 3.0 + sim.phase[i] * 30.0)
		mm.set_instance_transform(j, Transform3D(Vector3(f.y, 0, -f.x) * s, Vector3(0, s, 0), Vector3(f.x, 0, f.y) * s, Vector3(sim.px[i] + sim.vx[i] * ahead, y, sim.pz[i] + sim.vz[i] * ahead)))
		mm.set_instance_custom_data(j, Color(sim.phase[i], sim.flash[i] * (0.12 if k == BosqueSim.Bug.BOSS else 1.0), (0.15 if k == BosqueSim.Bug.BOSS else 1.0) if sim.slow[i] > 0.0 else 0.0, clampf(fast * 0.55, 0.5, 2.0)))
	for k in _bugs.size():
		_bugs[k].visible_instance_count = used[k]

func _draw_shots(ahead: float) -> void:
	var a := 0
	var m := 0
	for s in sim.shots:
		var p := s.p + s.v * ahead
		if s.kind == 5:
			if m < 60:
				_moons.set_instance_transform(m, Transform3D(Basis(Vector3.UP, now * 16.0), v3(p, 0.9)))
				m += 1
			if _rng.randf() < 0.5:
				spark(v3(p, 0.9), Vector3.ZERO, 0.32, 0.35, Color("c79bff"))
			continue
		if a >= SHOTS:
			break
		var y := 0.9
		var r := 0.2
		var c := Color.WHITE
		match s.kind:
			-1:
				r = 0.27 + 0.05 * sin(now * 20.0)
				c = Color(1.1, 0.03, 0.30)
			1:
				r = 0.22
				c = Color(0.35, 1.0, 1.7)
				spark(v3(p, y), Vector3.ZERO, 0.26, 0.28, Color("6fd0ff"))
			2:
				r = 0.13
				c = Color(1.2, 0.6, 0.2)
			6:
				var t := 1.0 - s.life / s.span
				y = 1.0 + sin(t * PI) * 3.4 - t
				r = 0.3
				c = Color(0.35, 1.3, 0.2)
				spark(v3(p, y), Vector3.ZERO, 0.2, 0.3, Color("86e36a"))
		var b := Basis().scaled(Vector3.ONE * r)
		if s.kind == 2:
			var d := s.v.normalized()
			b = Basis(Vector3(d.y, 0, -d.x) * r, Vector3(0, r, 0), Vector3(d.x, 0, d.y) * r * 3.2)
		_shots.set_instance_transform(a, Transform3D(b, v3(p, y)))
		_shots.set_instance_color(a, c)
		a += 1
	_shots.visible_instance_count = a
	_moons.visible_instance_count = m
	var o := 0
	for q in sim.orbs:
		if o >= ORBS:
			break
		var heart: bool = q[1] == 1
		var r := (0.30 if heart else 0.13) * (1.0 + 0.2 * sin(now * 5.0 + q[2] * 3.0))
		_orbs.set_instance_transform(o, Transform3D(Basis().scaled(Vector3.ONE * r), v3(q[0], 0.4 + 0.12 * sin(now * 3.0 + o))))
		_orbs.set_instance_color(o, Color(1.0, 0.04, 0.12) if heart else Color(0.05, 0.72, 0.32))
		o += 1
	_orbs.visible_instance_count = o

func _draw_zaps() -> void:
	for i in ZAPS:
		if _zap_end[i] > 0.0 and now > _zap_end[i]:
			_zap_end[i] = 0.0
			_zaps.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), Vector3.ZERO))

## Luciérnagas alrededor y polvo dorado que sube en el borde de la luz.
func _ambient(dt: float) -> void:
	if _rng.randf() < dt * 26.0:
		var p := sim.light + Vector2(_rng.randf_range(-24, 24), _rng.randf_range(-17, 13))
		spark(v3(p, _rng.randf_range(0.5, 3.0)), _jit(0.7), 0.11, 2.8, [Color("fff09a"), Color("8dffd0"), Color("ff9ae0")][_rng.randi() % 3])
	if _rng.randf() < dt * 40.0:
		spark(v3(sim.light + Vector2.from_angle(_rng.randf() * TAU) * BosqueSim.LIGHT_R, 0.1), Vector3(0, _rng.randf_range(0.8, 2.4), 0), 0.12, 1.5, Color("ffb84d"))

# ---------------------------------------------------------------- efectos

func _jit(r: float) -> Vector3:
	return Vector3(_rng.randf_range(-r, r), _rng.randf_range(-r, r), _rng.randf_range(-r, r))

func spark(p: Vector3, v: Vector3, size: float, life: float, c: Color, gravity := 0.0, drag := 2.0, grow := 0.0, shape := 0.0) -> void:
	var i := _spark_i
	_spark_i = (_spark_i + 1) % SPARKS
	_sparks.set_instance_transform(i, Transform3D(v, Vector3(size, gravity, drag), Vector3.BACK, p))
	_sparks.set_instance_color(i, c)
	_sparks.set_instance_custom_data(i, Color(now, life, grow, shape))

func burst(p: Vector3, count: int, speed: float, size: float, life: float, c: Color, gravity := 9.0) -> void:
	for i in count:
		var d := Vector3(_rng.randfn(), absf(_rng.randfn()) * 0.9, _rng.randfn()).normalized()
		spark(p, d * speed * _rng.randf_range(0.4, 1.0), size * _rng.randf_range(0.6, 1.2), life * _rng.randf_range(0.6, 1.1), c, gravity, 2.5)

func mark(p: Vector2, size: Vector2, life: float, kind: float, c: Color, yaw := 0.0) -> void:
	var i := _mark_i
	_mark_i = (_mark_i + 1) % MARKS
	_marks.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(size.x, 1, size.y)), v3(p, 0.09 + 0.002 * (i % 10))))
	_marks.set_instance_color(i, c)
	_marks.set_instance_custom_data(i, Color(now, life, kind, 0))

func zap(a: Vector3, b: Vector3) -> void:
	var from := a
	for q in 4:
		var to := a.lerp(b, (q + 1) / 4.0) + (_jit(0.38) if q < 3 else Vector3.ZERO)
		var d := to - from
		if d.length() > 0.01:
			var z := d.normalized()
			var x := z.cross(Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).normalized()
			_zaps.set_instance_transform(_zap_i, Transform3D(Basis(x * 0.09, x.cross(z) * 0.09, d), (from + to) * 0.5))
			_zaps.set_instance_color(_zap_i, Color(1.8, 1.5, 0.45))
			_zap_end[_zap_i] = now + 0.11
			_zap_i = (_zap_i + 1) % ZAPS
		from = to

func shake(amount: float) -> void:
	_shake = minf(1.2, _shake + amount)

func _event(e: Array) -> void:
	match e[0]:
		"fire":
			for i in 5:
				var d: Vector2 = e[2].rotated(_rng.randf_range(-0.5, 0.5))
				spark(v3(e[1] + d * 0.8, 1.0), v3(d * _rng.randf_range(9, 15), _rng.randf_range(-0.6, 1.6)), 0.32, 0.42, Color("ff7a1f").lerp(Color("ffd04a"), _rng.randf()), -3.0, 2.2, 2.2, 1.0)
		"zap":
			zap(v3(e[1], 1.2), v3(e[2], 0.6))
			burst(v3(e[2], 0.6), 3, 5.0, 0.16, 0.25, Color("ffe45c"))
		"slam":
			mark(e[1], Vector2.ONE * e[2], 0.45, 0.0, Color("ffb46a"))
			for i in 14:
				var d := Vector2.from_angle(TAU * i / 14.0)
				spark(v3(e[1] + d, 0.2), v3(d * 9.0, 2.5), 0.3, 0.45, Color("c98a6a"), 9.0, 2.5, 1.0, 1.0)
			shake(0.12)
		"boom":
			mark(e[1], Vector2.ONE * e[2], 0.5, 0.0, Color("86e36a"))
			burst(v3(e[1], 0.4), 16, 8.0, 0.34, 0.55, Color("9dff7a"), 5.0)
			shake(0.06)
		"pop":
			burst(v3(e[1], 0.9), 4 if e[2] == 2 else 9, 5.0, 0.16 if e[2] == 2 else 0.24, 0.3, BosqueSim.KINDS[e[2]].color)
		"die":
			var c: Color = [Color("d05cff"), Color("5cf5e6"), Color("c9a2ff"), Color("7dffb0"), Color("ff4fa8")][e[2]]
			if e[2] == BosqueSim.Bug.BOSS:
				burst(v3(e[1], 2.0), 220, 22.0, 0.7, 1.8, c, 6.0)
				mark(e[1], Vector2.ONE * 16.0, 1.2, 0.0, Color("ffd04a"))
				shake(1.2)
			else:
				burst(v3(e[1], 0.5), 7 if e[2] != BosqueSim.Bug.SNAIL else 26, 6.0, 0.24, 0.45, c)
		"dash":
			burst(v3(e[1], 0.3), 8, 4.0, 0.25, 0.35, e[3], 0.0)
		"special":
			mark(e[1], Vector2.ONE * 8.5, 0.7, 0.0, e[2])
			mark(e[1], Vector2.ONE * 5.0, 0.5, 0.0, Color.WHITE)
			burst(v3(e[1], 1.0), 70, 15.0, 0.42, 0.8, e[2], 2.0)
			shake(0.35)
		"ouch":
			burst(v3(e[1], 1.0), 7, 5.0, 0.2, 0.3, Color("ff5a5a"))
		"down":
			mark(e[1], Vector2.ONE * 4.0, 0.8, 0.0, Color("ff4a4a"))
			shake(0.3)
		"up":
			mark(e[1], Vector2.ONE * 5.0, 0.8, 0.0, Color("9affc0"))
			burst(v3(e[1], 0.5), 40, 8.0, 0.3, 0.9, Color("fff0a0"), -2.0)
		"heal":
			burst(v3(e[1], 1.0), 14, 3.0, 0.22, 0.8, Color("ff7aa0"), -4.0)
		"level":
			for h in sim.standing():
				mark(h.p, Vector2.ONE * 2.6, 0.7, 0.0, Color("8dffd0"))
				burst(v3(h.p, 0.4), 14, 4.0, 0.2, 0.9, Color("8dffd0"), -5.0)
		"warn_line":
			var d: Vector2 = e[2]
			mark(e[1] + d * 9.0, Vector2(2.3, 9.0), e[3], 2.0, Color("ff2f4a"), atan2(d.x, d.y))
		"warn_ring":
			mark(e[1], Vector2.ONE * 6.0, e[2], 1.0, Color("ff2f4a"))
		"roar":
			mark(e[1], Vector2.ONE * 13.0, 0.8, 0.0, Color("ff4fa8"))
			shake(0.5)
		"boss":
			shake(1.0)
