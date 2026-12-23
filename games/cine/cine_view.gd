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

func _setup_camera() -> void:
	super._setup_camera()
	camera.fov = 52.0
	camera.near = 0.15
	camera.far = 700.0
	# Luz de relleno: en la sombra del bosque los personajes se tienen que seguir leyendo.
	# Alumbra sólo la capa 2, donde están ellos.
	_fill.light_color = Color("ffe6c8")
	_fill.light_energy = 1.5
	_fill.omni_range = 40.0
	_fill.omni_attenuation = 0.35
	_fill.light_specular = 0.3
	_fill.light_volumetric_fog_energy = 0.0
	_fill.light_cull_mask = 2
	_fill.position = Vector3(-2.5, 2.2, 0.5)
	camera.add_child(_fill)

## Tan cerca, la antorcha quemaba la imagen: alumbra más el suelo que la cara de quien la lleva.
func _draw_hero(h: AdventureBase.Hero, dt: float, ahead: float) -> void:
	super._draw_hero(h, dt, ahead)
	var f: OmniLight3D = _bodies[h].flame
	f.light_energy *= 0.55
	f.position = Vector3(0.95, 1.5, 1.35)
	f.light_specular = 0.2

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
	world.set_focus(reach)

## Las chispas se suman a la imagen: de cerca, muchas juntas quedaban en un manchón blanco.
## El fuego va más rojo y en lenguas finas, que recién en el centro llegan al amarillo.
func spark(p: Vector3, v: Vector3, size: float, life: float, c: Color, gravity := 0.0, drag := 2.0, grow := 0.0, shape := 0.0) -> void:
	var fire := shape > 0.5 and c.a > 0.9
	var k := 0.20 if fire else 0.45
	var tone := Color(c.r * k, c.g * k * (0.62 if fire else 1.0), c.b * k * (0.35 if fire else 1.0), c.a)
	super.spark(p, v * (1.25 if fire else 1.0), size * (0.62 if fire else 0.7), life, tone, gravity, drag, grow, shape)

## Los anillos planos de festejo parecían un vidrio flotando: acá son chispas a ras del suelo.
## Los que avisan algo (kind 1: cuánto tiempo queda) siguen.
func mark(p: Vector3, r: float, life: float, kind: float, c: Color) -> void:
	if kind > 0.0:
		super.mark(p, r, life, kind, c)
		return
	for i in 22:
		var a := TAU * i / 22.0
		var d := Vector3(cos(a), 0, sin(a))
		spark(p + d * 0.4 + Vector3(0, 0.25, 0), d * r * 1.1 + Vector3(0, 0.8, 0), 0.13, 0.9, c, 1.5, 2.0)

func set_quality(level: int) -> void:
	for b: MeshInstance3D in _plush:
		b.material_override = CineKit.fur(level)
		b.layers = 3
	for h in _bodies:
		for f: MeshInstance3D in _bodies[h].feet + [_bodies[h].arm]:
			f.material_override = CineKit.skin()
			f.layers = 3

# ---------------------------------------------------------------- faroles

func refresh() -> void:
	super.refresh()
	for n: MeshInstance3D in _things:
		_dress(n, false)

func _light_lantern(i: int) -> void:
	var fresh := not _done_lanterns.has(i)
	super._light_lantern(i)
	if fresh:
		_dress(_done_lanterns[i], true)

## Cambia el farol de juguete por el de hierro, con poste de tronco y piedras al pie.
func _dress(n: MeshInstance3D, lit: bool) -> void:
	n.mesh = CineKit.lantern(lit)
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
