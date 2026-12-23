## La magia dormida: aventura en equipo para 1 a 8, por capítulos. Capítulo 1, El Valle Dormido:
## caminar, planear, nadar, volar en dragón y vencer al guardián para recuperar un cristal.
## Etapas: continuar (si hay algo guardado) -> personaje -> presentación -> jugar -> tabla -> fin.
extends PartyGame

enum Phase { MENU, PICK, TOUR, PLAY, DONE, OVER }

const TOUR_TIME := 17.0
const DONE_TIME := 20.0
const MIN_FPS := 48.0
const PHOTO := "res://ui/art/aventura.jpg"
const STORY := [
	"Hace mucho, seis cristales llenaban el mundo de magia.",
	"Una noche se apagaron, y todo quedó dormido y gris.",
	"Pero alguien todavía recuerda los colores…",
]

var phase := Phase.PICK
var clock := 0.0
var sim := AdventureSim.new()
var saved := AdventureSave.new()
var pick := BosquePick.new()
var menu: AdventureMenu
var world: AdventureWorld
var view: AdventureView
var hud := AdventureHud.new()
var look_path := "user://aventura_imagen.cfg"
var quality := 3  # 3 ultra, 2 alta, 1 media, 0 baja
var auto_quality := true
var _from := {}  # lo guardado que se va a continuar
var _ui := CanvasLayer.new()
var _fps := Label.new()
var _heroes := {}
var _gone := {}
var _mode := {}  # id -> qué dicen los botones ahora
var _slow := 0.0
var _settle := 0.0

func controller_layout() -> String:
	return "joystick_2buttons"

func start(p_players: Array) -> void:
	super.start(p_players)
	add_child(_ui)
	_from = saved.read()
	if _from.is_empty():
		_open_pick()
		return
	menu = AdventureMenu.new()
	menu.setup(AdventureHud.TITLES[_from.step], _from.stars.size(), load(PHOTO))
	_ui.add_child(menu)
	_enter(Phase.MENU)

func _open_pick() -> void:
	if menu != null:
		menu.queue_free()
		menu = null
	pick.question = "¿Quién sos en esta aventura?"
	pick.ready_text = "¡A devolver la magia!"
	pick.photo = PHOTO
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
	pick.queue_free()
	for p in players:
		_heroes[p.id] = sim.add_hero(p.id, p.name, choice[p.id], Color(p.color), _gone.has(p.id))
	sim.rng.randomize()
	for i in _from.get("stars", []):
		sim.star_got[i] = true
	sim.begin(_from.get("step", 0))
	sim.events.clear()
	world = AdventureWorld.new()
	add_child(world)
	world.build()
	view = AdventureView.new()
	add_child(view)
	view.setup(sim, world)
	hud.sim = sim
	hud.camera = view.camera
	_ui.add_child(hud)
	_fps.position = Vector2(12, 130)
	_fps.visible = false
	_fps.add_theme_font_size_override("font_size", 26)
	_fps.add_theme_constant_override("outline_size", 8)
	_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_ui.add_child(_fps)
	_recall()
	set_quality(quality)
	if _from.is_empty():
		view.tour = 0.0
		hud.tell(STORY[0])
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
	hud.say(AdventureHud.TITLES[sim.step], AdventureHud.HELP[sim.step], 7.0)

func on_controller_ready(id: int) -> void:
	_mode.erase(id)
	match phase:
		Phase.MENU: send_to_player(id, {"t": "labels", "a": "Elegir", "b": "—"})
		Phase.PICK: send_to_player(id, {"t": "labels", "a": "Elegir", "b": "Cambiar"})
		Phase.TOUR: send_to_player(id, {"t": "labels", "a": "Saltear", "b": "—"})
		_: _labels()
	if _heroes.has(id):
		send_to_player(id, {"t": "team", "color": "#" + _heroes[id].color.to_html(false), "name": BosqueSim.KINDS[_heroes[id].kind].name})

## Los botones del celular dicen qué hacen según dónde está cada persona.
func _labels() -> void:
	for id in _heroes:
		var m := "fly" if sim.flying() else ("swim" if _heroes[id].swim else "walk")
		if _mode.get(id) != m:
			_mode[id] = m
			var t: Array = {"fly": ["Pirueta", "Fuego"], "swim": ["Subir", "Bucear"], "walk": ["Saltar", "Magia"]}[m]
			send_to_player(id, {"t": "labels", "a": t[0], "b": t[1]})

func on_input(id: int, input: Dictionary) -> void:
	match phase:
		Phase.MENU: menu.on_input(id, input)
		Phase.PICK: pick.on_input(id, input)
		Phase.TOUR:
			if input.a and clock > 1.5 and not _gone.has(id):
				clock = TOUR_TIME
		_:
			if _heroes.has(id) and not _heroes[id].auto:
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
				if menu.at == 1:
					saved.clear()
					_from = {}
				_open_pick()
				for p in players:
					on_controller_ready(p.id)
		Phase.PICK:
			if pick.tick(dt):
				begin(pick.choice)
		Phase.TOUR:
			view.tour = clampf(clock / TOUR_TIME, 0.0, 1.0)
			hud.tell(STORY[mini(int(clock / TOUR_TIME * STORY.size()), STORY.size() - 1)])
			if clock >= TOUR_TIME:
				_play()
		Phase.PLAY:
			if _heroes.values().all(func(h): return _gone.has(h.id)):
				return  # sin nadie conectado, la aventura espera
			var seen := sim.events.size()  # la vista los vacía al dibujar, no en cada paso
			sim.tick(dt)
			_labels()
			_announce(sim.events.slice(seen))
			if sim.step == AdventureSim.Step.DONE:
				_enter(Phase.DONE)
		Phase.DONE:
			if clock >= 7.0 and hud.final.is_empty():
				hud.final = sim.results()
			if clock >= DONE_TIME:
				_enter(Phase.OVER)
				finished.emit(sim.results().map(func(r): return {"id": r.id, "place": r.place}))

func _announce(events: Array) -> void:
	for e in events:
		match e[0]:
			"step":
				if e[1] == AdventureSim.Step.DONE:
					saved.clear()
				else:
					saved.store(e[1], sim.star_got.keys())
				if e[1] in [AdventureSim.Step.FLIGHT, AdventureSim.Step.GUARDIAN]:
					hud.flash = 1.0
				_mission()
			"bubble": hud.note("%s viaja en burbuja y vuelve con el grupo" % e[2], Color("bff4ff"))
			"wrong": hud.note("¡Esa no era! Escuchen otra vez", Color("ffb0b0"))
			"turtle": hud.note("¡Agárrense!", Color("9affc0"))
			"boss_heal": hud.note("El guardián recompuso su cristal", Color("ffb0e0"))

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
		vp.scaling_3d_scale = [0.7, 0.85, 1.0, 1.0][level]
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_4X][level]

func _exit_tree() -> void:
	var vp := get_viewport()  # el lobby y los otros juegos usan los valores de siempre
	vp.scaling_3d_scale = 1.0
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
