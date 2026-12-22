## Votación de la pista: cada persona mueve su ficha con el joystick, A vota y B se arrepiente.
## Cuando votaron todos (o se acaba el tiempo) gana la más votada; los empates se sortean.
## No corre sola: el juego llama a tick(dt).
class_name RaceVote
extends Control

const TIME := 20.0
const REVEAL := 2.4
const COLS := 3

var clock := 0.0
var winner := ""
var rng := RandomNumberGenerator.new()
var _voters := {}  # id -> {name, color, at, voted, armed, present}
var _cards: Array = []
var _back := Backdrop.new(0.02)
var _front := Control.new()
var _reveal := 0.0
var _tied: Array = []

func setup(players: Array) -> void:
	rng.randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	for i in RaceTracks.IDS.size():
		var id: String = RaceTracks.IDS[i]
		var c := PhotoCard.new(RaceTracks.NAMES[id], RaceTracks.photo(id))
		add_child(c)
		_cards.append(c)
	_front.set_anchors_preset(Control.PRESET_FULL_RECT)
	_front.z_index = 3
	_front.draw.connect(_draw_front)
	add_child(_front)
	for i in players.size():
		_voters[players[i].id] = {"name": players[i].name, "color": Color(players[i].color), "at": 0, "voted": false, "armed": true, "present": true}

func set_present(id: int, on: bool) -> void:
	if _voters.has(id):
		_voters[id].present = on
		if not on:
			_voters[id].voted = false

func on_input(id: int, input: Dictionary) -> void:
	if winner != "" or not _voters.has(id):
		return
	var v: Dictionary = _voters[id]
	if input.b:
		v.voted = false
	elif input.a:
		v.voted = true
	if v.voted:
		return
	var d := Vector2(input.x, input.y)
	if d.length() < 0.35:
		v.armed = true
	elif v.armed and d.length() > 0.6:
		v.armed = false
		v.at = move(v.at, d)

## Fila de 3 y fila de 2: a los costados se recorre todo; arriba y abajo cambia de fila.
static func move(at: int, d: Vector2) -> int:
	var n := RaceTracks.IDS.size()
	if absf(d.x) >= absf(d.y):
		return posmod(at + int(signf(d.x)), n)
	return mini(at + COLS, n - 1) if at < COLS and d.y > 0.0 else (at - COLS if at >= COLS and d.y < 0.0 else at)

func votes() -> Array:
	var out := []
	out.resize(RaceTracks.IDS.size())
	out.fill(0)
	for v in _voters.values():
		if v.voted and v.present:
			out[v.at] += 1
	return out

## Devuelve true cuando hay que arrancar la carrera (winner ya está elegido y mostrado).
func tick(dt: float) -> bool:
	clock += dt
	if winner == "":
		var here := _voters.values().filter(func(v): return v.present)
		if clock >= TIME or (clock > 1.0 and not here.is_empty() and here.all(func(v): return v.voted)):
			_decide()
		return false
	_reveal += dt
	return _reveal >= REVEAL

func _decide() -> void:
	var n := votes()
	var top: int = n.max()
	for i in n.size():
		if n[i] == top:
			_tied.append(i)  # sin votos entran todas
	winner = RaceTracks.IDS[_tied[rng.randi() % _tied.size()]]

func _process(_dt: float) -> void:
	var u := minf(size.x / 1920.0, size.y / 1080.0)
	var card := Vector2(496, 279) * u
	var gap := 44.0 * u
	var lit := -1
	if winner != "":
		lit = RaceTracks.IDS.find(winner)
		if _tied.size() > 1 and _reveal < 1.3:  # sorteo: la luz va saltando
			lit = _tied[int(_reveal * 11.0) % _tied.size()]
	for i in _cards.size():
		var row := i / COLS
		var m := COLS if row == 0 else _cards.size() - COLS
		var c: PhotoCard = _cards[i]
		c.size = card
		c.position = Vector2(size.x * 0.5 + ((i % COLS) - (m - 1) * 0.5) * (card.x + gap) - card.x * 0.5, (212.0 + row * 398.0) * u)
		c.selected = i == lit if winner != "" else _voters.values().any(func(v): return v.at == i and v.present)
		c.dimmed = winner != "" and i != lit
		c.accent = Color("ffd04a") if winner != "" else Color("7fd4ff")
	var best: Array = votes()
	_back.show_photo((_cards[lit if lit >= 0 else best.find(best.max())]._photo as TextureRect).texture)
	_front.queue_redraw()

func _draw_front() -> void:
	var u := minf(size.x / 1920.0, size.y / 1080.0)
	var title: String = "¿Dónde corremos?" if winner == "" else RaceTracks.NAMES[winner]
	if winner != "" and _tied.size() > 1 and _reveal < 1.3:
		title = "¡Se sortea!"
	RaceHud.text(_front, Vector2(size.x * 0.5, 112 * u), title, int(84 * u), Color("fff3cf"), HORIZONTAL_ALIGNMENT_CENTER)
	if winner == "":
		var w := 620.0 * u
		var bar := Rect2(size.x * 0.5 - w * 0.5, 146 * u, w, 10 * u)
		_front.draw_rect(bar, Color(1, 1, 1, 0.15))
		_front.draw_rect(Rect2(bar.position, Vector2(w * clampf(1.0 - clock / TIME, 0, 1), bar.size.y)), Color("ffd04a"))
		RaceHud.text(_front, Vector2(size.x * 0.5, size.y - 34 * u), "Joystick = elegir   ·   A = votar   ·   B = cambiar", int(30 * u), Color("cfe0ff"), HORIZONTAL_ALIGNMENT_CENTER)
	for i in _cards.size():  # fichas de cada persona debajo de su tarjeta
		var here := _voters.values().filter(func(v): return v.at == i and v.present)
		var c: PhotoCard = _cards[i]
		for j in here.size():
			var v: Dictionary = here[j]
			var step := minf(84.0 * u, c.size.x / here.size())
			var p := c.position + Vector2(c.size.x * 0.5 + (j - (here.size() - 1) * 0.5) * step, c.size.y + 38 * u)
			if not v.voted:
				p.y += sin(clock * 5.0 + j) * 4.0 * u
			_front.draw_circle(p, 27 * u, Color(0.02, 0.03, 0.09, 0.9))
			_front.draw_circle(p, 23 * u, v.color)
			RaceHud.text(_front, p + Vector2(0, 11 * u), String(v.name).left(1).to_upper(), int(30 * u), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
			if v.voted:
				_front.draw_arc(p, 30 * u, 0, TAU, 32, Color("7dff9a"), 5 * u, true)
				RaceHud.text(_front, p + Vector2(0, 60 * u), "¡Listo!", int(20 * u), Color("7dff9a"), HORIZONTAL_ALIGNMENT_CENTER)
