## Inicio en la tele: foto del juego elegido de fondo, QR grande, quién está y qué se puede jugar.
class_name LobbyView
extends Control

const QRCode := preload("res://addons/kenyoni/qr_code/qr_code.gd")
const SLOT_COUNT := 8
## En orden de tecla: 1, 2, 3...
const GAMES := [
	{"name": "Arena", "art": "res://ui/art/arena.jpg", "color": Color("ff9d5c")},
	{"name": "Fútbol", "art": "res://ui/art/futbol.jpg", "color": Color("7dff9a")},
	{"name": "Carreras", "art": "res://games/carreras/fotos/village.jpg", "color": Color("ffd04a")},
	{"name": "Bosque encantado", "art": "res://ui/art/bosque.jpg", "color": Color("8dffd0")},
	{"name": "La magia dormida", "art": "res://ui/art/aventura.jpg", "color": Color("ffb0e0")},
	{"name": "Bosque de cine", "art": "res://ui/art/cine.jpg", "color": Color("ffc77a")},  # prueba de imagen, 1 a 4
]

var _back := Backdrop.new()
var _art := Control.new()  # todo lo que se dibuja a mano: título, tarjeta del QR y lugares
var _qr := TextureRect.new()
var _url := Label.new()
var _ip_hint := Label.new()
var _help := Label.new()
var _error := Label.new()
var _cards: Array = []
var _selected_name := ""
var _slots: Array = []  # un diccionario por lugar; vacío = libre
var _pop: Array = []  # animación de entrada de cada lugar
var _t := 0.0

func _init() -> void:
	for i in SLOT_COUNT:
		_slots.append({})
		_pop.append(0.0)
	for i in GAMES.size():
		var g: Dictionary = GAMES[i]
		var c := PhotoCard.new(g.name, load(g.art), str(i + 1))
		c.accent = g.color
		_cards.append(c)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.draw.connect(_draw_art)
	add_child(_art)
	_qr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_qr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_qr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_qr)
	for c in _cards:
		add_child(c)
	for l in [_url, _ip_hint, _help, _error]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.09, 0.85))
		add_child(l)
	_ip_hint.modulate = Color(1, 1, 1, 0.75)
	_error.add_theme_color_override("font_color", Color("ff8a8a"))
	_error.z_index = 4
	_update_help()
	set_players([], -1)

func _process(dt: float) -> void:
	_t += dt
	for i in SLOT_COUNT:
		_pop[i] = move_toward(_pop[i], 0.0 if _slots[i].is_empty() else 1.0, dt * 3.5)
	_layout()
	_art.queue_redraw()

## Escala con la altura; en pantallas más anchas el contenido queda centrado.
func _u() -> float:
	return minf(size.x / 1920.0, size.y / 1080.0)

func _origin() -> Vector2:
	return (size - Vector2(1920, 1080) * _u()) * 0.5

func _put(c: Control, x: float, y: float, w: float, h: float, font := 0) -> void:
	c.position = _origin() + Vector2(x, y) * _u()
	c.size = Vector2(w, h) * _u()
	if font > 0:
		c.add_theme_font_size_override("font_size", int(font * _u()))

func _layout() -> void:
	_put(_qr, 170, 244, 440, 440)  # la imagen ya trae el margen blanco que pide el QR
	_put(_url, 60, 702, 660, 50, 40)
	_put(_ip_hint, 60, 750, 660, 32, 23)
	_put(_help, 60, 1026, 1800, 36, 23)
	_put(_error, 160, 180, 1600, 70, 34)
	var n := _cards.size()
	var gap := 34.0 if n < 5 else 24.0
	var w := minf(356.0, (1860.0 - gap * (n - 1)) / n)
	for i in n:
		_put(_cards[i], 960 + (i - (n - 1) * 0.5) * (w + gap) - w * 0.5, 806, w, 200)
		_cards[i].selected = _cards[i].title == _selected_name

func _draw_art() -> void:
	_art.draw_set_transform(_origin(), 0.0, Vector2.ONE * _u())
	RaceHud.text(_art, Vector2(390, 140), "PARTY HUB", 112, Color("fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
	RaceHud.text(_art, Vector2(390, 206), "Escaneá con el celular y jugá", 34, Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
	var glow := StyleBoxFlat.new()
	glow.bg_color = Color.WHITE
	glow.set_corner_radius_all(34)
	glow.shadow_color = Color(_accent(), 0.42 + 0.16 * sin(_t * 2.0))
	glow.shadow_size = 34
	_art.draw_style_box(glow, Rect2(158, 232, 464, 464))
	var here := _slots.filter(func(p): return not p.is_empty()).size()
	RaceHud.text(_art, Vector2(820, 206), "Jugadores", 52, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT)
	RaceHud.text(_art, Vector2(1846, 206), "%d / %d" % [here, SLOT_COUNT], 44, _accent(), HORIZONTAL_ALIGNMENT_RIGHT)
	for i in SLOT_COUNT:
		_draw_slot(i, Vector2(820 + (i % 2) * 523, 244 + (i / 2) * 134))
	_art.draw_set_transform(Vector2.ZERO)

func _draw_slot(i: int, at: Vector2) -> void:
	const BOX := Vector2(503, 116)
	var p: Dictionary = _slots[i]
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(28)
	var center := at + Vector2(62, BOX.y * 0.5)
	if p.is_empty():
		s.bg_color = Color(0.03, 0.05, 0.14, 0.5)
		s.set_border_width_all(2)
		s.border_color = Color(1, 1, 1, 0.16)
		_art.draw_style_box(s, Rect2(at, BOX))
		_art.draw_arc(center, 36, 0, TAU, 40, Color(1, 1, 1, 0.16), 3, true)
		_art.draw_string(RaceHud.font(), at + Vector2(122, 70), "Lugar libre", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1, 0.38))
		return
	var tone: Color = p.color if p.connected else Color(p.color).lerp(Color("555a68"), 0.8)
	var grow := 1.0 + 0.10 * sin(_pop[i] * PI)
	var r := Rect2(at - BOX * (grow - 1.0) * 0.5, BOX * grow)
	s.bg_color = Color(tone.darkened(0.45), 0.92)
	s.set_border_width_all(4)
	s.border_color = tone.lightened(0.15)
	s.shadow_color = Color(tone, 0.45 if p.connected else 0.0)
	s.shadow_size = 14
	_art.draw_style_box(s, r)
	_art.draw_circle(center, 40, tone.lightened(0.25), true, -1, true)
	_art.draw_circle(center, 35, tone, true, -1, true)
	RaceHud.text(_art, center + Vector2(0, 16), String(p.name).left(1).to_upper(), 44, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var fade := 1.0 if p.connected else 0.5
	var f := RaceHud.font()
	var px := 40
	while px > 20 and f.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 300:
		px -= 2
	var note: String = "" if p.connected and not p.host else ("Anfitrión · elige el juego" if p.connected else "Reconectando…")
	RaceHud.text(_art, at + Vector2(122, 58 if note != "" else 72), p.name, px, Color(1, 1, 1, fade), HORIZONTAL_ALIGNMENT_LEFT)
	if note != "":
		_art.draw_string(f, at + Vector2(122, 92), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, 0.75))
	if p.host:
		_star(at + Vector2(BOX.x - 48, BOX.y * 0.5), 25)

func _star(c: Vector2, r: float) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2.from_angle(-PI * 0.5 + PI * i / 5.0) * (r if i % 2 == 0 else r * 0.46))
	_art.draw_colored_polygon(pts, Color("ffd04a"))

func _accent() -> Color:
	for c in _cards:
		if c.title == _selected_name:
			return c.accent
	return Color("ffd04a")

func set_url(url: String, has_other_ips: bool) -> void:
	_url.text = url
	_ip_hint.text = "¿No conecta? Tab = probar otra dirección" if has_other_ips else ""
	var qr := QRCode.new(QRCode.ErrorCorrection.MEDIUM)
	qr.put_byte(url.to_utf8_buffer())
	_qr.texture = ImageTexture.create_from_image(QRCode.generate_image(qr.encode(), 1))

func set_players(players: Array, host_id: int) -> void:
	for i in SLOT_COUNT:
		_slots[i] = {}
	for p in players:
		if p.id >= 1 and p.id <= SLOT_COUNT:
			_slots[p.id - 1] = {"name": p.name, "color": Color(p.color), "connected": p.connected, "host": p.id == host_id}

## Nombre del juego que arranca Enter (lo elige main.gd con las teclas).
func set_selected_game(display_name: String) -> void:
	_selected_name = display_name
	for i in GAMES.size():
		if GAMES[i].name == display_name:
			_back.show_photo(load(GAMES[i].art))
	_update_help()

func help_text() -> String:
	return _help.text

func _update_help() -> void:
	var keys := []
	for i in GAMES.size():
		keys.append("%d = %s" % [i + 1, GAMES[i].name])
	var enter := "Enter = empezar (%s)" % _selected_name if _selected_name != "" else "Enter = empezar"
	_help.text = "★ elige desde el celular  ·  Esc = salir  ·  %s  ·  %s" % ["  ".join(keys), enter]

func show_error(text: String) -> void:
	_error.text = text
