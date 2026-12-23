## Prueba de imagen: la misión de los faroles del bosque con paisaje escaneado, luz de película
## y cámara cercana, para 1 a 4. Usa las mismas reglas que el capítulo 1 de La magia dormida.
extends "res://games/aventura/aventura.gd"

const SEATS := 4
const CINE_PHOTO := "res://ui/art/cine.jpg"
const LINES := [720.0, 900.0, 1080.0, 1080.0]  # alto que se dibuja de verdad, según la calidad

static func chapter_info() -> Dictionary:
	var c: Dictionary = AdventureChapters.all()[0].duplicate()
	c.name = "Bosque de cine"
	c.photo = CINE_PHOTO
	c.world = func() -> AdventureWorld: return CineWorld.new()
	c.view = func() -> AdventureStage: return CineView.new()
	c.start = "¡Al bosque!"
	c.won = "¡El bosque despertó!"
	return c

func _chapters() -> Array:
	return [chapter_info()]

func start(p_players: Array) -> void:
	saved.path = "user://prueba_cine.json"  # no toca la aventura guardada
	look_path = "user://cine_imagen.cfg"
	super.start(p_players.slice(0, SEATS))
	menu.queue_free()
	menu = null
	_from = {"chapter": 0, "step": AdventureSim.Step.LANTERNS, "stars": []}
	_open_pick()

func on_controller_ready(id: int) -> void:
	if players.any(func(p): return p.id == id):
		super.on_controller_ready(id)
	else:
		send_to_player(id, {"t": "labels", "a": "Mirás", "b": "—"})

## La cámara mira en diagonal: el joystick gira con ella, así adelante es adelante.
func on_input(id: int, input: Dictionary) -> void:
	if phase == Phase.PLAY:
		var d := CineView.to_world(Vector2(input.x, input.y))
		input = input.duplicate()
		input.x = d.x
		input.y = d.y
	super.on_input(id, input)

func _announce(events: Array) -> void:
	super._announce(events)
	if sim.step > AdventureSim.Step.LANTERNS and phase == Phase.PLAY:
		saved.clear()
		hud.final = sim.results()
		_enter(Phase.DONE)

## En una tele 4K se dibuja a 1080 y se agranda con FSR: cuatro veces menos trabajo.
func set_quality(level: int) -> void:
	super.set_quality(level)
	if is_inside_tree():
		var vp := get_viewport()
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		vp.fsr_sharpness = 0.35
		vp.scaling_3d_scale = scale_for(level, vp.get_window().size.y)

static func scale_for(level: int, lines: float) -> float:
	return clampf(LINES[level] / maxf(lines, 1.0), 0.4, 1.0)

func _exit_tree() -> void:
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	super._exit_tree()
