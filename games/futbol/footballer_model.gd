## Muñeco visual del futbolista, armado en código (sin assets): piernas,
## cuerpo con la camiseta del equipo, cabeza color piel, número en la espalda
## y en el pecho, nombre encima, aro en el piso con el color del humano (gris
## si se desconecta; sin aro para la IA) y una barra de energía chica bajo el
## aro (solo humanos). Es reemplazable: Footballer solo usa los métodos
## públicos. El origen está en el piso; el frente del muñeco es -Z local.
class_name FootballerModel
extends Node3D

const SKIN := Color("#e0ac69")
const SHORTS := Color("#f1f1f1")
const SOCKS := Color("#202020")
const RING_OFF := Color("#808080")
const KICK_TIME := 0.15
const BAR_W := 1.2

## Recursos compartidos entre todos los muñecos (10 por partido): mallas y
## materiales iguales se crean una sola vez. Las camisetas, una por color.
static var _shared := {}

var anim := "idle"
var _t := 0.0
var _kick_left := 0.0
var _ring_color := Color.WHITE
var _yaw: Node3D       # gira hacia donde mira
var _body: Node3D      # se inclina y salta (animaciones)
var _torso: MeshInstance3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _name_label: Label3D
var _numbers: Array[Label3D] = []
var _bar_root: Node3D
var _bar_fill: MeshInstance3D
var _bar_mat: StandardMaterial3D
var _energy := -1.0

## ring: color del humano ("#rrggbb") o "" para la IA (sin aro ni barra).
func setup(team_color: Color, number: int, label: String, ring: String) -> void:
	_yaw = Node3D.new()
	_yaw.name = "Giro"
	add_child(_yaw)
	_body = Node3D.new()
	_body.name = "Cuerpo"
	_yaw.add_child(_body)
	for side in [-1, 1]:
		var leg := _instance(_res("leg", func(): return _capsule_mesh(0.09, 0.75, _mat(SOCKS))))
		leg.position = Vector3(side * 0.13, 0.38, 0)
		_body.add_child(leg)
	var shorts := _instance(_res("shorts", func():
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.28
		cyl.bottom_radius = 0.3
		cyl.height = 0.25
		cyl.material = _mat(SHORTS)
		return cyl))
	shorts.position.y = 0.8
	_body.add_child(shorts)
	_torso = MeshInstance3D.new()
	_torso.position.y = 1.15
	_body.add_child(_torso)
	set_team_color(team_color)
	for side in [-1, 1]:
		var arm := _instance(_res("arm", func(): return _capsule_mesh(0.08, 0.6, _res("skin", func(): return _mat(SKIN)))))
		arm.position = Vector3(side * 0.36, 1.15, 0)
		arm.rotation.z = side * 0.15
		_body.add_child(arm)
	var head := _instance(_res("head", func():
		var sphere := SphereMesh.new()
		sphere.radius = 0.2
		sphere.height = 0.4
		sphere.material = _res("skin", func(): return _mat(SKIN))
		return sphere))
	head.position.y = 1.72
	_body.add_child(head)
	# Número en la espalda (+Z) y en el pecho (-Z), para que se lea de los dos lados.
	for back in [true, false]:
		var n := Label3D.new()
		n.text = str(number)
		n.font_size = 48
		n.pixel_size = 0.01
		n.outline_size = 10
		n.modulate = Color.WHITE
		n.outline_modulate = Color.BLACK
		n.double_sided = false
		n.position = Vector3(0, 1.2, 0.31 if back else -0.31)
		if not back:
			n.rotation.y = PI
		_body.add_child(n)
		_numbers.append(n)

	_name_label = Label3D.new()
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 96  # ~1 m de alto: la cámara mira desde ~33 m
	_name_label.pixel_size = 0.01  # legible desde el sillón
	_name_label.outline_size = 18
	_name_label.position.y = 2.5
	add_child(_name_label)
	set_label(label)

	_ring = _instance(_res("ring", func():
		var torus := TorusMesh.new()
		torus.inner_radius = 0.5
		torus.outer_radius = 0.65
		return torus))
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = _ring_mat
	_ring.scale = Vector3(1, 0.3, 1)  # aplastado contra el piso
	_ring.position.y = 0.03
	add_child(_ring)

	# Barra de energía apoyada en el piso, del lado de la cámara (+Z), bajo el aro.
	_bar_root = Node3D.new()
	_bar_root.position = Vector3(0, 0.03, 0.9)
	add_child(_bar_root)
	_bar_root.add_child(_instance(_res("bar_bg", func():
		var bg_box := BoxMesh.new()
		bg_box.size = Vector3(BAR_W + 0.08, 0.02, 0.26)
		var bg_mat := StandardMaterial3D.new()
		bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bg_mat.albedo_color = Color(0.05, 0.05, 0.05)
		bg_box.material = bg_mat
		return bg_box)))
	_bar_fill = _instance(_res("bar_fill", func():
		var fill_box := BoxMesh.new()
		fill_box.size = Vector3(BAR_W, 0.03, 0.18)
		return fill_box))
	_bar_mat = StandardMaterial3D.new()
	_bar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bar_fill.material_override = _bar_mat
	_bar_fill.position.y = 0.01
	_bar_root.add_child(_bar_fill)
	set_ring(ring)
	set_energy(1.0)

## Camiseta compartida por color (no se modifica un material compartido).
func set_team_color(c: Color) -> void:
	_torso.mesh = _res("shirt_" + c.to_html(false), func(): return _capsule_mesh(0.3, 0.8, _mat(c)))

## "" = sin aro (IA): también oculta la barra de energía.
func set_ring(color: String) -> void:
	var has_ring := color != ""
	_ring.visible = has_ring
	_bar_root.visible = has_ring
	if has_ring:
		_ring_color = Color(color)
		_ring_mat.albedo_color = _ring_color
		_name_label.modulate = _ring_color.lerp(Color.WHITE, 0.35)

func set_label(text: String) -> void:
	_name_label.text = text
	_name_label.visible = text != ""

## Desconectado: aro gris y nombre apagado (la IA maneja al futbolista).
func set_ring_connected(on: bool) -> void:
	_ring_mat.albedo_color = _ring_color if on else RING_OFF
	_name_label.modulate.a = 1.0 if on else 0.4

func is_ring_visible() -> bool:
	return _ring.visible

func ring_color() -> Color:
	return _ring_mat.albedo_color

## ratio en [0, 1].
func set_energy(ratio: float) -> void:
	var r := clampf(ratio, 0.0, 1.0)
	if not _bar_root.visible or absf(r - _energy) < 0.005:
		return  # IA (sin barra) o sin cambio visible
	_energy = r
	_bar_fill.scale.x = maxf(r, 0.001)
	_bar_fill.position.x = -BAR_W * (1.0 - r) / 2.0
	_bar_mat.albedo_color = Color("#e63946").lerp(Color("#ffd166"), clampf(r * 2.0, 0, 1)) if r < 0.5 \
		else Color("#ffd166").lerp(Color("#06d6a0"), (r - 0.5) * 2.0)

## facing en el plano XZ (Vector2(x, z)).
func set_facing(facing: Vector2) -> void:
	if facing.length() > 0.01:
		_yaw.rotation.y = atan2(-facing.x, -facing.y)

## idle | run | slide | fall | kick ("kick" es un golpe corto que se suma al resto).
func play(a: String) -> void:
	if a == "kick":
		_kick_left = KICK_TIME
		return
	anim = a

func _process(delta: float) -> void:
	if _body == null:
		return
	_t += delta
	_kick_left = maxf(0.0, _kick_left - delta)
	var rot := Vector3.ZERO
	var pos := Vector3.ZERO
	match anim:
		"run":
			rot.z = sin(_t * 12.0) * 0.12
			pos.y = absf(sin(_t * 12.0)) * 0.08
		"slide":
			rot.x = deg_to_rad(70.0)  # tirado hacia atrás, pies adelante
			pos.y = 0.1
		"fall":
			rot.x = deg_to_rad(90.0)
			pos.y = 0.3
	if _kick_left > 0.0 and anim != "slide" and anim != "fall":
		rot.x = -0.35  # inclinado hacia adelante
	_body.rotation = rot
	_body.position = pos

static func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	return m

static func _res(key: String, make: Callable) -> Resource:
	if not _shared.has(key):
		_shared[key] = make.call()
	return _shared[key]

static func _capsule_mesh(r: float, h: float, mat: Material) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.material = mat
	return c

static func _instance(mesh: Mesh) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	return m
