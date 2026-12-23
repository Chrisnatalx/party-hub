## Elección de personaje con el celular: joystick para moverse, A confirma, B suelta.
## Un personaje confirmado no lo puede tomar otra persona. No corre sola: tick(dt).
class_name BosquePick
extends Control

const TIME := 30.0
const COLS := 4

var question := "¿Quién sos en el bosque?"
var ready_text := "¡Al bosque!"
var photo := "res://ui/art/bosque.jpg"
var show_weapons := true
var clock := 0.0
var choice := {}  # id -> personaje, cuando terminó
var _who := {}  # id -> {name, color, at, locked, armed, present, no}
var _cards: Array = []
var _back := Backdrop.new(0.02)
var _front := Control.new()
var _end := -1.0

func setup(players: Array) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	_back.show_photo(load(photo))
	for i in BosqueSim.KINDS.size():
		var path := "res://games/bosque/fotos/%s.jpg" % BosqueSim.KINDS[i].id
		var c := PhotoCard.new(BosqueSim.KINDS[i].name, load(path) if ResourceLoader.exists(path) else null)
		c.accent = BosqueSim.KINDS[i].color
		add_child(c)
		_cards.append(c)
	_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front.z_index = 3
	_front.draw.connect(_draw_front)
	add_child(_front)
	for i in players.size():  # cada persona arranca parada en uno distinto
		_who[players[i].id] = {"name": players[i].name, "color": Color(players[i].color), "at": i % 8, "locked": false, "armed": true, "present": true, "no": 0.0, "was": false}

func set_present(id: int, on: bool) -> void:
	if _who.has(id):
		_who[id].present = on
		if not on:
			_who[id].locked = false

func taken(k: int, but := -1) -> bool:
	return _who.keys().any(func(id): return id != but and _who[id].locked and _who[id].at == k)

func on_input(id: int, input: Dictionary) -> void:
	if not choice.is_empty() or not _who.has(id):
		return
	var w: Dictionary = _who[id]
	if input.b:
		w.locked = false
	elif input.a and not w.was and not w.locked:
		if taken(w.at, id):
			w.no = 1.0
		else:
			w.locked = true
			for o in _who.values():  # quien estaba mirando el mismo pasa al próximo libre
				while not o.locked and taken(o.at):
					o.at = (o.at + 1) % 8
	w.was = input.a
	if w.locked:
		return
	var d := Vector2(input.x, input.y)
	if d.length() < 0.35:
		w.armed = true
	elif w.armed and d.length() > 0.6:
		w.armed = false
		w.at = posmod(w.at + int(signf(d.x)), 8) if absf(d.x) >= absf(d.y) else (w.at + COLS) % 8

## Devuelve true cuando hay que arrancar (choice ya está completo).
func tick(dt: float) -> bool:
	clock += dt
	for w in _who.values():
		w.no = maxf(0.0, w.no - dt * 2.5)
	if _end >= 0.0:
		_end -= dt
		return _end <= 0.0
	var here := _who.values().filter(func(w): return w.present)
	if clock >= TIME or (clock > 1.0 and not here.is_empty() and here.all(func(w): return w.locked)):
		_decide()
	return false

## Quien no confirmó se queda con el que miraba si está libre; si no, con el próximo libre.
func _decide() -> void:
	for id in _who:
		var w: Dictionary = _who[id]
		while not w.locked:
			if taken(w.at, id):
				w.at = (w.at + 1) % 8
			else:
				w.locked = true
		choice[id] = w.at
	_end = 1.2

func _process(_dt: float) -> void:
	var u := minf(size.x / 1920.0, size.y / 1080.0)
	var card := Vector2(396, 297) * u
	for i in _cards.size():
		var c: PhotoCard = _cards[i]
		c.size = card
		c.position = Vector2(size.x * 0.5 + ((i % COLS) - 1.5) * (card.x + 36 * u) - card.x * 0.5, (176 + (i / COLS) * 412) * u)
		c.selected = _who.values().any(func(w): return w.at == i and w.present)
		c.dimmed = not choice.is_empty() and not c.selected
	_front.queue_redraw()

func _draw_front() -> void:
	var u := minf(size.x / 1920.0, size.y / 1080.0)
	RaceHud.text(_front, Vector2(size.x * 0.5, 100 * u), question if choice.is_empty() else ready_text, int(76 * u), Color("fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
	if choice.is_empty():
		var w := 620.0 * u
		_front.draw_rect(Rect2(size.x * 0.5 - w * 0.5, 128 * u, w, 9 * u), Color(1, 1, 1, 0.15))
		_front.draw_rect(Rect2(size.x * 0.5 - w * 0.5, 128 * u, w * clampf(1.0 - clock / TIME, 0, 1), 9 * u), Color("ffd04a"))
	RaceHud.text(_front, Vector2(size.x * 0.5, size.y - 26 * u), "Joystick = elegir   ·   A = confirmar   ·   B = cambiar", int(28 * u), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
	for i in _cards.size():
		var c: PhotoCard = _cards[i]
		if show_weapons:
			RaceHud.text(_front, c.position + Vector2(c.size.x * 0.5, 40 * u), BosqueSim.KINDS[i].weapon, int(25 * u), c.accent.lightened(0.6), HORIZONTAL_ALIGNMENT_CENTER)
		var here := _who.values().filter(func(w): return w.at == i and w.present)
		for j in here.size():
			var w: Dictionary = here[j]
			var step := minf(74.0 * u, c.size.x / here.size())
			var p := c.position + Vector2(c.size.x * 0.5 + (j - (here.size() - 1) * 0.5) * step + sin(w.no * 30.0) * w.no * 9.0 * u, c.size.y + 36 * u)
			_front.draw_circle(p, 27 * u, Color(0.02, 0.03, 0.09, 0.9))
			_front.draw_circle(p, 23 * u, w.color)
			RaceHud.text(_front, p + Vector2(0, 11 * u), String(w.name).left(1).to_upper(), int(30 * u), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
			if w.locked:
				_front.draw_arc(p, 30 * u, 0, TAU, 32, Color("7dff9a"), 5 * u, true)
				RaceHud.text(_front, p + Vector2(0, 54 * u), "¡Listo!", int(20 * u), Color("7dff9a"), HORIZONTAL_ALIGNMENT_CENTER)
