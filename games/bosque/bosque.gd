## Bosque encantado: supervivencia en equipo para 1 a 8. Cada persona elige un personaje con su
## arma; el arma ataca sola, A esquiva y B usa el poder especial. Una luz cruza el bosque y hay
## que moverse con ella; al final espera el Rey Tronco.
## Etapas: elegir personaje -> cuenta -> jugar -> tabla -> fin. Las reglas están en BosqueSim.
extends PartyGame

enum Phase { PICK, READY, PLAY, DONE, OVER }

const READY_TIME := 3.6
const DONE_TIME := 9.0
const MIN_FPS := 48.0

var phase := Phase.PICK
var clock := 0.0
var sim := BosqueSim.new()
var pick := BosquePick.new()
var world: BosqueWorld
var view: BosqueView
var hud := BosqueHud.new()
var quality := 2
var auto_quality := true
var _ui := CanvasLayer.new()
var _fps := Label.new()
var _heroes := {}  # id -> Hero
var _gone := {}
var _slow := 0.0
var _settle := 0.0

func controller_layout() -> String:
	return "joystick_2buttons"

func start(p_players: Array) -> void:
	super.start(p_players)
	add_child(_ui)
	pick.setup(p_players)
	_ui.add_child(pick)

func _enter(p: Phase) -> void:
	phase = p
	clock = 0.0

## choice: id -> índice de personaje.
func begin(choice: Dictionary) -> void:
	pick.queue_free()
	for p in players:
		_heroes[p.id] = sim.add_hero(p.id, p.name, choice[p.id], Color(p.color), _gone.has(p.id))
	sim.begin()
	world = BosqueWorld.new()
	add_child(world)
	world.build(sim.route)
	world.follow(sim.light)
	view = BosqueView.new()
	add_child(view)
	view.setup(sim)
	hud.sim = sim
	hud.camera = view.camera
	_ui.add_child(hud)
	_fps.position = Vector2(12, 120)
	_fps.visible = false
	_fps.add_theme_font_size_override("font_size", 26)
	_fps.add_theme_constant_override("outline_size", 8)
	_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_ui.add_child(_fps)
	view.draw(0.0)
	set_quality(quality)
	hud.say("¡No se alejen de la luz!", "A = esquivar   ·   B = poder especial cuando brilla")
	_enter(Phase.READY)
	for p in players:
		on_controller_ready(p.id)

func on_controller_ready(id: int) -> void:
	if phase == Phase.PICK:
		send_to_player(id, {"t": "labels", "a": "Elegir", "b": "Cambiar"})
		return
	send_to_player(id, {"t": "labels", "a": "Esquivar", "b": "Poder"})
	if _heroes.has(id):
		send_to_player(id, {"t": "team", "color": "#" + _heroes[id].color.to_html(false), "name": BosqueSim.KINDS[_heroes[id].kind].name})

func on_input(id: int, input: Dictionary) -> void:
	if phase == Phase.PICK:
		pick.on_input(id, input)
	elif _heroes.has(id) and not _heroes[id].auto:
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
		Phase.PICK:
			if pick.tick(dt):
				begin(pick.choice)
		Phase.READY:
			if clock >= READY_TIME:
				hud.say("¡Vamos!")
				_enter(Phase.PLAY)
		Phase.PLAY:
			sim.tick(dt)
			_announce()
			if sim.state != BosqueSim.State.PLAY:
				hud.won = sim.state == BosqueSim.State.WON
				_enter(Phase.DONE)
		Phase.DONE:
			if clock >= 1.6 and hud.final.is_empty():
				hud.final = sim.results()
			if clock >= DONE_TIME:
				_enter(Phase.OVER)
				finished.emit(sim.results().map(func(r): return {"id": r.id, "place": r.place}))

func _announce() -> void:
	for e in sim.events:
		match e[0]:
			"wave": hud.say("¡Oleada %d!" % e[1], "La luz se frena: aguanten juntos")
			"go": hud.say("¡La luz avanza!")
			"boss": hud.say("¡El Rey Tronco!", "Esquiven las marcas rojas")
			"level": hud.note("¡Nivel %d! Todas las armas pegan más fuerte" % e[1], Color("8dffd0"))
			"down": hud.note("¡Cayó %s! Quédense al lado para ayudar" % e[3], Color("ff9a9a"))

func _process(dt: float) -> void:
	if view == null:
		return
	world.follow(sim.light)
	view.draw(dt)
	_measure(dt)

## Si la PC no llega, baja un escalón de calidad (sólo baja; con G se cambia a mano).
func _measure(dt: float) -> void:
	_settle += dt
	_fps.text = "%d FPS · calidad %s" % [Engine.get_frames_per_second(), ["Baja", "Media", "Alta"][quality]]
	if not auto_quality or _settle < 4.0 or quality == 0:
		return
	_slow = _slow + dt if Engine.get_frames_per_second() < MIN_FPS else 0.0
	if _slow > 2.5:
		_slow = 0.0
		_settle = 0.0
		set_quality(quality - 1)

func set_quality(level: int) -> void:
	quality = level
	world.set_quality(level)
	if is_inside_tree():
		var vp := get_viewport()
		vp.scaling_3d_scale = [0.7, 0.85, 1.0][level]
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][level]

func _exit_tree() -> void:
	var vp := get_viewport()  # el lobby y los otros juegos usan los valores de siempre
	vp.scaling_3d_scale = 1.0
	vp.msaa_3d = ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", 0)

func _unhandled_input(event: InputEvent) -> void:
	if view == null or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_G:
		auto_quality = false
		set_quality((quality + 2) % 3)
	elif event.keycode == KEY_F:
		_fps.visible = not _fps.visible
