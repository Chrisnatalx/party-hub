## La magia dormida: aventura en equipo para 1 a 8, por capítulos (ver AdventureChapters). En
## cada uno hay misiones, un viaje montado y un guardián para recuperar un cristal.
## Etapas: continuar o elegir capítulo -> personaje -> presentación -> jugar -> tabla -> fin.
extends PartyGame

enum Phase { MENU, PICK, TOUR, PLAY, DONE, OVER }

const TOUR_TIME := 17.0
const DONE_TIME := 30.0  # con la tabla en pantalla; A sigue viaje si hay otro capítulo
const MIN_FPS := 48.0
const PHOTO := "res://ui/art/aventura.jpg"

var phase := Phase.PICK
var clock := 0.0
const LINES := [720.0, 900.0, 1080.0, 1080.0]  # alto que se dibuja de verdad, según la calidad

var chapter := 0  # desde 0
var info: Dictionary
var sim: AdventureBase
var saved := AdventureSave.new()
var pick := BosquePick.new()
var menu: AdventureMenu
var world: AdventureWorld
var view: AdventureStage
var hud := AdventureHud.new()
var look_path := "user://aventura_imagen.cfg"
var quality := 3  # 3 ultra, 2 alta, 1 media, 0 baja
var auto_quality := true
var _from := {"chapter": 0, "step": 0, "stars": []}  # dónde se arranca
var _ui := CanvasLayer.new()
var _fps := Label.new()
var _heroes := {}
var _gone := {}
var _mode := {}  # id -> qué dicen los botones ahora
var _slow := 0.0
var _settle := 0.0

## Las pruebas de imagen cambian la lista por la suya.
func _chapters() -> Array:
	return AdventureChapters.all()

func controller_layout() -> String:
	return "joystick_2buttons"

func start(p_players: Array) -> void:
	super.start(p_players)
	add_child(_ui)
	menu = AdventureMenu.new()
	menu.setup(saved.read(), load(PHOTO))
	_ui.add_child(menu)
	_enter(Phase.MENU)

func _open_pick() -> void:
	if menu != null:
		menu.queue_free()
		menu = null
	pick.question = "¿Quién sos en esta aventura?"
	pick.ready_text = _chapters()[_from.chapter].start
	pick.photo = _chapters()[_from.chapter].photo
	pick.show_weapons = false
	pick.setup(players)
	for id in _gone:
		pick.set_present(id, false)
	_ui.add_child(pick)
	_enter(Phase.PICK)

func _enter(p: Phase) -> void:
	phase = p
	clock = 0.0

## choice: id -> índice de personaje.
func begin(choice: Dictionary) -> void:
	if menu != null:
		menu.queue_free()
		menu = null
	pick.queue_free()
	_fps.position = Vector2(12, 130)
	_fps.visible = false
	_fps.add_theme_font_size_override("font_size", 26)
	_fps.add_theme_constant_override("outline_size", 8)
	_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_recall()
	_ui.add_child(hud)
	_ui.add_child(_fps)
	_open_chapter(choice)

## Arma el capítulo de `_from`: reglas, paisaje y vista.
func _open_chapter(choice: Dictionary) -> void:
	chapter = _from.chapter
	info = _chapters()[chapter]
	var before := {}  # lo que cada persona ya juntó en este viaje
	if sim != null:
		for h in sim.heroes:
			before[h.id] = [h.stars, h.helped]
		view.free()  # ya mismo: los dos paisajes juntos no entran en una placa chica
		world.free()
	sim = info.sim.call()
	_heroes.clear()
	for p in players:
		var h := sim.add_hero(p.id, p.name, choice[p.id], Color(p.color), _gone.has(p.id))
		if before.has(p.id):
			h.stars = before[p.id][0]
			h.helped = before[p.id][1]
		_heroes[p.id] = h
	sim.rng.randomize()
	for i in _from.stars:
		sim.star_got[i] = true
	sim.begin(_from.step)
	sim.events.clear()
	world = info.world.call()
	add_child(world)
	world.build()
	view = info.view.call()
	add_child(view)
	view.setup(sim, world)
	hud.sim = sim
	hud.chapter = info
	hud.number = chapter + 1
	hud.more = chapter + 1 < _chapters().size()
	hud.final = []
	hud.camera = view.camera
	_settle = 0.0
	set_quality(quality)
	if _from.step == 0:
		view.tour = 0.0
		hud.tell(info.story[0])
		_enter(Phase.TOUR)
	else:
		_play()
	view.draw(0.0)
	for p in players:
		on_controller_ready(p.id)

func _play() -> void:
	view.tour = -1.0
	view.now = 0.0  # la cámara arranca ya parada con el grupo
	hud.tell("")
	_enter(Phase.PLAY)
	_mode.clear()
	_labels()
	_mission()

func _mission() -> void:
	hud.say(info.titles[sim.step], info.help[sim.step], 7.0)

func on_controller_ready(id: int) -> void:
	_mode.erase(id)
	match phase:
		Phase.MENU: send_to_player(id, {"t": "labels", "a": "Elegir", "b": "—"})
		Phase.PICK: send_to_player(id, {"t": "labels", "a": "Elegir", "b": "Cambiar"})
		Phase.TOUR: send_to_player(id, {"t": "labels", "a": "Saltear", "b": "—"})
		Phase.DONE: send_to_player(id, {"t": "labels", "a": "Seguir" if hud.more else "—", "b": "—"})
		_: _labels()
	if _heroes.has(id):
		send_to_player(id, {"t": "team", "color": "#" + _heroes[id].color.to_html(false), "name": BosqueSim.KINDS[_heroes[id].kind].name})

## Los botones del celular dicen qué hacen según dónde está cada persona.
func _labels() -> void:
	for id in _heroes:
		var t := sim.buttons(_heroes[id])
		if _mode.get(id) != t:
			_mode[id] = t
			send_to_player(id, {"t": "labels", "a": t[0], "b": t[1]})

func on_input(id: int, input: Dictionary) -> void:
	match phase:
		Phase.MENU: menu.on_input(id, input)
		Phase.PICK: pick.on_input(id, input)
		Phase.TOUR:
			if input.a and clock > 1.5 and not _gone.has(id):
				clock = TOUR_TIME
		Phase.DONE:
			if input.a and hud.more and not hud.final.is_empty() and clock > 8.5 and not _gone.has(id):
				_next_chapter()
		_:
			if _heroes.has(id) and not _heroes[id].auto:
				var way: Vector2 = view.steer(Vector2(input.x, input.y))
				input = input.duplicate()
				input.x = way.x
				input.y = way.y
				_heroes[id].input = input

func on_player_disconnected(id: int) -> void:
	_gone[id] = true
	if phase == Phase.PICK:
		pick.set_present(id, false)
	elif _heroes.has(id):
		_heroes[id].auto = true

func on_player_reconnected(id: int) -> void:
	_gone.erase(id)
	if phase == Phase.PICK:
		pick.set_present(id, true)
	elif _heroes.has(id):
		_heroes[id].auto = false
		_heroes[id].input = {"x": 0.0, "y": 0.0, "a": false, "b": false}

func _physics_process(dt: float) -> void:
	clock += dt
	match phase:
		Phase.MENU:
			if menu.tick(dt):
				_from = menu.choice
				if _from.step == 0:
					saved.clear()
				_open_pick()
				for p in players:
					on_controller_ready(p.id)
		Phase.PICK:
			if pick.tick(dt):
				begin(pick.choice)
		Phase.TOUR:
			view.tour = clampf(clock / TOUR_TIME, 0.0, 1.0)
			hud.tell(info.story[mini(int(clock / TOUR_TIME * info.story.size()), info.story.size() - 1)])
			if clock >= TOUR_TIME:
				_play()
		Phase.PLAY:
			if _heroes.values().all(func(h): return _gone.has(h.id)):
				return  # sin nadie conectado, la aventura espera
			var seen := sim.events.size()  # la vista los vacía al dibujar, no en cada paso
			sim.tick(dt)
			_labels()
			_announce(sim.events.slice(seen))
			if sim.won():
				_enter(Phase.DONE)
				for p in players:
					on_controller_ready(p.id)
		Phase.DONE:
			if clock >= 7.0 and hud.final.is_empty():
				hud.final = sim.results()
			if clock >= DONE_TIME:
				_enter(Phase.OVER)
				finished.emit(sim.results().map(func(r): return {"id": r.id, "place": r.place}))

## Sigue viaje sin volver a la sala, con los mismos personajes.
func _next_chapter() -> void:
	_from = {"chapter": chapter + 1, "step": 0, "stars": []}
	var same := {}
	for h in sim.heroes:
		same[h.id] = h.kind
	_open_chapter(same)

func _announce(events: Array) -> void:
	for e in events:
		match e[0]:
			"step":
				if not sim.won():
					saved.store(chapter, e[1], sim.star_got.keys())
				elif hud.more:
					saved.store(chapter + 1, 0, [])  # otro día se sigue desde el próximo
				else:
					saved.clear()
				if sim.flying() or sim.in_arena():
					hud.flash = 1.0
				_mission()
			"bubble": hud.note("%s viaja en burbuja y vuelve con el grupo" % e[2], Color("bff4ff"))
			"wrong": hud.note("¡Esa no era! Escuchen otra vez", Color("ffb0b0"))
			"turtle": hud.note("¡Agárrense!", Color("9affc0"))
			"boss_heal": hud.note(info.boss_heal, Color("ffb0e0"))

func _process(dt: float) -> void:
	if view == null:
		return
	view.draw(dt)
	_measure(dt)

## Si la PC no llega, baja un escalón de calidad (sólo baja; con G se cambia a mano).
func _measure(dt: float) -> void:
	_settle += dt
	_fps.text = "%d FPS · calidad %s" % [Engine.get_frames_per_second(), ["Baja", "Media", "Alta", "Ultra"][quality]]
	if not auto_quality or _settle < 4.0 or quality == 0:
		return
	_slow = _slow + dt if Engine.get_frames_per_second() < MIN_FPS else 0.0
	if _slow > 2.5:
		_slow = 0.0
		_settle = 0.0
		set_quality(quality - 1)
		_remember()

## La calidad que esta PC aguantó: la próxima vez se arranca desde ahí, sin tirones.
func _remember() -> void:
	var f := ConfigFile.new()
	f.set_value("imagen", "calidad", quality)
	f.save(look_path)

func _recall() -> void:
	var f := ConfigFile.new()
	if f.load(look_path) == OK:
		quality = clampi(int(f.get_value("imagen", "calidad", quality)), 0, 3)

func set_quality(level: int) -> void:
	quality = level
	world.set_quality(level)
	view.set_quality(level)
	if is_inside_tree():
		var vp := get_viewport()
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		vp.fsr_sharpness = 0.35
		vp.scaling_3d_scale = scale_for(level, vp.get_window().size.y)
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][level]

## En una tele 4K se dibuja a 1080 líneas y se agranda con FSR: cuatro veces menos trabajo.
static func scale_for(level: int, lines: float) -> float:
	return clampf(LINES[level] / maxf(lines, 1.0), 0.4, 1.0)

func _exit_tree() -> void:
	var vp := get_viewport()  # el lobby y los otros juegos usan los valores de siempre
	vp.scaling_3d_scale = 1.0
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.msaa_3d = ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0)

func _unhandled_input(event: InputEvent) -> void:
	if view == null or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_G:
		auto_quality = false
		set_quality((quality + 3) % 4)
		_remember()
	elif event.keycode == KEY_F:
		_fps.visible = not _fps.visible
