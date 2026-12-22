## Carrera navideña (demo gráfica): hasta 4 personas en pantalla dividida + bots.
## Etapas: votación de la pista -> vuelo de presentación -> cuenta regresiva -> carrera -> llegada.
## Teclas en la PC: G = calidad, F = mostrar FPS. Sin poderes ni elección de personaje todavía.
extends PartyGame

enum Phase { VOTE, INTRO, COUNTDOWN, RACE, DONE, OVER }

const MAX_RACERS := 4
const KARTS := 6
const LAPS := 5
const INTRO_TIME := 6.0
const COUNT_TIME := 3.6
const WAIT_AFTER_FIRST := 30.0  # desde que llega la primera persona
const DONE_TIME := 5.0
const MIN_FPS := 48.0
const BOT_COLORS := [Color("8d99ae"), Color("c77dff"), Color("52b788"), Color("f4a261"), Color("e5989b")]

## Con más de 4 personas, primero corren las que miraron la vez anterior.
static var _sat_out: Array = []

var track: RaceTrack
var world: RaceWorld
var vote: RaceVote
var karts: Array = []  # {id (-1 = bot), name, color, sim, model, input, lane, finished, place, prev_p, prev_h}
var views: Array = []
var _gone := {}  # quién se desconectó: si pasa en la votación, su kart lo maneja la PC
var phase := Phase.VOTE
var clock := 0.0
var quality := 2
var auto_quality := true
var _racers: Array = []
var _first_done := -1.0
var _finish_count := 0
var _ui := CanvasLayer.new()
var _fps := Label.new()
var _frames := 0
var _frame_time := 0.0
var _root_had_3d := false

func controller_layout() -> String:
	return "joystick_2buttons"

func start(p_players: Array) -> void:
	super.start(p_players)
	_racers = _pick(p_players)
	_ui.layer = 0
	add_child(_ui)
	vote = RaceVote.new()
	vote.setup(p_players)
	_ui.add_child(vote)

## Arma la pista elegida y pasa a la presentación.
func begin_race(track_id: String) -> void:
	vote.queue_free()
	track = RaceTracks.track(track_id)
	world = RaceTracks.world(track_id)
	add_child(world)
	world.build(track)
	var racers := _racers
	for i in KARTS:
		var human := i < racers.size()
		var q: Dictionary = racers[i] if human else {"id": -1, "name": KartModel.CHARACTERS[i % 4], "color": BOT_COLORS[i % BOT_COLORS.size()].to_html(false)}
		_add_kart(i, q)
	_build_views(racers.size())
	RaceQuality.apply(quality, world, views)
	_set_intro(true)
	_enter(Phase.INTRO)
	for p in players:
		on_controller_ready(p.id)

func _pick(all: Array) -> Array:
	var order := all.filter(func(p): return p.id in _sat_out) + all.filter(func(p): return not p.id in _sat_out)
	var out := order.slice(0, MAX_RACERS)
	_sat_out = order.slice(MAX_RACERS).map(func(p): return p.id)
	return out

func _add_kart(i: int, q: Dictionary) -> void:
	var lane := 2.7 if i % 2 == 0 else -2.7
	var sim := KartSim.new(track, -7.0 - i * 3.6, lane)
	var model := KartModel.new()
	add_child(model)
	model.spray_color = world.spray_color
	model.setup(i % 4, Color(q.color), q.id >= 0)
	karts.append({"id": q.id, "name": q.name, "color": Color(q.color), "sim": sim, "model": model, "character": i % 4,
		"input": {"x": 0.0, "y": 0.0, "a": false, "b": false}, "auto": q.id < 0 or _gone.has(q.id), "lane": lane * 1.2, "finished": false, "place": i + 1, "prev_p": sim.p, "prev_h": sim.heading})

func _build_views(n: int) -> void:
	var bg := ColorRect.new()
	bg.color = Color("05070f")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(bg)
	for i in n:
		var v := RaceView.new()
		_ui.add_child(v)
		v.hud.kart = karts[i].sim
		v.hud.player_name = karts[i].name
		v.hud.color = karts[i].color
		v.hud.laps = LAPS
		v.set_frost(world.frost)
		views.append(v)
	if n == 3:
		var b := RaceBoard.new()
		b.game = self
		_ui.add_child(b)
		_place(b, 3, 4)
	_fps.position = Vector2(12, 8)
	_fps.visible = false
	_fps.add_theme_font_size_override("font_size", 26)
	_fps.add_theme_constant_override("outline_size", 8)
	_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_ui.add_child(_fps)
	var root := get_viewport()
	_root_had_3d = not root.disable_3d
	root.disable_3d = true  # todo el 3D se dibuja en las pantallas divididas

func _exit_tree() -> void:
	if _root_had_3d and is_inside_tree():
		get_viewport().disable_3d = false

## Ubica la pantalla i de n: 1 entera, 2 arriba/abajo, 3 y 4 en cuartos.
func _place(c: Control, i: int, n: int) -> void:
	var cols := 1 if n <= 2 else 2
	var rows := 1 if n == 1 else 2
	var gap := 3.0
	c.anchor_left = float(i % cols) / cols
	c.anchor_right = float(i % cols + 1) / cols
	c.anchor_top = float(i / cols) / rows
	c.anchor_bottom = float(i / cols + 1) / rows
	c.offset_left = gap if i % cols > 0 else 0.0
	c.offset_right = -gap if i % cols < cols - 1 else 0.0
	c.offset_top = gap if i / cols > 0 else 0.0
	c.offset_bottom = -gap if i / cols < rows - 1 else 0.0

func _set_intro(on: bool) -> void:
	for i in views.size():
		views[i].visible = i == 0 or not on
		views[i].hud.visible = not on
		_place(views[i], 0 if on else i, 1 if on else views.size())
		views[i].z_index = 1 if on and i == 0 else 0

func on_controller_ready(id: int) -> void:
	if phase == Phase.VOTE:
		send_to_player(id, {"t": "labels", "a": "Votar", "b": "Cambiar"})
		return
	var k := _kart(id)
	if k.is_empty():
		send_to_player(id, {"t": "labels", "a": "Corrés", "b": "la próxima"})
		return
	send_to_player(id, {"t": "labels", "a": "Derrape", "b": "Freno"})
	send_to_player(id, {"t": "team", "color": "#" + k.color.to_html(false), "name": KartModel.CHARACTERS[k.character]})

func on_input(id: int, input: Dictionary) -> void:
	if phase == Phase.VOTE:
		vote.on_input(id, input)
		return
	var k := _kart(id)
	if not k.is_empty():
		k.input = input

func on_player_disconnected(id: int) -> void:
	_gone[id] = true
	if phase == Phase.VOTE:
		vote.set_present(id, false)
		return
	var k := _kart(id)
	if not k.is_empty():
		k.auto = true

func on_player_reconnected(id: int) -> void:
	_gone.erase(id)
	if phase == Phase.VOTE:
		vote.set_present(id, true)
		return
	var k := _kart(id)
	if not k.is_empty():
		k.auto = k.finished
		k.input = {"x": 0.0, "y": 0.0, "a": false, "b": false}

func _kart(id: int) -> Dictionary:
	for k in karts:
		if k.id == id and id >= 0:
			return k
	return {}

## Karts del 1.º al último (los que llegaron conservan su puesto).
func ranking() -> Array:
	var r := karts.duplicate()
	r.sort_custom(func(a, b):
		if a.finished or b.finished:
			return a.finished and (not b.finished or a.place < b.place)
		return a.sim.progress > b.sim.progress)
	return r

func _physics_process(dt: float) -> void:
	clock += dt
	match phase:
		Phase.VOTE:
			if vote.tick(dt):
				begin_race(vote.winner)
		Phase.INTRO:
			if clock >= INTRO_TIME:
				_enter(Phase.COUNTDOWN)
				_set_intro(false)
		Phase.COUNTDOWN:
			if clock >= COUNT_TIME:
				_enter(Phase.RACE)
		Phase.RACE:
			_race(dt)
		Phase.DONE:
			_drive(dt)
			if clock >= DONE_TIME:
				phase = Phase.OVER  # finished se emite una sola vez
				finished.emit(_results())

func _enter(p: Phase) -> void:
	phase = p
	clock = 0.0

func _race(dt: float) -> void:
	_drive(dt)
	var r := ranking()
	for i in r.size():
		var k: Dictionary = r[i]
		if not k.finished:
			k.place = i + 1
			if k.sim.progress >= track.length * LAPS:
				_finish_count += 1
				k.finished = true
				k.place = _finish_count
				k.auto = true  # sigue rodando solo
				if k.id >= 0 and _first_done < 0.0:
					_first_done = clock
	var racing := karts.any(func(k): return k.id >= 0 and not k.finished)
	if not racing or (_first_done >= 0.0 and clock - _first_done > WAIT_AFTER_FIRST):
		_enter(Phase.DONE)

func _drive(dt: float) -> void:
	var lead := -INF  # la persona que va primera: los bots se le acomodan
	for k in karts:
		if k.id >= 0:
			lead = maxf(lead, k.sim.progress)
	for i in karts.size():
		var k: Dictionary = karts[i]
		var sim: KartSim = k.sim
		k.prev_p = sim.p
		k.prev_h = sim.heading
		if k.auto:
			var gap: float = sim.progress - lead
			sim.power = clampf(0.94 - gap * 0.002, 0.84, 1.0) if k.id < 0 else 0.9
			sim.step(dt, sim.bot_steer(k.lane + sin(sim.progress * 0.02 + i * 2.0) * 1.6), false, false)
		else:
			sim.step(dt, k.input.x, k.input.b, k.input.a)
	for i in karts.size():
		for j in range(i + 1, karts.size()):
			KartSim.bump(karts[i].sim, karts[j].sim)

func _results() -> Array:
	var out := []
	for k in ranking():
		if k.id >= 0:
			out.append({"id": k.id, "place": out.size() + 1})
	return out

# --- Dibujo ---

func _process(dt: float) -> void:
	if karts.is_empty():
		return
	var f := Engine.get_physics_interpolation_fraction()
	for i in karts.size():
		var k: Dictionary = karts[i]
		var sim: KartSim = k.sim
		var p: Vector3 = k.prev_p.lerp(sim.p, f)
		var h: float = lerp_angle(k.prev_h, sim.heading, f)
		var slope := track.dir(sim.s)
		var fwd := Vector3(cos(h), 0, sin(h))
		fwd.y = slope.y * fwd.dot(Vector3(slope.x, 0, slope.z).normalized())
		k.model.position = p
		k.model.basis = Basis.looking_at(fwd, Vector3.UP).rotated(Vector3.UP, -sim.drift * 0.30)
		k.model.animate(dt, sim.speed(), sim.steer, sim.drift, sim.charge_level(), sim.boost > 0.0)
		if i < views.size():
			var v: RaceView = views[i]
			v.follow(sim, p, h, dt)
			v.hud.place = k.place
			v.hud.lap = clampi(int(floor(sim.progress / track.length)) + 1, 1, LAPS)
			v.hud.message = _message(k)
	if phase == Phase.INTRO:
		_fly(views[0].camera)
	_measure(dt)

func _message(k: Dictionary) -> String:
	if k.finished or phase >= Phase.DONE:
		return "¡GANASTE!" if k.place == 1 else "¡LLEGASTE %d°!" % k.place if k.finished else "¡FIN!"
	if phase == Phase.COUNTDOWN:
		return str(clampi(ceili((COUNT_TIME - clock) / COUNT_TIME * 3.0), 1, 3))
	if phase == Phase.RACE and clock < 1.0:
		return "¡YA!"
	var last: float = k.sim.progress - track.length * (LAPS - 1)
	if last > 0.0 and last < 45.0:
		return "¡ÚLTIMA VUELTA!"
	return ""

## Vuelo de presentación: del lago a la plaza y de ahí a la grilla.
func _fly(cam: Camera3D) -> void:
	var end_eye: Vector3 = cam.position
	var end_look: Vector3 = cam.position - cam.global_basis.z * 10.0
	var eyes: Array = world.intro_eyes + [end_eye]
	var looks: Array = world.intro_looks + [end_look]
	var t := clampf(clock / INTRO_TIME, 0, 1) * 3.0
	var i := mini(int(t), 2)
	var u := t - i
	cam.position = eyes[i].cubic_interpolate(eyes[i + 1], eyes[maxi(i - 1, 0)], eyes[mini(i + 2, 3)], u)
	cam.look_at(looks[i].cubic_interpolate(looks[i + 1], looks[maxi(i - 1, 0)], looks[mini(i + 2, 3)], u))
	cam.fov = 60.0

func _measure(dt: float) -> void:
	_frames += 1
	_frame_time += dt
	if _frame_time < 2.0:
		return
	var fps := _frames / _frame_time
	_frames = 0
	_frame_time = 0.0
	_fps.text = "%d FPS · calidad %s" % [roundi(fps), RaceQuality.NAMES[quality]]
	# Los primeros segundos no cuentan: la placa todavía está compilando sombreadores.
	if auto_quality and phase == Phase.RACE and clock > 3.0 and fps < MIN_FPS and quality > 0:
		_set_quality(quality - 1)

func _set_quality(q: int) -> void:
	quality = q
	RaceQuality.apply(q, world, views)

func _unhandled_input(event: InputEvent) -> void:
	if world == null:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_G:
		auto_quality = false  # la eligió una persona: no se toca más sola
		_set_quality((quality + 2) % 3)
		_fps.visible = true
		_fps.text = "calidad " + RaceQuality.NAMES[quality]
	elif event.keycode == KEY_F:
		_fps.visible = not _fps.visible
