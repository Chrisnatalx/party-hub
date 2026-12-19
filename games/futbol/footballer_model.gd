## Muñeco visual del futbolista, armado en código (sin assets): botines,
## medias, piernas y brazos articulados (balancean al correr), short, camiseta
## del equipo (también las mangas), cabeza con pelo, número en la espalda y en
## el pecho, nombre encima, aro en el piso con el color del humano (gris si se
## desconecta; sin aro para la IA) y una barra de energía chica bajo el aro
## (solo humanos). Es reemplazable: Footballer y el HUD solo usan los métodos
## públicos. El origen está en el piso; el frente del muñeco es -Z local.
## Mallas y materiales compartidos entre todos los muñecos (_res), en baja
## resolución: son 10 por partido y se ven chicos.
class_name FootballerModel
extends Node3D

const SKIN := Color("#e0ac69")
const SHORTS := Color("#f1f1f1")
const SOCKS := Color("#f1f1f1")
const BOOTS := Color("#151515")
const HAIR := [Color("#2b1b10"), Color("#5a3a1e"), Color("#111111"), Color("#c8a15a"), Color("#7a2e12")]
const SKINS := [Color("#e0ac69"), Color("#f1c27d"), Color("#c68642"), Color("#8d5524"), Color("#ffdbac")]
const RING_OFF := Color("#808080")
const KICK_TIME := 0.15
const BAR_W := 1.2
const HIP_Y := 0.9
const SHOULDER_Y := 1.52
const RUN_FREQ := 11.0       # rad/s del paso
const LEG_SWING := 0.75      # rad
const ARM_SWING := 0.65
const HEAD_TOP := 1.97       # coronilla (cabeza en 1,8 + radio 0,17)
const SEG := 10              # lados de las mallas redondas (baja resolución)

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
var _sleeves: Array[MeshInstance3D] = []
var _legs: Array[Node3D] = []   # pivote en la cadera: [izq, der]
var _arms: Array[Node3D] = []   # pivote en el hombro: [izq, der]
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _name_label: Label3D
var _numbers: Array[Label3D] = []
var _bar_root: Node3D
var _bar_fill: MeshInstance3D
var _bar_mat: StandardMaterial3D
var _energy := -1.0
var _name_on := true   # show_name(false): el nombre lo dibuja otro (el HUD)

## ring: color del humano ("#rrggbb") o "" para la IA (sin aro ni barra).
func setup(team_color: Color, number: int, label: String, ring: String) -> void:
	_yaw = Node3D.new()
	_yaw.name = "Giro"
	add_child(_yaw)
	_body = Node3D.new()
	_body.name = "Cuerpo"
	_yaw.add_child(_body)
	var skin_c: Color = SKINS[number % SKINS.size()]
	var skin: Material = _res("skin_" + skin_c.to_html(false), func(): return _mat(skin_c))
	var hair_c: Color = HAIR[(number * 3 + 1) % HAIR.size()]
	# Piernas: muslo (piel), media y botín colgando de un pivote en la cadera.
	for side in [-1, 1]:
		var hip := Node3D.new()
		hip.position = Vector3(side * 0.12, HIP_Y, 0)
		_body.add_child(hip)
		_legs.append(hip)
		var thigh := _instance(_res("thigh", func(): return _capsule_mesh(0.085, 0.46, null)))
		thigh.material_override = skin
		thigh.position.y = -0.2
		hip.add_child(thigh)
		var sock := _instance(_res("sock", func(): return _capsule_mesh(0.08, 0.46, _mat(SOCKS))))
		sock.position.y = -0.58
		hip.add_child(sock)
		var boot := _instance(_res("boot", func():
			var b := BoxMesh.new()
			b.size = Vector3(0.15, 0.11, 0.3)
			b.material = _mat(BOOTS)
			return b))
		boot.position = Vector3(0, -HIP_Y + 0.055, -0.06)
		hip.add_child(boot)
	var shorts := _instance(_res("shorts", func():
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.25
		cyl.bottom_radius = 0.27
		cyl.height = 0.28
		cyl.radial_segments = SEG
		cyl.rings = 1
		cyl.material = _mat(SHORTS)
		return cyl))
	shorts.position.y = HIP_Y + 0.02
	shorts.scale = Vector3(1.0, 1.0, 0.8)
	_body.add_child(shorts)
	_torso = MeshInstance3D.new()
	_torso.position.y = 1.3
	_torso.scale = Vector3(1.1, 1.0, 0.75)  # pecho más ancho que profundo
	_body.add_child(_torso)
	# Brazos: manga (color del equipo) y antebrazo, desde un pivote en el hombro.
	for side in [-1, 1]:
		var sh := Node3D.new()
		sh.position = Vector3(side * 0.33, SHOULDER_Y, 0)
		sh.rotation.z = side * 0.12
		_body.add_child(sh)
		_arms.append(sh)
		var sleeve := _instance(_res("sleeve", func(): return _capsule_mesh(0.085, 0.3, null)))
		sleeve.position.y = -0.1
		sh.add_child(sleeve)
		_sleeves.append(sleeve)
		var fore := _instance(_res("forearm", func(): return _capsule_mesh(0.065, 0.48, null)))
		fore.material_override = skin
		fore.position.y = -0.38
		sh.add_child(fore)
	set_team_color(team_color)
	var neck := _instance(_res("neck", func():
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.07
		cyl.bottom_radius = 0.08
		cyl.height = 0.14
		cyl.radial_segments = 8
		cyl.rings = 1
		return cyl))
	neck.material_override = skin
	neck.position.y = 1.65
	_body.add_child(neck)
	var head := _instance(_res("head", func():
		var sphere := SphereMesh.new()
		sphere.radius = 0.17
		sphere.height = 0.36
		sphere.radial_segments = 14
		sphere.rings = 8
		return sphere))
	head.material_override = skin
	head.position.y = 1.8
	_body.add_child(head)
	var hair := _instance(_res("hair", func():
		var sphere := SphereMesh.new()
		sphere.radius = 0.185
		sphere.height = 0.2
		sphere.is_hemisphere = true
		sphere.radial_segments = 14
		sphere.rings = 4
		return sphere))
	hair.material_override = _res("hair_" + hair_c.to_html(false), func(): return _mat(hair_c))
	hair.position = Vector3(0, 1.83, 0.02)
	hair.rotation.x = 0.25  # más pelo atrás que adelante (se ve la cara)
	_body.add_child(hair)
	# Número en la espalda (+Z) y en el pecho (-Z), para que se lea de los dos lados.
	for back in [true, false]:
		var n := Label3D.new()
		n.text = str(number)
		n.font_size = 44
		n.pixel_size = 0.01
		n.outline_size = 10
		n.modulate = Color.WHITE
		n.outline_modulate = Color.BLACK
		n.double_sided = false
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.position = Vector3(0, 1.32, 0.2 if back else -0.2)
		if not back:
			n.rotation.y = PI
		_body.add_child(n)
		_numbers.append(n)

	_name_label = Label3D.new()
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 96  # ~1 m de alto
	_name_label.pixel_size = 0.01  # legible desde el sillón
	_name_label.outline_size = 18
	_name_label.position.y = 2.6
	_name_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_name_label)
	set_label(label)

	_ring = _instance(_res("ring", func():
		var torus := TorusMesh.new()
		torus.inner_radius = 0.48
		torus.outer_radius = 0.72  # aro grueso: se ve desde el sillón
		torus.rings = 40
		torus.ring_segments = 4
		return torus))
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override = _ring_mat
	_ring.scale = Vector3(1, 0.25, 1)  # aplastado contra el piso
	_ring.position.y = 0.03
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)

	# Barra de energía apoyada en el piso, del lado de la cámara (+Z), bajo el aro.
	_bar_root = Node3D.new()
	_bar_root.position = Vector3(0, 0.03, 0.95)
	add_child(_bar_root)
	var bar_bg := _instance(_res("bar_bg", func():
		var bg_box := BoxMesh.new()
		bg_box.size = Vector3(BAR_W + 0.08, 0.02, 0.26)
		var bg_mat := StandardMaterial3D.new()
		bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bg_mat.albedo_color = Color(0.05, 0.05, 0.05)
		bg_box.material = bg_mat
		return bg_box))
	bar_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar_root.add_child(bar_bg)
	_bar_fill = _instance(_res("bar_fill", func():
		var fill_box := BoxMesh.new()
		fill_box.size = Vector3(BAR_W, 0.03, 0.18)
		return fill_box))
	_bar_mat = StandardMaterial3D.new()
	_bar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bar_fill.material_override = _bar_mat
	_bar_fill.position.y = 0.01
	_bar_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar_root.add_child(_bar_fill)
	set_ring(ring)
	set_energy(1.0)

## Camiseta compartida por color (no se modifica un material compartido).
func set_team_color(c: Color) -> void:
	var key := c.to_html(false)
	var mat: Material = _res("shirt_mat_" + key, func(): return _mat(c))
	_torso.mesh = _res("shirt_" + key, func(): return _capsule_mesh(0.27, 0.72, mat))
	for s in _sleeves:
		s.material_override = mat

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
	_name_label.visible = _name_on and text != ""

## false: el nombre 3D no se muestra nunca más (aunque se llame a set_label),
## porque lo dibuja el HUD en 2D.
func show_name(on: bool) -> void:
	_name_on = on
	_name_label.visible = on and _name_label.text != ""

## Altura (m, desde el piso) de la coronilla: el HUD pone encima el chevron y
## el nombre, y la usa para proyectar la cabeza y el cuerpo.
func head_height() -> float:
	return HEAD_TOP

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
	var swing := 0.0          # piernas y brazos: + = pierna izquierda adelante
	var arms_out := 0.12      # brazos separados del cuerpo
	match anim:
		"run":
			var ph := _t * RUN_FREQ
			swing = sin(ph)
			rot.x = -0.12         # inclinado hacia adelante al correr
			pos.y = absf(sin(ph)) * 0.06
		"idle":
			pos.y = sin(_t * 2.5) * 0.008  # respira
		"slide":
			rot.x = deg_to_rad(70.0)  # tirado hacia atrás, pies adelante
			pos.y = 0.1
			arms_out = 0.9
		"fall":
			rot.x = deg_to_rad(90.0)
			pos.y = 0.3
			arms_out = 1.2
	var kick_right := 0.0
	if _kick_left > 0.0 and anim != "slide" and anim != "fall":
		rot.x = -0.3  # inclinado hacia adelante
		kick_right = sin((1.0 - _kick_left / KICK_TIME) * PI) * 1.3  # la derecha patea
	# rotation.x > 0 lleva el pie hacia -Z (adelante).
	_legs[0].rotation.x = swing * LEG_SWING
	_legs[1].rotation.x = -swing * LEG_SWING + kick_right
	_arms[0].rotation.x = -swing * ARM_SWING
	_arms[1].rotation.x = swing * ARM_SWING
	_arms[0].rotation.z = -arms_out
	_arms[1].rotation.z = arms_out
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
	c.radial_segments = SEG
	c.rings = 2
	if mat != null:
		c.material = mat
	return c

static func _instance(mesh: Mesh) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	return m
