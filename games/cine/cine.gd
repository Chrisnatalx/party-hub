## Prueba de imagen: la misión de los faroles del bosque con paisaje escaneado, luz de película
## y cámara cercana, para 1 a 4. Usa las mismas reglas que el capítulo 1 de La magia dormida.
extends "res://games/aventura/aventura.gd"

const SEATS := 4
const CINE_PHOTO := "res://ui/art/cine.jpg"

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

func _announce(events: Array) -> void:
	super._announce(events)
	if sim.step > AdventureSim.Step.LANTERNS and phase == Phase.PLAY:
		saved.clear()
		hud.final = sim.results()
		_enter(Phase.DONE)
