## Lo común a dibujar cualquier capítulo: personajes, monturas, disparos, chispas, marcas y
## cámara. Cada capítulo agrega sus criaturas y cómo se mueve la cámara.
class_name AdventureStage
extends Node3D

var _sim: AdventureBase  # las reglas del capítulo
var world: AdventureWorld
var _stars: Array = []
var _hoops: Array = []
var _storms: Array = []
var _bolts: Array = []

const SPARKS := 2600

const MARKS := 80
const HERO_SCALE := 1.0
const DRAGON_SCALE := 0.72
var camera := Camera3D.new()
var now := 0.0
var focus := Vector3.ZERO
var reach := 17.0  # distancia de la cámara al grupo
var tour := -1.0  # 0..1: paseo de presentación
var _bodies := {}
var _shots: MultiMesh
var _sparks: MultiMesh
var _marks: MultiMesh
var _spark_mat: ShaderMaterial
var _mark_mat: ShaderMaterial
var _spark_i := 0
var _mark_i := 0
var _shake := 0.0
var _glide := Vector2.ZERO  # centro suavizado del grupo en el viaje
var _bank := 0.0
var _fire := Color("ff9a3a")  # color de los disparos en el viaje
var _rng := RandomNumberGenerator.new()
var _crew := HeroRig.Crew.new()  # lo que comparten los cuerpos de los personajes
func _node(m: Mesh, at: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.position = at
	n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(n)
	return n

## Desnivel del recorrido según la distancia (sólo donde se va por el piso).
static var wave := Callable()

static func _sky(f: Vector2, d: float) -> Vector3:
	return AdventureWorld.FLIGHT + Vector3(f.x, f.y + (wave.call(d) if wave.is_valid() else 0.0), -d)

func _exit_tree() -> void:
	wave = Callable()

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
	return {"root": root, "body": body, "wings": wings}

func _add_body(h: AdventureBase.Hero) -> void:
	var root := Node3D.new()
	add_child(root)
	var rig := HeroRig.new()
	rig.dress(root, _crew, h)
	var leaf := MeshInstance3D.new()
	leaf.mesh = AdventureModels.glider(h.color)
	leaf.scale = Vector3(1.3, 0.9, 1.3)
	leaf.position.y = 2.95  # el palo queda por encima de la cabeza
	var kite := Node3D.new()  # la hoja y las sogas van juntas, colgadas del pecho
	kite.add_child(leaf)
	var ropes := MeshInstance3D.new()
	ropes.mesh = HeroRig.ropes()
	kite.add_child(ropes)
	root.add_child(kite)
	var fruit := MeshInstance3D.new()
	fruit.mesh = AdventureModels.fruit()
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
	var dragon := _mount(h.color)
	dragon.root.scale = Vector3.ONE * DRAGON_SCALE
	_bodies[h] = {"root": root, "rig": rig, "body": rig.body, "headpiece": rig.headpiece, "arm": rig.wand, "feet": [], "leaf": kite, "fruit": fruit, "flame": flame, "bubble": bubble, "dragon": dragon, "yaw": 0.0, "lean": 0.0, "open": 0.0, "cast": 0.0, "squash": 0.0, "foot": 0.0, "beat": h.id * 1.3, "tip": Vector3.ZERO,
		"hang": [Vector3.ZERO, Vector3.ZERO], "tilt": [Vector2.ZERO, Vector2.ZERO], "seen": [-1.0, h.p, h.v], "at": h.p}

static var _bub: ShaderMaterial
static func _bubble_mat() -> ShaderMaterial:
	if _bub == null:
		_bub = ShaderMaterial.new()
		_bub.shader = load(AdventureModels.DIR + "bubble.gdshader")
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

## De joystick (x = derecha, y = abajo) a dirección en el suelo. Quien mire en diagonal lo gira.
func steer(stick: Vector2) -> Vector2:
	return stick

## Resorte: `s` = [valor, velocidad]. Sigue a `to` con inercia y un poco de rebote.
static func spring(s: Array, to: Variant, stiff: float, damp: float, dt: float) -> Variant:
	var left := minf(dt, 0.12)
	while left > 0.0001:  # pasos cortos: no explota aunque un cuadro tarde
		var h := minf(left, 0.0125)
		s[1] += ((to - s[0]) * stiff - s[1] * damp) * h
		s[0] += s[1] * h
		left -= h
	return s[0]

## Dónde se dibuja a alguien en este cuadro, y a qué velocidad va de verdad. Las reglas avanzan a
## pasos fijos; entre paso y paso sigue de largo con lo que se movió en el último, así a 144 cuadros
## por segundo no se ve a los saltitos ni se agrega demora. Contra una pared o parado no se pasa.
func _place(h: AdventureBase.Hero, ahead: float) -> Vector3:
	var q: Array = _bodies[h].seen
	if q[0] != _sim.time:
		var gone: float = _sim.time - q[0]
		var real: Vector3 = (h.p - q[1]) / maxf(gone, 0.001)
		q[2] = h.v if q[0] < 0.0 or gone <= 0.0 or gone > 0.12 or real.distance_to(h.v) > 14.0 else real
		if not h.ground:
			q[2].y = h.v.y
		q[0] = _sim.time
		q[1] = h.p
	if h.bubble > 0.0:
		return h.p
	var at: Vector3 = h.p + q[2] * ahead
	if h.v.y < 0.0 and not h.ground:
		var low := _sim.floor_y(at.x, at.z, h.p.y)
		if low <= h.p.y + 0.05:
			at.y = maxf(at.y, low)  # al caer no se hunde un cuadro en el piso
	return at

func _far(p: Vector3) -> float:
	return camera.position.distance_to(p)

func _draw_hero(h: AdventureBase.Hero, dt: float, ahead: float) -> void:
	var b: Dictionary = _bodies[h]
	b.dragon.root.visible = false
	var root: Node3D = b.root
	var rig: HeroRig = b.rig
	var m := rig.motion
	var flat := Vector2(h.v.x, h.v.z).length()
	var run := clampf(flat / AdventureBase.SPEED, 0.0, 1.0)
	b.foot = lerpf(b.foot, run if h.ground else 0.0, 1.0 - exp(-14.0 * dt))
	b.open = lerpf(b.open, 1.0 if h.glide else 0.0, 1.0 - exp(-14.0 * dt))
	if b.cast > 0.0:  # aviso de que tiró magia
		m.cast = b.cast
		b.cast = 0.0
	if _sim.won():
		m.joy = 1.0
	m.haul = _hauls(h)
	b.at = _place(h, ahead)
	rig.foot(h, b.at, b.seen[2], _sim.floor_y, dt, now, _far(b.at))
	b.yaw = m.yaw
	b.tip = rig.tip
	b.hang[0] = m.drag[0]
	root.visible = h.safe <= 0.0 or h.bubble > 0.0 or fmod(now * 12.0 + h.id * 0.37, 1.0) < 0.7
	b.leaf.visible = b.open > 0.05
	if b.leaf.visible:
		var rest := m.chest * Transform3D(Basis(), -HeroRig.CHEST)
		b.leaf.transform = rest * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.0) * maxf(0.05, b.open)), Vector3(0, 1.45 * (1.0 - b.open), 0))
		b.leaf.get_child(0).rotation.z = 0.10 * sin(now * 3.0 + h.id)
	b.fruit.visible = h.carry == "fruit"
	if b.fruit.visible:
		b.fruit.mesh = AdventureModels.fruit(h.carry_kind)
		b.fruit.transform = m.head * Transform3D(Basis(), Vector3(0, 0.90, 0.02))
	b.flame.visible = h.carry == "flame"
	b.bubble.visible = h.bubble > 0.0
	b.bubble.scale = Vector3.ONE * (1.0 + 0.04 * sin(now * 5.0))
	if h.carry == "flame":
		b.flame.light_energy = (3.0 + sin(now * 17.0) * 0.5) * clampf(h.carry_t / 5.0, 0.35, 1.0)
		if _rng.randf() < dt * 60.0:
			spark(rig.tip + _jit(0.08), Vector3(0, 1.8, 0), 0.24 * clampf(h.carry_t / 6.0, 0.4, 1.0), 0.45, Color("ff8a2a").lerp(Color("ffe07a"), _rng.randf()), -1.0, 1.0, 0.2, 1.0)
	if h.swim and flat > 1.0 and not h.under and _rng.randf() < dt * 14.0:
		mark(h.p + Vector3(0, 0.80, 0), 1.3, 0.8, 0.0, Color(0.6, 0.9, 1.0, 0.35))
	if h.under and _rng.randf() < dt * 7.0:
		spark(h.p + Vector3(0, 1.2, 0) + _jit(0.3), Vector3(0, 1.8, 0), 0.09, 1.0, Color("bff4ff"), 0.0, 0.3)
	if m.stepped >= 0 and run > 0.7:  # polvo donde apoya cada pie
		for i in 2:
			spark(m.plant[m.stepped] + _jit(0.06) + Vector3(0, 0.08, 0), Vector3(-h.v.x * 0.08, 0.6, -h.v.z * 0.08) + _jit(0.3), 0.15, 0.45, Color(0.5, 0.45, 0.35, 0.35), 0.0, 1.0, 1.5, 1.0)
	if m.skid > 0.5 and flat > 2.0 and _rng.randf() < dt * 40.0:  # derrape
		spark(m.plant[_rng.randi() % 2] + Vector3(0, 0.08, 0), Vector3(h.v.x * 0.25, 0.9, h.v.z * 0.25) + _jit(0.4), 0.2, 0.5, Color(0.5, 0.45, 0.35, 0.35), 0.0, 1.0, 1.8, 1.0)

## ¿Está empujando algo con las manos?
func _hauls(h: AdventureBase.Hero) -> bool:
	return h.carry == "load"

## Montado: el lugar del cuerpo ya está puesto, falta la postura. `seat` es una de HeroMotion.SEATS.
func _sit(h: AdventureBase.Hero, seat: String, beat: float, dt: float) -> void:
	var b: Dictionary = _bodies[h]
	var rig: HeroRig = b.rig
	if b.cast > 0.0:
		rig.motion.cast = b.cast
		b.cast = 0.0
	rig.ride(h, HeroMotion.SEATS[seat], Vector2(h.fv.x, h.fv.y), beat, dt, now, _far(b.root.position))
	b.tip = rig.tip
	b.open = 0.0
	b.seen[0] = -1.0
	for q in ["leaf", "fruit", "flame", "bubble"]:
		b[q].visible = false

func _draw_rider(h: AdventureBase.Hero, dt: float, ahead: float) -> void:
	var b: Dictionary = _bodies[h]
	var d: Node3D = b.dragon.root
	d.visible = h.safe <= 0.0 or fmod(now * 12.0 + h.id * 0.37, 1.0) < 0.75
	var f := h.f + h.fv * ahead
	d.position = _sky(f, _sim.dist + AdventureBase.FLY_SPEED * ahead)
	var roll := TAU * smoothstep(0.7, 0.0, h.roll) if h.roll > 0.0 else 0.0
	var tilt: Vector2 = spring(b.tilt, Vector2(-h.fv.y * 0.042, h.fv.x * 0.055), 70.0, 10.0, dt)
	d.rotation = Vector3(tilt.x, PI - h.fv.x * 0.012, tilt.y + roll * (1.0 if h.fv.x >= 0 else -1.0))
	b.beat += dt * (4.6 + clampf(h.fv.y * 0.35, -1.6, 3.4))  # la fase se acumula: cambiar el ritmo no pega saltos
	var hang: Vector3 = spring(b.hang, Vector3(h.fv.x * 0.030, -h.fv.y * 0.030, -0.12), 40.0, 6.0, dt)  # el cuerpo mira hacia atrás del mundo: x invertida
	b.dragon.body.set_instance_shader_parameter("beat", Vector3(b.beat, 0, 0))
	b.dragon.body.set_instance_shader_parameter("hang", hang)
	for w in b.dragon.wings:
		w.rotation.z = 0.14
		w.set_instance_shader_parameter("beat", Vector3(b.beat, 0, 0))
		w.set_instance_shader_parameter("pose", Vector4(0.62, 0, 0, 0))
	d.position.y -= 0.16 * cos(b.beat - 0.6)  # cada aletazo empuja para arriba
	var root: Node3D = b.root
	root.visible = d.visible
	root.transform = d.transform * Transform3D(Basis(), Vector3(0, 1.0, -0.05)).scaled_local(Vector3.ONE * 1.15)
	_sit(h, "dragon", b.beat, dt)
	if _rng.randf() < dt * 60.0:
		for sg in [-1.0, 1.0]:
			spark(d.transform * Vector3(sg * 4.6, 0.4, -0.4), Vector3.ZERO, 0.11, 0.5, h.color.lightened(0.25), 0.0, 1.0)

func _draw_shots() -> void:
	var n := mini(_sim.shots.size(), 80)
	for i in n:
		var s: Array = _sim.shots[i]
		var p: Vector3 = s[0]
		if _sim.flying():
			p = _sky(Vector2(p.x, p.y), p.z)
		var c: Color = s[3].color
		_shots.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * (0.42 if _sim.flying() else 0.2)), p))
		_shots.set_instance_color(i, c.lightened(0.5) * 1.6)
		spark(p + _jit(0.1), Vector3.ZERO, 0.6 if _sim.flying() else 0.3, 0.35, _fire if _sim.flying() else c.lightened(0.3))
	_shots.visible_instance_count = n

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

func _nearest(p: Vector3) -> Dictionary:
	var best: AdventureBase.Hero = _sim.heroes[0]
	for h in _sim.heroes:
		if h.p.distance_squared_to(p) < best.p.distance_squared_to(p):
			best = h
	return _bodies[best]

func set_quality(level: int) -> void:
	_crew.set_level(level)

## Los personajes ya se movieron: su postura va a la placa de video.
func _process(_dt: float) -> void:
	_crew.flush()

## Lo que se mueve no participa de la luz que rebota: dejaría manchas al pasar.
static func still(n: Node) -> void:
	if n is GeometryInstance3D:
		n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for c in n.get_children():
		still(c)

# ---------------------------------------------------------------- recorrido (vuelo o montura)

func _setup_route(ring: Mesh, foe: Mesh, column: Callable) -> void:
	for q in _sim.stars:
		_stars.append(_node(AdventureModels.star(), q))
	for q in _sim.rings:
		var n := _node(ring, _sky(q[1], q[0]))
		n.visibility_range_end = 420.0
		n.scale = Vector3.ONE * _sim.ring_size()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hoops.append(n)
	for q in _sim.foes:
		var n := _node(foe, _sky(q[1], q[0]))
		n.visibility_range_end = 420.0
		_storms.append(n)
	for q in _sim.pillars:
		var n := _node(column.call(int(q[0])), _sky(Vector2(q[1], -26), q[0]))
		n.scale = Vector3(q[2] / 5.0, 1.35, q[2] / 5.0)
		n.visibility_range_end = 500.0

func _spin_stars() -> void:
	for i in _stars.size():
		_stars[i].visible = not _sim.star_got.has(i) and not _sim.flying()
		_stars[i].rotation.y = now * 2.0 + i

func _draw_route(dt: float) -> void:
	for i in _hoops.size():
		_hoops[i].visible = _sim.flying() and not _sim.rings[i][2] and _sim.rings[i][0] > _sim.dist - 14.0
		_hoops[i].rotation.z = now * 0.7
	for i in _storms.size():
		var q: Array = _sim.foes[i]
		_storms[i].visible = _sim.flying() and q[2] and q[0] > _sim.dist - 14.0
		if _storms[i].visible:
			_storms[i].position = _sky(_sim.foe_at(q), q[0])
	for i in _bolts.size():
		_bolts[i].visible = false
	if _sim.flying():
		var used := 0
		for q in _sim.bolts:
			if q[2] > 0.0 and q[0] > _sim.dist - 2.0:
				_bolt(used, q[1], q[0], dt)
				used += 1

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

# ---------------------------------------------------------------- cámara

func _setup_camera() -> void:
	camera.fov = 47.0
	camera.near = 0.5
	camera.far = 1500.0
	add_child(camera)
	camera.make_current()

func _jolt(dt: float) -> Vector3:
	_shake = maxf(0.0, _shake - dt * 1.6)
	return Vector3(sin(now * 61.0), sin(now * 53.0), 0) * _shake * _shake * 0.5

func _ahead() -> float:
	return Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second if is_inside_tree() else 0.0

func _ease(dt: float) -> float:
	return 1.0 if now < 0.2 else 1.0 - exp(-3.2 * dt)

func _follow_route(j: Vector3, slow: float) -> void:
	var mid := Vector2.ZERO
	var at := _sim.dist + AdventureBase.FLY_SPEED * _ahead()  # igual que las monturas: si no, tiemblan
	var wide := 0.0
	for h in _sim.heroes:
		mid += h.f / _sim.heroes.size()
	for h in _sim.heroes:
		wide = maxf(wide, absf(h.f.x - mid.x))
	reach = lerpf(reach, 15.0 + maxf(0.0, wide - 5.0) * 0.9, slow)
	_glide = _glide.lerp(mid, 1.0 - pow(1.0 - slow, 2.6)) if now > 0.2 else mid
	mid = _glide
	focus = _sky(mid * 0.8, at)
	camera.position = _sky(mid * 0.8 + Vector2(0, 3.6), at - reach) + j
	camera.look_at(_sky(mid * 0.85 + Vector2(0, -0.8), at + 22.0) + j)
	camera.rotate_object_local(Vector3.BACK, clampf((mid.x - _bank) * 0.02, -0.07, 0.07))  # se inclina en las curvas
	_bank = lerpf(_bank, mid.x, slow)
	world.set_focus(420.0)

## La caja que ocupa el grupo, no el promedio: así nadie queda afuera. [centro, medio tamaño]
func _crowd() -> Array:
	var low := Vector3.INF
	var high := -Vector3.INF
	for h in _sim.heroes:
		if h.bubble <= 0.0:
			var p := _place(h, _ahead())  # donde se ve, no donde quedó en el último paso: si no, tiembla
			low = low.min(p)
			high = high.max(p)
	return [_sim.center, Vector3.ZERO] if low == Vector3.INF else [(low + high) * 0.5, (high - low) * 0.5]

# ---------------------------------------------------------------- avisos comunes

func _event(e: Array) -> void:
	match e[0]:
		"step":
			for h in _bodies:
				_bodies[h].rig.motion.joy = 1.8
		"land":
			mark(e[1], 0.9, 0.35, 0.0, Color(1, 1, 1, 0.3))
		"jump": burst(e[1], 5, 2.5, 0.18, 0.35, Color(0.7, 0.7, 0.6, 0.5), 0.0)
		"bounce":
			mark(e[1], 2.2, 0.5, 0.0, Color("ff8fa8"))
			burst(e[1], 16, 6.0, 0.2, 0.6, Color("ffb0c0"))
		"cast":
			_nearest(e[1]).cast = 1.0
			burst(e[1], 5, 3.0, 0.14, 0.3, e[2].lightened(0.4), 0.0)
		"star":
			_nearest(e[1]).rig.motion.joy = 1.3
			burst(e[1], 26, 6.0, 0.22, 0.8, Color("ffe27a"), 2.0)
		"drop": burst(e[1] + Vector3(0, 1.4, 0), 8, 2.0, 0.3, 0.7, Color(0.5, 0.5, 0.6, 0.5), -1.0)
		"ouch":
			burst(e[1] + Vector3.UP, 14, 6.0, 0.24, 0.4, Color("ff5a5a"))
			shake(0.2)
		"bubble": burst(e[1] + Vector3.UP, 22, 4.0, 0.2, 0.9, Color("bff4ff"), -1.0)
		"pop": burst(e[1] + Vector3.UP, 26, 6.0, 0.2, 0.6, Color("dffaff"))
		"fire": burst(_sky(e[1], _sim.dist + 3.4), 4, 4.0, 0.4, 0.25, _fire, 0.0)
		"ring": burst(_sky(e[1], _sim.dist + 6.0), 40, 12.0, 0.35, 0.8, Color("ffe27a"), 0.0)
		"poof": burst(_sky(e[1], e[2]), 46, 11.0, 0.6, 0.9, Color("d8c8ff"), 0.0)
		"bump":
			burst(_sky(e[1], _sim.dist + 1.0), 20, 9.0, 0.4, 0.5, Color("ff8a8a"))
			shake(0.45)
		"flap": burst(_sky(e[1], _sim.dist), 12, 7.0, 0.3, 0.5, Color(0.9, 0.95, 1.0, 0.6), 0.0)

# ---------------------------------------------------------------- lo que define cada capítulo

func draw(_dt: float) -> void: pass

## En qué se monta cada persona en la parte del vuelo: {root, wings}.
func _mount(c: Color) -> Dictionary:
	return _dragon(c)
