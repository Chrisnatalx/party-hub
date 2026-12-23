## Entrada a la aventura: continuar lo guardado o elegir capítulo. Maneja cualquiera.
class_name AdventureMenu
extends Control

const TIME := 20.0

var at := 0
var clock := 0.0
var choice := {}  # lo elegido: {chapter, step, stars}
var _rows: Array = []  # [título, detalle, elección]
var _saved := false
var _picked := false
var _was := {}
var _pushed := {}
var _back := Backdrop.new(0.02)
var _front := Control.new()

## saved: lo que devuelve AdventureSave.read().
func setup(saved: Dictionary, photo: Texture2D) -> void:
	_saved = not saved.is_empty()
	var list := AdventureChapters.all()
	if _saved:
		var n: int = saved.stars.size()
		_rows.append(["Continuar", "Capítulo %d · %s   ·   %d %s" % [saved.chapter + 1, list[saved.chapter].titles[saved.step], n, "estrella escondida" if n == 1 else "estrellas escondidas"], saved])
	for i in list.size():
		_rows.append(["Capítulo %d" % (i + 1), list[i].name, {"chapter": i, "step": 0, "stars": []}])
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	_back.show_photo(photo)
	_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front.draw.connect(_draw_front)
	add_child(_front)

func on_input(id: int, input: Dictionary) -> void:
	var push := int(signf(input.y)) if absf(input.y) > 0.6 else 0
	if push != 0 and push != _pushed.get(id, 0):  # un renglón por empujón
		at = clampi(at + push, 0, _rows.size() - 1)
	_pushed[id] = push
	if input.a and not _was.get(id, false) and clock > 0.6:
		_picked = true
	_was[id] = input.a

## true cuando ya se eligió (o pasó el tiempo: vale el primer renglón).
func tick(dt: float) -> bool:
	clock += dt
	if clock > TIME:
		at = 0
		_picked = true
	choice = _rows[at][2]
	return _picked

func _process(_dt: float) -> void:
	_front.queue_redraw()

func _draw_front() -> void:
	var u := minf(size.x / 1920.0, size.y / 1080.0)
	var c := size.x * 0.5
	RaceHud.text(_front, Vector2(c, 210 * u), "La magia dormida", int(110 * u), Color("fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
	RaceHud.text(_front, Vector2(c, 276 * u), "Hay una aventura guardada" if _saved else "¿Por dónde empiezan?", int(38 * u), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
	var gap := minf(170.0, 640.0 / _rows.size()) * u
	for i in _rows.size():
		var r := Rect2(c - 520 * u, 330 * u + i * gap, 1040 * u, gap - 18 * u)
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(int(minf(34 * u, r.size.y * 0.3)))
		s.bg_color = Color(0.05, 0.08, 0.22, 0.85) if i != at else Color(0.12, 0.26, 0.42, 0.95)
		s.set_border_width_all(int((6 if i == at else 2) * u))
		s.border_color = Color("ffd94a") if i == at else Color(1, 1, 1, 0.2)
		_front.draw_style_box(s, r)
		var k := r.size.y / 152.0
		RaceHud.text(_front, Vector2(c, r.position.y + 72 * k), _rows[i][0], int(52 * k), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		RaceHud.text(_front, Vector2(c, r.position.y + 120 * k), _rows[i][1], int(31 * k), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
	RaceHud.text(_front, Vector2(c, size.y - 60 * u), "Joystick = elegir   ·   A = confirmar", int(30 * u), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
