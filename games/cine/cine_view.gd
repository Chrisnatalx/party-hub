## Cámara de película para el bosque: baja, cerca y en diagonal hacia donde se avanza. Con más
## gente, o si se separan, se aleja y sube lo justo para que entren todos.
class_name CineView
extends AdventureView

const AHEAD := Vector3(0.80, 0.0, -0.60)  # hacia dónde mira
const NEAR := 7.2
const FAR := 26.0

## Joystick (x = derecha, y = abajo) a dirección en el suelo (x, z).
static func to_world(stick: Vector2) -> Vector2:
	return Vector2(-AHEAD.z, AHEAD.x) * stick.x - Vector2(AHEAD.x, AHEAD.z) * stick.y

func steer(stick: Vector2) -> Vector2:
	return to_world(stick)

static func distance_for(half: Vector3) -> float:
	return clampf(NEAR + maxf(0.0, Vector2(half.x, half.z).length() - 0.8) * 1.75, NEAR, FAR)

var _fill := OmniLight3D.new()
var _dolls := {}  # CineHero de cada persona
var _torches := {}
var _smoke: Array = []  # cuerpo de humo de cada sombra: [nodo, atraso]
var _halves := {}  # llama violeta de un farol a medio prender

func _setup_camera() -> void:
	super._setup_camera()
	camera.fov = 52.0
	camera.near = 0.15
	camera.far = 700.0
	# Luz de relleno: en la sombra del bosque los personajes se tienen que seguir leyendo.
	# Alumbra sólo la capa 2, donde están ellos.
	_fill.light_color = Color("ffe6c8")
	_fill.light_energy = 1.1
	_fill.omni_range = 40.0
	_fill.omni_attenuation = 0.35
	_fill.light_specular = 0.3
	_fill.light_volumetric_fog_energy = 0.0
	_fill.light_cull_mask = 2
	_fill.position = Vector3(-2.5, 2.2, 0.5)
	camera.add_child(_fill)

func setup(p_sim: AdventureSim, p_world: AdventureWorld) -> void:
	super.setup(p_sim, p_world)
	for n: MeshInstance3D in _shadows:  # humo con ojos en lugar del juguete
		n.mesh = CineProps.eyes()
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var body := MultiMeshInstance3D.new()
		body.multimesh = CineProps.wraith()
		body.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		n.add_child(body)
		_smoke.append([body, [Vector3.ZERO, Vector3.ZERO], n.position])
	for n: MeshInstance3D in _stars:
		n.mesh = CineProps.star()
	for i in _bflies.size():
		for k in [1, 2]:
			_bflies[i][k].mesh = CineProps.wing([Color("e8861c"), Color("3f8fd8"), Color("d8c23a"), Color("b9562a")][i % 4])

func _add_body(h: AdventureBase.Hero) -> void:
	super._add_body(h)
	var c := CineHero.new()
	c.dress(_bodies[h], h)
	_plush.clear()  # el pelaje es propio
	_dolls[h] = c
	var t := CineProps.flames(5, Vector2(0.36, 0.62), 0.05, 0.9)
	t.material_override.set_shader_parameter("speed", 1.5)
	t.visible = false
	add_child(t)
	_torches[h] = t
	_bodies[h].merge({"step": 0, "fast": 0.0})

func _dirt(p: Vector3) -> float:
	return smoothstep(2.6, 0.9, absf(p.z - ValleyMap.path_z(p.x)))

func _draw_hero(h: AdventureBase.Hero, dt: float, ahead: float) -> void:
	super._draw_hero(h, dt, ahead)
	var b: Dictionary = _bodies[h]
	var life: CineLife = (world as CineWorld).life
	var gust := 0.6 + 0.5 * sin(now * 0.7 + b.root.position.x * 0.2) + 0.3 * sin(now * 1.9)
	_dolls[h].move(dt, now, Vector3(world.breeze.x, 0.1, world.breeze.y) * 2.4 * gust * world.gale, camera.position.distance_to(b.root.position))
	# cada pie que apoya levanta tierra u hojas; al frenar, patina
	var pace := int(floor((b.walk - PI * 0.5) / PI))
	var flat := Vector2(h.v.x, h.v.z).length()
	if h.ground and pace != b.step and b.foot > 0.35:
		var side: float = 0.17 if posmod(pace, 2) == 0 else -0.17
		life.stomp(b.root.position + Vector3(cos(b.yaw) * side, 0, -sin(b.yaw) * side), h.v, clampf(flat / AdventureBase.SPEED, 0.3, 1.0), _dirt(h.p))
	b.step = pace
	b.fast = lerpf(b.fast, flat, 1.0 - exp(-7.0 * dt))
	if h.ground and b.fast - flat > 1.6 and _rng.randf() < dt * 34.0:
		life.stomp(b.root.position + Vector3(sin(b.yaw), 0, cos(b.yaw)) * 0.25, -Vector3(sin(b.yaw), 0, cos(b.yaw)) * b.fast * 1.6, 0.9, _dirt(h.p))
	var torch: MultiMeshInstance3D = _torches[h]
	torch.visible = h.carry == "flame"
	# Tan cerca, la antorcha quemaba la imagen: alumbra más el suelo que la cara de quien la lleva.
	var f: OmniLight3D = b.flame
	f.light_energy *= 0.30
	f.position = Vector3(0.95, 1.5, 1.35)
	f.light_specular = 0.2
	if torch.visible:
		torch.global_position = _dolls[h].tip.global_position + Vector3(0, -0.10, 0)
		torch.scale = Vector3.ONE * clampf(h.carry_t / 5.0, 0.45, 1.0)

func _event(e: Array) -> void:
	super._event(e)
	var life: CineLife = (world as CineWorld).life
	match e[0]:
		"land": life.stomp(e[1], Vector3.ZERO, 2.0, _dirt(e[1]))
		"jump": life.stomp(e[1], Vector3.ZERO, 1.4, _dirt(e[1]))
		"bounce": life.stomp(e[1], Vector3.ZERO, 1.6, 0.0)

func draw(dt: float) -> void:
	super.draw(dt)
	for n: Node3D in _jellies + _pads:  # cosas de otras misiones, que asomaban a lo lejos entre la bruma
		n.visible = false
	for d in _nest:
		d.root.visible = false
	for n: Node3D in _stars:
		n.visible = n.visible and n.position.x > 80.0 and n.position.x < 154.0
		if n.visible and _rng.randf() < dt * 2.5:
			spark(n.position + _jit(0.35), Vector3(0, 0.35, 0), 0.10, 1.4, Color("ffd27a"))
	for i in _halves:
		var left: float = sim.half.get(i, 0.0) / AdventureSim.TWIN_TIME
		_halves[i].visible = left > 0.0 and not sim.got.has(i)
		_halves[i].scale = Vector3.ONE * (0.4 + 0.6 * left)

func _draw_life(dt: float) -> void:
	super._draw_life(dt)
	for i in _smoke.size():
		var n: Node3D = _shadows[i]
		var q: Array = _smoke[i]
		var v: Vector3 = (n.position - q[2]) / maxf(dt, 0.004)
		q[2] = n.position
		if v.length() > 20.0:
			v = Vector3.ZERO
		spring(q[1], (-v.rotated(Vector3.UP, -n.rotation.y) * 0.20).limit_length(0.8), 38.0, 6.5, dt)
		q[0].set_instance_shader_parameter("drag", q[1][0])
		n.rotation.x = clampf(v.length() * 0.05, 0.0, 0.22)  # se tira para adelante

## Polen y luciérnagas en el aire; de la fogata suben brasas y humo.
func _ambient(dt: float) -> void:
	if _rng.randf() < dt * 11.0:
		var p := Vector2(focus.x + _rng.randf_range(-16, 18), focus.z + _rng.randf_range(-16, 10))
		var lit := p.x < world.bloom
		var y := ValleyMap.height(p.x, p.y) + _rng.randf_range(0.4, 3.2)
		spark(Vector3(p.x, y, p.y), Vector3(0.9, 0.15, 0.2) + _jit(0.5), 0.075, 3.8, Color("ffd98a") if lit else Color(0.45, 0.62, 1.0, 0.9))
	if absf(focus.x - ValleyMap.FIRE.x) < 40.0:
		if _rng.randf() < dt * 13.0:
			super.spark(_ground(ValleyMap.FIRE, 0.7) + _jit(0.35), Vector3(_rng.randfn() * 0.5 + 0.3, _rng.randf_range(1.6, 3.4), _rng.randfn() * 0.5), _rng.randf_range(0.025, 0.06), _rng.randf_range(1.2, 2.6), Color(1.0, 0.42, 0.10), -0.5, 0.7)
		if _rng.randf() < dt * 3.2:
			(world as CineWorld).life.puff(_ground(ValleyMap.FIRE, 1.9) + _jit(0.2), Vector3(0.35, 1.5, 0.10), 0.55, _rng.randf_range(3.2, 5.0), Color(0.30, 0.29, 0.30, 0.13), 3.2, -0.25, 0.5)

func _move_camera(dt: float) -> void:
	var j := _jolt(dt)
	var box := _crowd()
	var want := distance_for(box[1])
	if now < 0.2:
		reach = want
		focus = box[0]
	reach = lerpf(reach, want, 1.0 - exp(-(3.2 if want > reach else 0.9) * dt))
	focus = focus.lerp(box[0], _ease(dt))
	var wide := smoothstep(NEAR, 18.0, reach)
	var pitch := deg_to_rad(lerpf(13.0, 34.0, wide))
	var at := focus + Vector3(0, 1.35, 0) - AHEAD * cos(pitch) * reach + Vector3(0, sin(pitch) * reach, 0)
	at.y = maxf(at.y, ValleyMap.height(at.x, at.z) + 0.7)
	at += Vector3(sin(now * 0.43) * 0.05, sin(now * 0.61) * 0.04, 0)  # respira, como en mano
	camera.position = at + j
	camera.look_at(focus + Vector3(0, lerpf(1.35, 0.8, wide), 0) + AHEAD * lerpf(2.2, 0.6, wide) + j)
	_fill.light_energy = lerpf(0.95, 2.0, wide)  # de lejos hay que encontrarse enseguida
	world.set_focus(reach)

## Las chispas se suman a la imagen: de cerca, muchas juntas quedaban en un manchón blanco. El
## fuego ya tiene llama propia, así que de las que lo dibujaban queda alguna brasa suelta; y el
## polvo de los pies lo levanta `CineLife`.
func spark(p: Vector3, v: Vector3, size: float, life: float, c: Color, gravity := 0.0, drag := 2.0, grow := 0.0, shape := 0.0) -> void:
	if is_equal_approx(c.a, 0.35) and is_equal_approx(c.r, 0.5):
		return
	if shape > 0.5 and c.a > 0.9:
		if _rng.randf() < 0.22:
			super.spark(p, v * 1.3 + _jit(0.5), 0.035, life * 2.0, Color(c.r, c.g * 0.6, c.b * 0.4), gravity, drag)
		return
	var k := 0.45
	super.spark(p, v, size * 0.62, life, Color(c.r * k, c.g * k, c.b * k, c.a), gravity, drag, grow, shape)

## Los anillos planos de festejo parecían un vidrio flotando: acá son chispas a ras del suelo.
## Los que avisan algo (kind 1: cuánto tiempo queda) siguen.
func mark(p: Vector3, r: float, life: float, kind: float, c: Color) -> void:
	if kind > 0.0:
		super.mark(p, r, life, kind, Color(c.r * 0.40, c.g * 0.28, c.b * 0.55, c.a * 0.6))  # sumado al sol, lleno se quemaba en blanco
		return
	for i in 22:
		var a := TAU * i / 22.0
		var d := Vector3(cos(a), 0, sin(a))
		spark(p + d * 0.4 + Vector3(0, 0.25, 0), d * r * 1.1 + Vector3(0, 0.8, 0), 0.13, 0.9, c, 1.5, 2.0)

func set_quality(level: int) -> void:
	for h in _dolls:
		_dolls[h].set_layers(level)

# ---------------------------------------------------------------- faroles

func refresh() -> void:
	_halves.clear()
	super.refresh()
	for q in _duos:  # un corro de hongos que brillan en lugar del anillo
		q[0].mesh = CineProps.fairy_ring()
		q[0].material_override = _violet()
		var f := CineProps.flames(3, Vector2(0.30, 0.52), 0.02, 0.9)
		f.material_override.set_shader_parameter("cold", Vector3(0.30, 0.05, 0.95))
		f.material_override.set_shader_parameter("hot", Vector3(0.72, 0.42, 1.0))
		f.position = Vector3(0, 2.0, 0)
		f.visible = false
		q[0].add_child(f)
		_halves[q[1]] = f
		var l := OmniLight3D.new()
		l.light_color = Color("a060ff")
		l.light_energy = 1.6
		l.omni_range = 4.0
		l.position.y = 0.45
		l.distance_fade_enabled = true
		l.distance_fade_begin = 34.0
		q[0].add_child(l)
	for n: MeshInstance3D in _things:
		_dress(n, false)

static func _violet() -> ShaderMaterial:
	return RaceLook._once("cine_violet", func(): return CineKit._shader("soft", {"pulse": 0.38}))

func _light_lantern(i: int) -> void:
	var fresh := not _done_lanterns.has(i)
	super._light_lantern(i)
	if fresh:
		_dress(_done_lanterns[i], true)

## Cambia el farol de juguete por el de hierro, con poste de tronco y piedras al pie.
func _dress(n: MeshInstance3D, lit: bool) -> void:
	n.mesh = CineKit.lantern(lit)
	if lit:
		var f := CineProps.flames(3, Vector2(0.24, 0.46), 0.02, 0.8)
		f.position.y = 2.20
		n.add_child(f)
	var post := MeshInstance3D.new()
	post.mesh = CineKit.mesh("log", 0)
	post.material_override = (world as CineWorld).post_mat
	post.transform = Transform3D(Basis(Vector3.BACK, PI * 0.5).scaled(Vector3(1.0, 0.86, 1.0)), Vector3(0.02, 0.85, 0))
	n.add_child(post)
	for k in 5:
		var s := MeshInstance3D.new()
		s.mesh = CineKit.mesh("rocks_b", k)
		s.material_override = (world as CineWorld)._solid_mats[1]
		var a := TAU * k / 5.0
		s.transform = Transform3D(Basis(Vector3.UP, a * 2.0).scaled(Vector3.ONE * 0.26), Vector3(cos(a) * 0.34, -0.06, sin(a) * 0.34))
		n.add_child(s)
