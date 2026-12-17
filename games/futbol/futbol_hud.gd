## HUD, cámara y entorno (fondo y luces) del Fútbol, fuera de futbol.gd para que no crezca.
## HUD: marcador y reloj arriba al centro, y un mensaje grande centrado que se
## borra solo. Cámara: al costado (+Z), en altura, siguiendo la X de la pelota
## con suavizado y acotada para no salirse de la cancha.
class_name FutbolHud
extends CanvasLayer

const CAM_HEIGHT := 22.0
const CAM_Z := 24.0
const CAM_LOOK_Z := 1.0
const CAM_FOV := 50.0
const CAM_FOLLOW := 0.6     # fracción de la X de la pelota que sigue la cámara
const CAM_MAX_X := 8.0      # nunca se corre más que esto del centro
const CAM_SMOOTH := 3.0     # 1/s

var camera: Camera3D
var _score := Label.new()
var _message := Label.new()
var _message_left := 0.0

## parent: el juego (Node3D) donde va la cámara.
func build(parent: Node3D) -> void:
	camera = Camera3D.new()
	camera.fov = CAM_FOV
	parent.add_child(camera)
	camera.current = true
	_place_camera(0.0)
	add_child(_score)
	# Después de add_child: set_anchors_preset solo deja el rect en 0×0.
	_score.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_score.offset_left = -600
	_score.offset_right = 600
	_score.offset_top = 20
	_score.offset_bottom = 120
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_score.add_theme_font_size_override("font_size", 52)
	_score.add_theme_constant_override("outline_size", 12)
	_score.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_message)
	_message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_message.offset_left = 200
	_message.offset_right = -200
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # nombres largos no se salen
	_message.add_theme_font_size_override("font_size", 120)
	_message.add_theme_constant_override("outline_size", 18)
	_message.add_theme_color_override("font_outline_color", Color.BLACK)

## Fondo, luz ambiente y sol (sombras) del juego.
static func build_world(parent: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#14162b")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.75)
	env.ambient_light_energy = 0.6
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	parent.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 25, 0)
	sun.shadow_enabled = true
	parent.add_child(sun)

func set_score(red: int, blue: int, clock: String) -> void:
	var t := "ROJO %d – %d AZUL\n%s" % [red, blue, clock]
	if _score.text != t:
		_score.text = t

## seconds <= 0: queda hasta el próximo mensaje.
func show_message(text: String, seconds := 1.5) -> void:
	_message.text = text
	_message_left = seconds if seconds > 0.0 else INF

func message() -> String:
	return _message.text

func score_text() -> String:
	return _score.text

## Llamar una vez por frame con la X de la pelota.
func update(delta: float, ball_x: float) -> void:
	if _message_left != INF:
		_message_left -= delta
		if _message_left <= 0.0:
			_message.text = ""
			_message_left = INF
	var target := clampf(ball_x * CAM_FOLLOW, -CAM_MAX_X, CAM_MAX_X)
	_place_camera(lerpf(camera.position.x, target, clampf(delta * CAM_SMOOTH, 0.0, 1.0)))

func _place_camera(x: float) -> void:
	camera.position = Vector3(x, CAM_HEIGHT, CAM_Z)
	camera.look_at(Vector3(x, 0.0, CAM_LOOK_Z))
