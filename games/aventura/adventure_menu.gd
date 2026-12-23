## Al entrar con una aventura guardada: continuar o empezar de nuevo. Maneja cualquiera.
class_name AdventureMenu
extends Control

const TIME := 20.0

var at := 0  # 0 continuar, 1 empezar de nuevo
var clock := 0.0
var _mission := ""
var _stars := 0
var _picked := false
var _was := {}
var _back := Backdrop.new(0.02)
var _front := Control.new()

func setup(mission: String, stars: int, photo: Texture2D) -> void:
	_mission = mission
	_stars = stars
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	_back.show_photo(photo)
	_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front.draw.connect(_draw_front)
	add_child(_front)

func on_input(id: int, input: Dictionary) -> void:
	if absf(input.y) > 0.6:
		at = 1 if input.y > 0.0 else 0
	if input.a and not _was.get(id, false) and clock > 0.6:
		_picked = true
	_was[id] = input.a

## true cuando ya se eligió (o pasó el tiempo: se continúa).
func tick(dt: float) -> bool:
	clock += dt
	if clock > TIME:
		at = 0
		_picked = true
	return _picked

func _process(_dt: float) -> void:
	_front.queue_redraw()

func _draw_front() -> void:
	var u := minf(size.x / 1920.0, size.y / 1080.0)
	var c := size.x * 0.5
	RaceHud.text(_front, Vector2(c, 230 * u), "La magia dormida", int(110 * u), Color("fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
	RaceHud.text(_front, Vector2(c, 300 * u), "Hay una aventura guardada", int(38 * u), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
	for i in 2:
		var r := Rect2(c - 480 * u, (400 + i * 190) * u, 960 * u, 160 * u)
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(int(34 * u))
		s.bg_color = Color(0.05, 0.08, 0.22, 0.85) if i != at else Color(0.12, 0.26, 0.42, 0.95)
		s.set_border_width_all(int((6 if i == at else 2) * u))
		s.border_color = Color("ffd94a") if i == at else Color(1, 1, 1, 0.2)
		_front.draw_style_box(s, r)
		RaceHud.text(_front, Vector2(c, r.position.y + 74 * u), ["Continuar", "Empezar de nuevo"][i], int(56 * u), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		RaceHud.text(_front, Vector2(c, r.position.y + 124 * u), ["%s   ·   %d %s" % [_mission, _stars, "estrella escondida" if _stars == 1 else "estrellas escondidas"], "Borra lo guardado"][i], int(30 * u), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
	RaceHud.text(_front, Vector2(c, size.y - 60 * u), "Joystick = elegir   ·   A = confirmar", int(30 * u), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
