## Menú que se abre con Escape: pausa durante un juego, o salir del programa desde el inicio.
## Se maneja con flechas y Enter o con el mouse; los celulares tienen su propio panel.
## Sólo avisa qué se eligió: quién pausa y quién corta es main.gd.
class_name PauseMenu
extends Control

signal chosen(what: String)  # "resume", "restart", "leave", "quit"

const PLAYING := [["resume", "Seguir jugando"], ["restart", "Empezar de nuevo"], ["leave", "Volver al inicio"], ["quit", "Salir de Party Hub"]]
const LOBBY := [["resume", "Quedarse"], ["quit", "Salir de Party Hub"]]
const ROW := Vector2(620, 84)

var at := 0
var title := ""
var note := ""
var rows: Array = []
var asked := ""  # opción que espera la confirmación
var _show := 0.0
var _glow: Array = []
var _blur := ColorRect.new()
var _front := Control.new()

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for c in [_blur, _front]:
		c.set_anchors_preset(Control.PRESET_FULL_RECT)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
	var m := ShaderMaterial.new()
	m.shader = load("res://ui/pause_blur.gdshader")
	_blur.material = m
	_front.draw.connect(_draw_front)

## playing = hay una partida en pausa; si no, es la pregunta de salir desde el inicio.
func open(playing: bool, game_name := "", who := "") -> void:
	rows = PLAYING if playing else LOBBY
	title = "Pausa" if playing else "¿Salir?"
	note = game_name if who == "" else "%s   ·   pausó %s" % [game_name, who]
	at = 0
	asked = ""
	_glow = rows.map(func(_r): return 0.0)
	_show = 0.0
	visible = true

func close() -> void:
	visible = false

func is_open() -> bool:
	return visible

func label(i: int) -> String:
	return "¿Seguro?  Otra vez para confirmar" if rows[i][0] == asked else rows[i][1]

func move(step: int) -> void:
	at = posmod(at + step, rows.size())
	asked = ""

## Lo que corta la partida o cierra el programa pide confirmación; seguir, no.
func press() -> void:
	var what: String = rows[at][0]
	if what != "resume" and rows.size() > 2 and asked != what:
		asked = what
		return
	chosen.emit(what)

## true si la tecla era para el menú.
func key(code: Key) -> bool:
	if not visible:
		return false
	match code:
		KEY_UP, KEY_W: move(-1)
		KEY_DOWN, KEY_S: move(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: press()
		KEY_ESCAPE: chosen.emit("resume")
	return true

func _u() -> float:
	return minf(size.x / 1920.0, size.y / 1080.0)

func row_rect(i: int) -> Rect2:
	var u := _u()
	var top := size.y * 0.5 + (-rows.size() * 50.0 + 70.0 + i * 100.0) * u
	return Rect2(Vector2(size.x * 0.5 - ROW.x * 0.5 * u, top), ROW * u)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		for i in rows.size():
			if row_rect(i).has_point(e.position):
				if at != i:
					move(i - at)
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
					press()
				break
	accept_event()

func _process(dt: float) -> void:
	if not visible:
		return
	_show = minf(1.0, _show + dt * 5.0)
	for i in _glow.size():
		_glow[i] = lerpf(_glow[i], 1.0 if i == at else 0.0, 1.0 - exp(-14.0 * dt))
	(_blur.material as ShaderMaterial).set_shader_parameter("amount", smoothstep(0.0, 1.0, _show))
	_front.queue_redraw()

func _draw_front() -> void:
	var u := _u()
	var k := 1.0 - pow(1.0 - _show, 3.0)
	_front.modulate.a = k
	_front.draw_set_transform(Vector2(0, 40.0 * u * (1.0 - k)))
	var c := size.x * 0.5
	var first := row_rect(0).position.y
	RaceHud.text(_front, Vector2(c, first - 116 * u), title, int(104 * u), Color("fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
	if note != "":
		RaceHud.text(_front, Vector2(c, first - 50 * u), note, int(34 * u), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
	for i in rows.size():
		var g: float = _glow[i]
		var r := row_rect(i).grow(6.0 * u * g)
		var hot := Color("ff8a7a") if rows[i][0] == asked else Color("ffd98a")
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(int(30 * u))
		s.bg_color = Color(0.05, 0.07, 0.17, 0.72).lerp(Color(hot.r * 0.42, hot.g * 0.32, hot.b * 0.30, 0.94), g)
		s.set_border_width_all(int(maxf(1.0, 3 * u)))
		s.border_color = Color(1, 1, 1, 0.16).lerp(hot, g)
		s.shadow_color = Color(hot, 0.35 * g)
		s.shadow_size = int(22 * u * g)
		_front.draw_style_box(s, r)
		RaceHud.text(_front, r.get_center() + Vector2(0, 14 * u), label(i), int(40 * u), Color(1, 1, 1, 0.75).lerp(Color.WHITE, g), HORIZONTAL_ALIGNMENT_CENTER)
	RaceHud.text(_front, Vector2(c, row_rect(rows.size() - 1).end.y + 62 * u), "Flechas y Enter, o el mouse   ·   Esc = %s" % rows[0][1].to_lower(), int(26 * u), Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
